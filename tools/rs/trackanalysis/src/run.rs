//! A run: every listed key's log analysed and reported, then each output written or, with `check`, compared with the
//! committed file; each header names the logs' folders the run read.

use std::fs;
use std::io::Write;
use std::path::{Component, Path, PathBuf};

use crate::analyse::{Analysis, analyse, check_gap_span};
use crate::config::{HALL_TRACK_DATA, HEADER_RUN, Output, TRACK_DATA};
use crate::consts::ENERGY_FIELD;
use crate::error::{Error, Result, err};
use crate::inputs::{CURVE_TABLE, Codec, KitValues, REASON_TABLE, SECTION_LABEL_TABLE, hall_keys, names, venue_keys};
use crate::luau::{Fields, file_text};
use crate::report::{gap_line, report};
use crate::{log, py};

/// The log file suffix after a track's key.
const LOG_SUFFIX: &str = ".csv";
/// The run's last line.
const DONE: &str = "DONE";

/// What a run does.
#[derive(Clone, Debug, PartialEq)]
pub struct Options {
    /// The folder of the venue tracks' band logs.
    pub folder: PathBuf,
    /// The folder of the hall's band logs, when the hall is analysed too.
    pub hall_folder: Option<PathBuf>,
    /// Compare each output with the committed file instead of writing it.
    pub check: bool,
    /// Print each track's gap-bin line.
    pub gaps: bool,
}

/// What a run found: whether every output it checked matches.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Outcome {
    Done,
    CheckFailed,
}

/// The values every analysis reads.
struct Inputs {
    kit: KitValues,
    codec: Codec,
    label: Vec<(String, String)>,
    reason: Vec<(String, String)>,
    curve_names: Vec<String>,
    energy_name: String,
}

/// `path` made absolute against the working folder and normalised by its text, as `os.path.abspath` does.
pub fn abspath(path: &Path) -> Result<PathBuf> {
    let joined = if path.is_absolute() {
        path.to_path_buf()
    } else {
        std::env::current_dir()
            .map_err(|e| Error(format!("no working folder: {e}")))?
            .join(path)
    };
    let mut out = PathBuf::new();
    for c in joined.components() {
        match c {
            Component::ParentDir => {
                out.pop();
            }
            Component::CurDir => {}
            other => out.push(other),
        }
    }
    Ok(out)
}

/// `path` relative to `base`, `/`-separated (`.` for `base` itself), when it is inside it.
fn relative(path: &Path, base: &Path) -> Option<String> {
    let rest = path.strip_prefix(base).ok()?;
    let parts: Vec<String> = rest
        .components()
        .map(|c| c.as_os_str().to_string_lossy().into_owned())
        .collect();
    Some(if parts.is_empty() {
        ".".to_owned()
    } else {
        parts.join("/")
    })
}

/// The run's stdout, line by line.
struct Out(std::io::StdoutLock<'static>);

impl Out {
    fn line(&mut self, text: &str) -> Result<()> {
        writeln!(self.0, "{text}").map_err(|e| Error(format!("stdout: {e}")))
    }
}

/// The logs' folder as a header names it: repo-relative, or, outside the repo, a name that says so with the WARN line
/// the run prints for it (naming `output`, the file whose header can't name a reproducible source).
pub fn header_source(folder: &Path, repo: &Path, output: &Output) -> (String, Option<String>) {
    if let Some(rel) = relative(folder, repo) {
        return (rel, None);
    }
    let warn = format!(
        "WARN the logs' folder is outside the repo, so {}'s header can't name a reproducible source",
        output.name
    );
    let base = folder
        .file_name()
        .map_or(String::new(), |b| b.to_string_lossy().into_owned());
    (format!("a folder outside the repo ({base})"), Some(warn))
}

/// The run command a header names: [`HEADER_RUN`] with the venue logs' source and, for the hall's output, the hall
/// logs' source.
pub fn header_command(source: &str, hall_source: Option<&str>) -> String {
    match hall_source {
        Some(hall) => format!("{HEADER_RUN} {source} {hall}"),
        None => format!("{HEADER_RUN} {source}"),
    }
}

/// [`header_source`], its WARN line printed.
fn source_name(out: &mut Out, folder: &Path, repo: &Path, output: &Output) -> Result<String> {
    let (source, warn) = header_source(folder, repo, output);
    if let Some(warn) = warn {
        out.line(&warn)?;
    }
    Ok(source)
}

/// The analyses of the keys that have a log in `folder`, reported; a key with no usable log is warned and left out.
fn analyse_keys(
    out: &mut Out,
    keys: &[String],
    folder: &Path,
    inputs: &Inputs,
    output: &Output,
    gaps: bool,
) -> Result<Vec<Analysis>> {
    let mut analyses = Vec::new();
    for key in keys {
        let path = folder.join(format!("{key}{LOG_SUFFIX}"));
        if !path.exists() {
            out.line(&format!(
                "WARN {key}: no log {}, so {} has no analysis for it",
                path.display(),
                output.name
            ))?;
            continue;
        }
        let (rows, skipped) = log::load(&path)?;
        out.line(&format!(
            "{key}: {} rows, {skipped} lines skipped (headers, torn lines, repeats)",
            rows.len()
        ))?;
        if rows.len() < 2 {
            out.line(&format!(
                "WARN {key}: its log has no rows, so {} has no analysis for it",
                output.name
            ))?;
            continue;
        }
        let a = analyse(
            key,
            &rows,
            &inputs.kit,
            &inputs.curve_names,
            &inputs.energy_name,
            output,
        )?;
        for line in report(&a, &inputs.kit)? {
            out.line(&line)?;
        }
        if gaps {
            out.line(&gap_line(&a))?;
        }
        analyses.push(a);
    }
    Ok(analyses)
}

/// Writes `text` to `output`'s file, or with `check` compares it with the committed file; one line either way.
fn deliver(out: &mut Out, repo: &Path, output: &Output, text: &str, tracks: usize, check: bool) -> Result<bool> {
    let path = repo.join(output.path);
    let size = text.len();
    if !check {
        fs::write(&path, text).map_err(|e| Error(format!("cannot write {}: {e}", output.path)))?;
        out.line(&format!("wrote {} ({size} bytes, {tracks} tracks)", output.path))?;
        return Ok(true);
    }
    let same = fs::read(&path).is_ok_and(|committed| committed == text.as_bytes());
    let verdict = if same { "PASS" } else { "FAIL" };
    let how = if same { "is byte-identical to" } else { "differs from" };
    out.line(&format!(
        "{verdict} {} {how} a fresh generation ({size} bytes, {tracks} tracks)",
        output.path
    ))?;
    Ok(same)
}

/// The run: the venue tracks into TrackData, then, with a hall folder, the hall's into HallTrackData.
pub fn run(repo: &Path, options: &Options) -> Result<Outcome> {
    let mut out = Out(std::io::stdout().lock());
    let kit = KitValues::load(repo)?;
    for output in [&TRACK_DATA, &HALL_TRACK_DATA] {
        check_gap_span(output, &kit)?;
    }
    let keys = venue_keys(repo)?;
    let curve = names(repo, CURVE_TABLE)?;
    let energy_name = curve.iter().find(|(_, f)| f == ENERGY_FIELD).map(|(v, _)| v.clone());
    let Some(energy_name) = energy_name else {
        return err(format!("ShowNames.Curve has no {ENERGY_FIELD}"));
    };
    let inputs = Inputs {
        kit,
        codec: Codec::load(repo)?,
        label: names(repo, SECTION_LABEL_TABLE)?,
        reason: names(repo, REASON_TABLE)?,
        curve_names: curve.iter().map(|(v, _)| v.clone()).collect(),
        energy_name,
    };
    let fields = Fields {
        label: &inputs.label,
        reason: &inputs.reason,
    };
    let mut ok = true;
    let analyses = analyse_keys(&mut out, &keys, &options.folder, &inputs, &TRACK_DATA, options.gaps)?;
    let source = source_name(&mut out, &options.folder, repo, &TRACK_DATA)?;
    let command = header_command(&source, None);
    let text = file_text(
        &analyses,
        &inputs.codec,
        &inputs.kit,
        &fields,
        &TRACK_DATA,
        &source,
        &command,
    )?;
    ok &= deliver(&mut out, repo, &TRACK_DATA, &text, analyses.len(), options.check)?;
    if let Some(hall) = &options.hall_folder {
        let keys = hall_keys(repo)?;
        let analyses = analyse_keys(&mut out, &keys, hall, &inputs, &HALL_TRACK_DATA, options.gaps)?;
        if analyses.is_empty() {
            let file = Path::new(HALL_TRACK_DATA.path)
                .file_name()
                .map_or(String::new(), |f| f.to_string_lossy().into_owned());
            out.line(&format!(
                "WARN no hall track has a log in {}, so {file} is not written",
                hall.display()
            ))?;
        } else {
            let hall_source = source_name(&mut out, hall, repo, &HALL_TRACK_DATA)?;
            let command = header_command(&source, Some(&hall_source));
            let text = file_text(
                &analyses,
                &inputs.codec,
                &inputs.kit,
                &fields,
                &HALL_TRACK_DATA,
                &hall_source,
                &command,
            )?;
            ok &= deliver(&mut out, repo, &HALL_TRACK_DATA, &text, analyses.len(), options.check)?;
        }
    }
    out.line(DONE)?;
    Ok(if ok { Outcome::Done } else { Outcome::CheckFailed })
}

/// The repo: the working folder's git top folder.
pub fn repo_root() -> Result<PathBuf> {
    let out = std::process::Command::new("git")
        .args(["rev-parse", "--path-format=absolute", "--show-toplevel"])
        .output()
        .map_err(|e| Error(format!("git: {e}")))?;
    if !out.status.success() {
        return err(format!(
            "not inside a git checkout: {}",
            py::strip(&String::from_utf8_lossy(&out.stderr))
        ));
    }
    Ok(PathBuf::from(py::strip(&String::from_utf8_lossy(&out.stdout))))
}
