//! `towers`: the Towers section's run, pages and facts (brief 64 R1), the interim binary until the `seoul` binary
//! registers sections (rust-roof P19; then it is `seoul --only Towers`).
//!
//! ```text
//! towers --check | --write [--element <id>] [--diff <ref> [--label <text>]] [--facts]
//! ```
//!
//! Run from inside the repo: its root is the working directory's git toplevel. The run reads Kit and the archive
//! there and the shared cache (`cache/towers/` at the main checkout's root).
//!
//! - `--check` makes the pages (`studio/context/SeoulPlanTowers*.luau`, an earlier page this run doesn't need as an
//!   empty table), the facts consumed by Site and Below (`--facts` is accepted for compatibility), and the clients' plan with the run's
//!   `Towers` table (`page::show_plan`, every other byte of the file kept), and, with `page::park_plan`'s switch
//!   `PARK_RUNTIME` on, the SKY GATE park's page (`studio/context/SkyGateParkPlan.luau`, from the park's plan, which
//!   skygate-sky's filler `game::fitout::skygate_sky::park_plan_at` gives once before the run and the run's park hooks
//!   share); compares each with the file
//!   on disk and exits 1 when any differs; it runs the Towers checks on every tower's stage 2 built afresh (`run::checks`), prints
//!   every check line (`PASS`, `FAIL`, `WARN`, `EXCEPTED`), each check it doesn't run (`NOT RUN`) or runs in part
//!   (`PARTIAL`) and the summary, and exits 4 on a blocking `FAIL`;
//! - `--write` runs the same checks and writes changed files only if no blocking check failed;
//! - `--element <id>` runs the element's tower's stage 2 whatever the cache holds and prints the element's line;
//! - `--diff <ref>` prints the per-tower diff report against the committed Towers pages at `<ref>`, and writes the
//!   deploy driver's expected diff (`tools/rs/seoul-facades/out/expected-Towers.json`, gitignored), with the turn's
//!   `--label`.
//!
//! It prints each tower's start seed, elements, parts and whether its stage 2 ran, the total, and the run's time.

use std::path::{Path, PathBuf};
use std::process::ExitCode;
use std::time::Instant;

use cache::Cache;
use checks::{PASS_EXIT, TierTable};
use seoul_facades::checks::{TIER_TABLE, report as checks_report};
use seoul_facades::facts::{FACTS_PATH, facts, to_json};
use seoul_facades::game::fitout::skygate_sky;
use seoul_facades::lower::finish::finish;
use seoul_facades::names::ElementId;
use seoul_facades::page::diff::{git, modules_at, modules_of, read_table, report};
use seoul_facades::page::element::{SECTION, rows_id};
use seoul_facades::page::expected::{EXPECTED_PATH, element_hashes, expected, to_json as expected_json};
use seoul_facades::page::files::{Compare, FileText, PAGES_DIR, check, section_files, write};
use seoul_facades::page::pages;
use seoul_facades::page::park_plan::{self, PARK_RUNTIME};
use seoul_facades::run::checks::{NOT_RUN, PARTIAL};
use seoul_facades::run::entries::TOOL;
use seoul_facades::run::{RunError, RunInputs, RunOut, run};

/// The usage line.
const USAGE: &str = "usage: towers --check | --write [--element <id>] [--diff <ref> [--label <text>]] [--facts]";
/// Every file is the run's.
const EXIT_SAME: u8 = 0;
/// `--check`: a file differs.
const EXIT_DIFFERS: u8 = 1;
/// A usage error.
const EXIT_USAGE: u8 = 2;
/// The run failed.
const EXIT_FAILED: u8 = 3;
/// A blocking Towers check failed (whether or not a file differs).
const EXIT_CHECK_FAILED: u8 = 4;
/// The finish map's name in the cache keys: L2's map, [`finish`].
const FINISH_NAME: &str = "lower::finish";

/// What the command line asks.
struct Args {
    /// `--write` (else `--check`).
    write: bool,
    /// `--element <id>`.
    element: Option<ElementId>,
    /// `--diff <ref>`.
    diff: Option<String>,
    /// `--label <text>`.
    label: Option<String>,
}

fn main() -> ExitCode {
    let args = match parse(std::env::args().skip(1)) {
        Ok(args) => args,
        Err(why) => {
            eprintln!("towers: {why}\n{USAGE}");
            return ExitCode::from(EXIT_USAGE);
        }
    };
    match go(&args) {
        Ok(code) => ExitCode::from(code),
        Err(e) => {
            eprintln!("towers: FAIL {e}");
            ExitCode::from(EXIT_FAILED)
        }
    }
}

/// The arguments, or what is wrong with them.
fn parse(mut it: impl Iterator<Item = String>) -> Result<Args, String> {
    let (mut mode, mut element, mut diff, mut label) = (None, None, None, None);
    let mut facts = false;
    while let Some(arg) = it.next() {
        match arg.as_str() {
            "--check" | "--write" if mode.is_none() => mode = Some(arg == "--write"),
            "--element" if element.is_none() => {
                let text = it.next().ok_or("--element needs an element id")?;
                element = Some(text.parse::<ElementId>().map_err(|e| e.to_string())?);
            }
            "--diff" if diff.is_none() => diff = Some(it.next().ok_or("--diff needs a ref")?),
            "--label" if label.is_none() => label = Some(it.next().ok_or("--label needs a text")?),
            "--facts" if !facts => facts = true,
            other => return Err(format!("unexpected argument {other:?}")),
        }
    }
    if label.is_some() && diff.is_none() {
        return Err("--label labels --diff's expected diff".to_owned());
    }
    Ok(Args {
        write: mode.ok_or("one of --check and --write")?,
        element,
        diff,
        label,
    })
}

/// The run (module doc); its exit code.
fn go(args: &Args) -> Result<u8, RunError> {
    let started = Instant::now();
    let here = std::env::current_dir().map_err(|e| RunError::io(".", e))?;
    let root = PathBuf::from(git(&here, &["rev-parse", "--show-toplevel"])?.trim());
    let cache = Cache::open_shared(&root, TOOL)?;
    let park = park_plan::plan(PARK_RUNTIME, || skygate_sky::park_plan_at(&root))?;
    let out = run(
        &RunInputs {
            repo: &root,
            finish: &finish,
            finish_name: FINISH_NAME,
            rebuild: args.element.map(|e| e.tower),
            checks: true,
            park: park.as_ref(),
        },
        &cache,
    )?;
    summary(&out, args.element.as_ref())?;
    let pages = pages(&out)?;
    let mut files = section_files(&root.join(PAGES_DIR), SECTION, &pages.modules)?;
    files.push(FileText {
        path: root.join(FACTS_PATH),
        text: to_json(&facts(&out)?)?,
    });
    files.push(seoul_facades::page::show_plan::file(&root, &out)?);
    files.extend(park_plan::files(&root.join(PAGES_DIR), park.as_ref())?);
    let table = TierTable::load(&root.join(TIER_TABLE)).map_err(RunError::Check)?;
    let verdict = checks_report(&table, out.checks)?;
    for line in verdict.lines() {
        println!("{line}");
    }
    for (id, why) in NOT_RUN {
        println!("towers: NOT RUN {id}: {why}");
    }
    for (id, why) in PARTIAL {
        println!("towers: PARTIAL {id}: {why}");
    }

    let accepted = verdict.exit_code() == PASS_EXIT;
    let code = if args.write {
        publish(&root, &files, accepted)?
    } else {
        let states = check(&files)?;
        let mut differ = 0;
        for (f, state) in files.iter().zip(&states) {
            let word = match state {
                Compare::Same => "same",
                Compare::Differs => "differs",
                Compare::Missing => "missing",
            };
            if *state != Compare::Same {
                differ += 1;
            }
            println!("towers: {word} {}", shown(&root, &f.path));
        }
        println!("towers: --check files: {differ} of {} differ", files.len());
        if !accepted {
            EXIT_CHECK_FAILED
        } else if differ == 0 {
            EXIT_SAME
        } else {
            EXIT_DIFFERS
        }
    };
    if code == EXIT_CHECK_FAILED {
        return Ok(code);
    }
    if let Some(git_ref) = &args.diff {
        let theirs = read_table(&modules_at(&root, git_ref)?)?;
        let ours = read_table(&modules_of(&pages.modules))?;
        print!("{}", report(&theirs, &ours, git_ref)?);
        let expected = expected(
            element_hashes(&theirs)?.as_ref(),
            &element_hashes(&ours)?.unwrap_or_default(),
            args.label.as_deref(),
        );
        let path = root.join(EXPECTED_PATH);
        write(&[FileText {
            path: path.clone(),
            text: expected_json(&expected)?,
        }])?;
        println!(
            "towers: expected diff ({}: {} changed, {} added, {} removed) in {}",
            expected.route,
            expected.changed.len(),
            expected.added.len(),
            expected.removed.len(),
            shown(&root, &path)
        );
    }
    println!("towers: {:.2} s", started.elapsed().as_secs_f64());
    Ok(code)
}

/// A blocked run must leave pages and their dependent facts untouched.
fn publish(root: &Path, files: &[FileText], accepted: bool) -> Result<u8, RunError> {
    if !accepted {
        return Ok(EXIT_CHECK_FAILED);
    }
    for path in write(files)? {
        println!("towers: wrote {}", shown(root, &path));
    }
    Ok(EXIT_SAME)
}

/// Prints each tower's line, the total and the asked element's line.
fn summary(out: &RunOut, element: Option<&ElementId>) -> Result<(), RunError> {
    for t in &out.towers {
        let how = if t.built { "built" } else { "from cache" };
        println!(
            "towers: {} seed {}, {} elements ({how}), {} parts",
            t.tower.key(),
            t.seed,
            t.index.elements.len(),
            t.parts
        );
    }
    let parts: usize = out.towers.iter().map(|t| t.parts).sum();
    println!("towers: {parts} parts in {} elements", out.elements.len());
    if let Some(id) = element {
        let rows_id = rows_id(id)?;
        let found = out
            .elements
            .iter()
            .find(|e| e.id == rows_id)
            .ok_or_else(|| RunError::Value(format!("{id}: no such element in the run")))?;
        println!(
            "towers: element {id}: {} parts, {} models, {} Meta rows",
            found.parts.len(),
            found.models.len(),
            found.meta.len()
        );
    }
    Ok(())
}

/// A path relative to the repo's root, for the report.
fn shown(root: &Path, path: &Path) -> String {
    path.strip_prefix(root).unwrap_or(path).display().to_string()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn blockers_preserve_both_tower_pages_and_facts() -> Result<(), Box<dyn std::error::Error>> {
        let root = std::env::temp_dir().join(format!("tower-output-{}", std::process::id()));
        std::fs::create_dir(&root)?;
        let files = ["page.luau", "facts.json"].map(|name| FileText {
            path: root.join(name),
            text: "candidate".into(),
        });
        for file in &files {
            std::fs::write(&file.path, "original")?;
        }
        assert_eq!(publish(&root, &files, false)?, EXIT_CHECK_FAILED);
        for file in &files {
            assert_eq!(std::fs::read_to_string(&file.path)?, "original");
        }
        assert_eq!(publish(&root, &files, true)?, EXIT_SAME);
        for file in &files {
            assert_eq!(std::fs::read_to_string(&file.path)?, "candidate");
            std::fs::remove_file(&file.path)?;
        }
        std::fs::remove_dir(root)?;
        Ok(())
    }
}
