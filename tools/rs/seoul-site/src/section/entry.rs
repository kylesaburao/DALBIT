//! The page entry (`site_plan`): the Site built on the machine pool ([`super::build_from`]), its page written
//! ([`super::page`]), the committed page compared byte for byte, and the per-element diff report against it
//! (`crate::diff`, side A read before anything is written).
//!
//! - The built page is always written under `tools/rs/seoul-site/out/` ([`OUT_DIR`], gitignored) with the diff report
//!   ([`crate::diff::TEXT_FILE`], [`crate::diff::CSV_FILE`]) beside it, so `--check` reports the diff too.
//! - [`Mode::Write`] also writes the page's modules into `studio/context`.

use std::path::{Path, PathBuf};

use common::machine_lock::{FULL_RUN_LOCK, Pool, inherited_slots};
use graph::Executor;
use seoul_core::decode::read_section;

use crate::diff::{CSV_FILE, Causes, TEXT_FILE, report};
use crate::error::SiteError;
use crate::names::ids::RAMP;
use crate::oracle::{PAGES, SECTION};
use crate::register::CheckPlan;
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
    let build = build_from(&inputs, &exec, &CheckPlan::default())?;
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
    let diff = report(&committed, &built, &Causes::new(build.view.district.joint, ramp))
        .map_err(|e| SiteError::Name(e.to_string()))?;
    for (name, text) in [(TEXT_FILE, diff.text()), (CSV_FILE, diff.csv())] {
        let path = out.join(name);
        std::fs::write(&path, text).map_err(|e| io(&path, e))?;
        written.push(path);
    }
    if mode == Mode::Write {
        written.extend(write(&folder, &page)?);
    }
    Ok(Outcome {
        unexplained: diff.unexplained().len(),
        page,
        same,
        written,
    })
}
