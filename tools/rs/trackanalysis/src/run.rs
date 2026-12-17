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

/// An exclusively created sibling of the destination. Even when the OS
/// temporary directory is on another mount, replacement stays on one volume.
struct Stage(Option<PathBuf>);

impl Stage {
    fn write(destination: &Path, bytes: &[u8]) -> std::io::Result<Self> {
        use std::sync::atomic::{AtomicUsize, Ordering};
        static SERIAL: AtomicUsize = AtomicUsize::new(0);
        let temp = destination.with_file_name(format!(
            ".trackanalysis-{}-{}.tmp",
            std::process::id(),
            SERIAL.fetch_add(1, Ordering::Relaxed)
        ));
        let mut file = fs::File::create_new(&temp)?;
        let stage = Self(Some(temp));
        let result = file.write_all(bytes).and_then(|()| file.sync_all());
        drop(file);
        result?;
        Ok(stage)
    }

    fn replace(&mut self, destination: &Path) -> std::io::Result<()> {
        let source = self
            .0
            .as_ref()
            .ok_or_else(|| std::io::Error::other("already replaced"))?;
        fs::rename(source, destination)?;
        self.0 = None;
        Ok(())
    }
}

impl Drop for Stage {
    fn drop(&mut self) {
        if let Some(path) = &self.0
            && let Err(error) = fs::remove_file(path)
            && error.kind() != std::io::ErrorKind::NotFound
        {
            eprintln!("cannot clean up {}: {error}", path.display());
        }
    }
}

/// On a failed rename, undo only our own earlier replacements.
fn publish(repo: &Path, outputs: &[(Output, String, usize)]) -> Result<()> {
    publish_with(repo, outputs, Stage::replace)
}

// Prepare recoverable copies before replacing anything. A failed restore
// leaves its backup for manual recovery, even when further writes fail.
fn publish_with(
    repo: &Path,
    outputs: &[(Output, String, usize)],
    mut replace: impl FnMut(&mut Stage, &Path) -> std::io::Result<()>,
) -> Result<()> {
    let mut prior = Vec::new();
    let mut staged = Vec::new();
    for (output, text, _) in outputs {
        let path = repo.join(output.path);
        let old = match fs::read(&path) {
            Ok(bytes) => {
                Some(Stage::write(&path, &bytes).map_err(|e| Error(format!("cannot back up {}: {e}", output.path)))?)
            }
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => None,
            Err(e) => return err(format!("cannot read {}: {e}", output.path)),
        };
        prior.push(old);
        staged.push(
            Stage::write(&path, text.as_bytes()).map_err(|e| Error(format!("cannot stage {}: {e}", output.path)))?,
        );
    }
    for (i, (output, _, _)) in outputs.iter().enumerate() {
        if let Err(e) = replace(&mut staged[i], &repo.join(output.path)) {
            let mut why = format!("cannot replace {}: {e}", output.path);
            for ((previous, text, _), old) in outputs[..i].iter().zip(&mut prior) {
                let path = repo.join(previous.path);
                if !fs::read(&path).is_ok_and(|bytes| bytes == text.as_bytes()) {
                    why.push_str(&format!(
                        "; {} changed or unreadable during publication, retained",
                        previous.path
                    ));
                } else {
                    let restored = if let Some(backup) = old {
                        replace(backup, &path)
                    } else {
                        fs::remove_file(&path)
                    };
                    if let Err(failure) = restored {
                        why.push_str(&format!("; cannot restore {}: {failure}", previous.path));
                    } else {
                        continue;
                    }
                }
                if let Some(saved) = old.as_mut().and_then(|stage| stage.0.take()) {
                    why.push_str(&format!(
                        "; original {} preserved at {}",
                        previous.path,
                        saved.display()
                    ));
                }
            }
            return err(why);
        }
    }
    Ok(())
}

/// Reports `text` to `output`'s file, or with `check` compares it with the committed file; one line either way.
fn deliver(out: &mut Out, repo: &Path, output: &Output, text: &str, tracks: usize, check: bool) -> Result<bool> {
    let path = repo.join(output.path);
    let size = text.len();
    if !check {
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
    for root in std::iter::once(&options.folder).chain(&options.hall_folder) {
        if !root.is_dir() {
            return err(format!("not a band log directory: {}", root.display()));
        }
    }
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
    if analyses.is_empty() {
        return err(format!("no usable venue logs in {}", options.folder.display()));
    }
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
    let mut outputs = vec![(TRACK_DATA, text, analyses.len())];
    if let Some(hall) = &options.hall_folder {
        let keys = hall_keys(repo)?;
        let analyses = analyse_keys(&mut out, &keys, hall, &inputs, &HALL_TRACK_DATA, options.gaps)?;
        if analyses.is_empty() {
            return err(format!("no usable hall logs in {}", hall.display()));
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
            outputs.push((HALL_TRACK_DATA, text, analyses.len()));
        }
    }
    // Both sources must be ready before the first output can change.
    if !options.check {
        publish(repo, &outputs)?;
    }
    for (output, text, count) in outputs {
        ok &= deliver(&mut out, repo, &output, &text, count, options.check)?;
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

#[cfg(test)]
mod publication {
    use super::*;

    #[test]
    fn stages_beside_each_output_and_cleans_up() -> std::result::Result<(), Box<dyn std::error::Error>> {
        let root = luaubundle::TempDir::new("trackanalysis-output-")?;
        let repo = root.path().join("checkout");
        for output in [TRACK_DATA, HALL_TRACK_DATA] {
            let path = repo.join(output.path);
            fs::create_dir_all(path.parent().ok_or("missing parent")?)?;
            let stage = Stage::write(&path, b"candidate")?;
            let temp = stage.0.clone().ok_or("not staged")?;
            assert_eq!(temp.parent(), path.parent());
            assert_eq!(fs::read(&temp)?, b"candidate");
            drop(stage);
            assert!(!temp.exists());
        }
        publish(
            &repo,
            &[(TRACK_DATA, "venue".into(), 1), (HALL_TRACK_DATA, "hall".into(), 1)],
        )?;
        assert_eq!(fs::read_to_string(repo.join(TRACK_DATA.path))?, "venue");
        assert_eq!(fs::read_to_string(repo.join(HALL_TRACK_DATA.path))?, "hall");
        Ok(())
    }

    #[test]
    fn failed_restore_keeps_the_original_at_the_reported_path() -> std::result::Result<(), Box<dyn std::error::Error>> {
        let repo = luaubundle::TempDir::new("trackanalysis-recovery-")?;
        let venue = repo.path().join(TRACK_DATA.path);
        let parent = venue.parent().ok_or("no folder")?;
        fs::create_dir_all(parent)?;
        fs::write(&venue, b"original")?;
        let mut published = false;
        let outputs = [(TRACK_DATA, "new".into(), 1), (HALL_TRACK_DATA, "hall".into(), 1)];
        let result = publish_with(repo.path(), &outputs, |stage, destination| {
            if published {
                return Err(std::io::Error::other("injected rename failure"));
            }
            published = true;
            stage.replace(destination)
        });
        let why = result.err().ok_or("accepted failed restore")?.to_string();
        assert!(why.contains("cannot restore"));
        let backup = Path::new(why.rsplit_once(" preserved at ").ok_or("backup not diagnosed")?.1);
        assert_eq!(backup.parent(), Some(parent));
        assert_eq!(fs::read(backup)?, b"original");
        assert_eq!(fs::read(&venue)?, b"new");
        assert_eq!(fs::read_dir(parent)?.count(), 2);
        Ok(())
    }

    #[test]
    fn second_replacement_failure_restores_the_first_file() -> std::result::Result<(), Box<dyn std::error::Error>> {
        let repo = luaubundle::TempDir::new("trackanalysis-test-")?;
        let venue = repo.path().join(TRACK_DATA.path);
        fs::create_dir_all(venue.parent().ok_or("no folder")?)?;
        fs::write(&venue, "original")?;
        let hall = repo.path().join(HALL_TRACK_DATA.path);
        let outputs = [(TRACK_DATA, "new".into(), 1), (HALL_TRACK_DATA, "hall".into(), 1)];
        let result = publish_with(repo.path(), &outputs, |stage, destination| {
            if *destination == hall {
                fs::create_dir(&hall)?;
            }
            stage.replace(destination)
        });
        assert!(result.is_err());
        assert_eq!(fs::read_dir(hall.parent().ok_or("missing parent")?)?.count(), 2);
        assert_eq!(fs::read_to_string(venue)?, "original");
        Ok(())
    }
}
