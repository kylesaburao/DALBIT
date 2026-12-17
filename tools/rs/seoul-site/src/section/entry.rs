//! The page entry (`site_plan`): the Site built on the machine pool ([`super::build_from`]), its page written
//! ([`super::page`]), the committed page compared byte for byte, and the per-element diff report against it
//! (`crate::diff`, side A read before anything is written), with the checks: layer 5's and the page's P checks
//! (`checks::page`) over the written page decoded, reported over the tier table.
//!
//! - The built page is always written under `tools/rs/seoul-site/out/` ([`OUT_DIR`], gitignored) with the diff report
//!   ([`crate::diff::TEXT_FILE`], [`crate::diff::CSV_FILE`]) beside it, so `--check` reports the diff too.
//! - [`Mode::Write`] also writes the page's modules into `studio/context`.

use std::path::{Path, PathBuf};

use common::machine_lock::{FULL_RUN_LOCK, Pool, inherited_slots};
use graph::Executor;
use seoul_core::decode::read_section;

use crate::checks::outcome::{report as check_report, tier_table};
use crate::checks::page::{chunk_parts, part_count, tables_fresh};
use crate::diff::stage_b::{east_edges, footprint_boxes};
use crate::diff::{CSV_FILE, Causes, TEXT_FILE, report};
use crate::error::SiteError;
use crate::names::ids::RAMP;
use crate::oracle::{PAGES, SECTION};
use crate::section::page::{Page, page, paths, write};
use crate::section::{RepoInputs, build_from};

/// The run's own output folder under the repo (gitignored): the built page and the diff report.
pub const OUT_DIR: &str = "tools/rs/seoul-site/out";
/// The built page's folder under [`OUT_DIR`].
pub const OUT_PAGES: &str = "pages";

/// What the entry does with the page.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Mode {
    /// Compare it with the committed page.
    Check,
    /// Write it over the committed page.
    Write,
}

/// What a run found.
#[derive(Clone, Debug)]
pub struct Outcome {
    /// The page.
    pub page: Page,
    /// Whether every module equals the committed file (before any write).
    pub same: bool,
    /// The diff's changes in no named cause.
    pub unexplained: usize,
    /// The files written (the out folder's, then `studio/context`'s with [`Mode::Write`]).
    pub written: Vec<PathBuf>,
    /// The checks' report lines (layer 5's and the page's P checks, over the tier table).
    pub checks: Vec<String>,
    /// Whether a blocking check failed.
    pub blocking_fail: bool,
}

/// An io failure at `path`.
fn io(path: &Path, e: std::io::Error) -> SiteError {
    SiteError::Name(format!("{}: {e}", path.display()))
}

/// Runs the entry on the repo at `root` (module doc).
pub fn run(root: &Path, mode: Mode) -> Result<Outcome, SiteError> {
    let pool = Pool::new(FULL_RUN_LOCK, None, inherited_slots(|k| std::env::var_os(k)))
        .map_err(|e| io(Path::new(FULL_RUN_LOCK), e))?;
    let exec = Executor::new(&pool, None, pool.size());
    let inputs = RepoInputs::load(root)?;
    let build = build_from(&inputs, &exec, true)?;
    let page = page(&build, &inputs.finishes)?;
    let folder = root.join(PAGES);
    let committed = read_section(&folder, SECTION)?;
    let same = paths(&folder, &page)
        .iter()
        .zip(&page.modules)
        .all(|(p, m)| std::fs::read(p).is_ok_and(|b| b == m.text.as_bytes()));
    let out = root.join(OUT_DIR);
    let mut written = write(&out.join(OUT_PAGES), &page)?;
    let built = read_section(&out.join(OUT_PAGES), SECTION)?;
    let ramp = build
        .view
        .openings
        .iter()
        .flatten()
        .find(|o| o.key == RAMP.key)
        .map(|o| o.rect);
    let boxes = footprint_boxes(&build.view.footprints, &build.view.block.plate_cuts);
    let edges = east_edges(build.view.frame.east, build.view.district.plates_east);
    let causes = Causes::new(build.view.district.joint, ramp)
        .with_footprints(boxes)
        .with_east_edges(edges);
    let diff = report(&committed, &built, &causes).map_err(|e| SiteError::Name(e.to_string()))?;
    for (name, text) in [(TEXT_FILE, diff.text()), (CSV_FILE, diff.csv())] {
        let path = out.join(name);
        std::fs::write(&path, text).map_err(|e| io(&path, e))?;
        written.push(path);
    }
    let pieces: Vec<_> = build
        .elements()?
        .into_iter()
        .flat_map(|(_, e)| e.facts.pieces)
        .collect();
    let mut outcomes = build.outcomes()?;
    outcomes.push(chunk_parts(&built.rows)?);
    outcomes.push(part_count(&built.rows, &pieces)?);
    outcomes.push(tables_fresh(&built.rows, &page.elements)?);
    let table = tier_table(root)?;
    let report = check_report(&table, &outcomes)?;
    let blocking_fail = report.counts().blocking_fail > 0;
    written.extend(publish(mode, blocking_fail, &folder, &page)?);
    Ok(Outcome {
        unexplained: diff.unexplained().len(),
        checks: report.lines(),
        blocking_fail,
        page,
        same,
        written,
    })
}

/// The diagnostic copy is independent of publication to the served folder.
fn publish(mode: Mode, blocked: bool, folder: &Path, page: &Page) -> Result<Vec<PathBuf>, SiteError> {
    if mode == Mode::Write && !blocked {
        write(folder, page)
    } else {
        Ok(Vec::new())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_rejected_site_keeps_the_previous_page() -> Result<(), Box<dyn std::error::Error>> {
        let folder = std::env::temp_dir().join(format!("site-reject-{}", std::process::id()));
        std::fs::create_dir(&folder)?;
        let module = luaupage::ModuleText {
            name: "Site".into(),
            text: "candidate".into(),
        };
        let page = Page {
            modules: vec![module],
            elements: vec![],
            hidden: vec![],
        };
        let path = &paths(&folder, &page)[0];
        std::fs::write(path, "original")?;
        assert!(publish(Mode::Write, true, &folder, &page)?.is_empty());
        assert_eq!(std::fs::read_to_string(path)?, "original");
        assert_eq!(publish(Mode::Write, false, &folder, &page)?.len(), 1);
        assert_eq!(std::fs::read_to_string(path)?, "candidate");
        std::fs::remove_file(path)?;
        std::fs::remove_dir(folder)?;
        Ok(())
    }
}
