//! The fill's glue: reads the files, runs [`fill`], writes the list and the snippet, and words the report.

use std::fs;
use std::path::{Path, PathBuf};

use crate::cli::{FORCE, Options};
use crate::csv;
use crate::error::Error;
use crate::fill::{Problem, fill};
use crate::list::{self, Format};
use crate::studio;

/// The default filled list's stem, beside the list.
pub const OUT_STEM: &str = "upload_ids";
/// The default snippet's file name, beside the list.
pub const SNIPPET_NAME: &str = "upload_ids_studio.luau";

/// The run's output.
#[derive(Debug)]
pub struct Report {
    /// The lines to print, the verdict last.
    pub text: String,
    /// Whether every upload has an id.
    pub pass: bool,
}

fn read(path: &Path) -> Result<String, Error> {
    fs::read_to_string(path).map_err(|error| Error::io("read", path, error))
}

fn write(path: &Path, text: &str) -> Result<(), Error> {
    fs::write(path, text).map_err(|error| Error::io("write", path, error))
}

/// Runs the fill for `options`.
pub fn run(options: &Options) -> Result<Report, Error> {
    if let Some(out) = options.out.as_ref().filter(|out| !options.force && out.exists()) {
        return Ok(Report {
            text: format!("FAIL {} exists ({FORCE} overwrites it)\n", out.display()),
            pass: false,
        });
    }
    let csv_name = options.csv.display().to_string();
    let list_name = options.list.display().to_string();
    let assets = csv::parse(&read(&options.csv)?, &csv_name)?;
    let extension = options.list.extension().and_then(|e| e.to_str()).unwrap_or_default();
    let format =
        Format::of_extension(extension).ok_or_else(|| Error::format(&list_name, 0, "not a .tsv or .md upload list"))?;
    let upload_list = list::parse(&read(&options.list)?, format, &list_name)?;
    let readback = match &options.studio {
        Some(path) => studio::parse_readback(&read(path)?),
        None => studio::Studio::new(),
    };
    let outcome = fill(&upload_list.entries, &assets, &readback);

    let beside = options.list.parent().map(Path::to_path_buf).unwrap_or_default();
    let out = options
        .out
        .clone()
        .unwrap_or_else(|| beside.join(format!("{OUT_STEM}.{extension}")));
    write(&out, &upload_list.render(&outcome.ids))?;

    let mut lines: Vec<String> = Vec::new();
    for problem in &outcome.problems {
        let entry = &upload_list.entries[problem.entry()];
        let who = format!("{} ({})", entry.name, entry.kind);
        lines.push(match problem {
            Problem::Unmatched { .. } => format!("UNMATCHED {who}"),
            Problem::NeedsStudio { model, .. } => {
                format!("UNMATCHED {who}: its Mesh row is missing, Studio reads it from Model {model}")
            }
            Problem::Ambiguous { ids, .. } => format!("AMBIGUOUS {who}: {}", ids.join(", ")),
            Problem::Taken { id, .. } => format!("AMBIGUOUS {who}: id {id} is another upload's too"),
        });
    }
    for name in &outcome.unused_studio {
        lines.push(format!(
            "IGNORED {name}: no upload waits for a Studio read of that name"
        ));
    }
    let models = outcome.needs_studio(&upload_list.entries);
    if !models.is_empty() {
        let snippet_path: PathBuf = options.snippet.clone().unwrap_or_else(|| beside.join(SNIPPET_NAME));
        write(&snippet_path, &studio::snippet(&models))?;
        lines.push(format!(
            "snippet: {} reads {} Models' MeshIds (execute_luau, save its lines to a file, rerun with --studio <file>)",
            snippet_path.display(),
            models.len()
        ));
    }
    let [exact, filtered, from_studio] = outcome.counts;
    let kept = upload_list.entries.iter().filter(|e| e.id.is_some()).count();
    lines.push(format!(
        "wrote {}: {} of {} uploads have an id ({exact} exact, {filtered} filtered, {from_studio} Studio, {kept} kept)",
        out.display(),
        outcome.ids.len() + kept,
        upload_list.entries.len()
    ));
    let pass = outcome.problems.is_empty();
    lines.push(if pass {
        format!("PASS {} filled", outcome.ids.len())
    } else {
        format!("FAIL {} unmatched", outcome.problems.len())
    });
    Ok(Report {
        text: lines.join("\n") + "\n",
        pass,
    })
}
