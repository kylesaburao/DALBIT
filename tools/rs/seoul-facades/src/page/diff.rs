//! `--diff <ref>`: the run's Towers pages against the committed ones at a ref, through `plandiff`'s per-element report.
//!
//! The Python pages carry no element ids of the Rust run's, so both sides group their parts by what they share: the
//! tower, a part's outermost Model (each tower's container Model is named by its key on both sides); a part in no
//! Model is in [`NO_TOWER`]. Both sides are read the same way, from module texts in memory: the ref's through `git
//! show`, the run's as it writes them.

use std::collections::BTreeMap;
use std::path::Path;
use std::process::Command;

use geom::{RowAngles, Vec3};
use luaupage::{Error as LuauError, Map, ModuleText, Page, ResolveProblem, Value, parse_page, resolve};
use seoul_core::ElementRows;
use seoul_core::assemble::headers::{MODULE_EXT, section_module};
use seoul_core::decode::{DecodedSection, decode_section};
use seoul_core::rows::{Ref, Shape};

use crate::page::element::SECTION;
use crate::page::files::{PAGES_DIR, is_section_file};
use crate::run::error::{Result, RunError};

/// The element of a part in no Model.
pub const NO_TOWER: &str = "section";
/// A require path's prefix (`./<Name>`, luaupage's page layout).
const REQUIRE_PREFIX: &str = "./";
/// The report's name for the run's side.
pub const RUN_LABEL: &str = "towers (seoul-facades)";

/// The committed section module and pages of the Towers at `git_ref` in the repo at `repo`, by module name.
pub fn modules_at(repo: &Path, git_ref: &str) -> Result<BTreeMap<String, String>> {
    let listing = git(repo, &["ls-tree", "--name-only", git_ref, &format!("{PAGES_DIR}/")])?;
    let mut out = BTreeMap::new();
    for path in listing.lines() {
        let file = path.rsplit('/').next().unwrap_or(path);
        if !is_section_file(SECTION, file) {
            continue;
        }
        let text = git(repo, &["show", &format!("{git_ref}:{path}")])?;
        out.insert(file.trim_end_matches(MODULE_EXT).to_owned(), text);
    }
    Ok(out)
}

/// The run's modules by name.
pub fn modules_of(modules: &[ModuleText]) -> BTreeMap<String, String> {
    modules.iter().map(|m| (m.name.clone(), m.text.clone())).collect()
}

/// The section table resolved from its module texts.
pub fn read_table(texts: &BTreeMap<String, String>) -> Result<Map> {
    let name = section_module(SECTION);
    let entry = texts
        .get(&name)
        .ok_or_else(|| RunError::Value(format!("no module {name}")))?;
    let mut load = |path: &str| -> luaupage::Result<Page> {
        let module = path.strip_prefix(REQUIRE_PREFIX).unwrap_or(path);
        match texts.get(module) {
            Some(text) => parse_page(text),
            None => Err(LuauError::Resolve {
                module: path.to_owned(),
                problem: ResolveProblem::RequirePath(path.to_owned()),
            }),
        }
    };
    match resolve(parse_page(entry)?, &name, &mut load)? {
        Value::Map(table) => Ok(table),
        _ => Err(RunError::Value(format!("{name} doesn't return a table"))),
    }
}

/// The section read from its module texts.
pub fn read_modules(texts: &BTreeMap<String, String>) -> Result<DecodedSection> {
    Ok(decode_section(SECTION, &read_table(texts)?)?)
}

/// Every part of a decoded section (global references) as the diff's part, in its tower's element.
pub fn parts_by_tower(rows: &ElementRows) -> Vec<plandiff::Part> {
    rows.parts
        .iter()
        .map(|p| {
            let at = |m: [geom::Milli; 3]| Vec3::new(m[0].to_f64(), m[1].to_f64(), m[2].to_f64());
            let [yaw, pitch, roll] = p.angles.map(geom::Milli::to_f64);
            plandiff::Part::from_row(
                root_model(rows, &p.model),
                shape(p.shape),
                at(p.centre),
                at(p.size),
                RowAngles { yaw, pitch, roll },
                p.finish.as_str(),
                p.flags.as_str(),
            )
        })
        .collect()
}

/// The text report of the run's section table `ours` against `theirs`, the committed one at `git_ref`.
pub fn report(theirs: &Map, ours: &Map, git_ref: &str) -> Result<String> {
    let theirs = decode_section(SECTION, theirs)?;
    let mine = decode_section(SECTION, ours)?;
    let options = plandiff::Options {
        label_a: format!("{SECTION} pages at {git_ref}"),
        label_b: RUN_LABEL.to_owned(),
        ..plandiff::Options::default()
    };
    let diff = plandiff::diff(&parts_by_tower(&theirs.rows), &parts_by_tower(&mine.rows), &options)?;
    Ok(diff.text())
}

/// The name of the outermost Model above `model` (global references), or [`NO_TOWER`].
fn root_model(rows: &ElementRows, model: &Ref) -> String {
    let mut at = model.clone();
    let mut name = NO_TOWER.to_owned();
    // A parent chain is at most as long as the Models list; a longer one is a cycle and stops there.
    for _ in 0..=rows.models.len() {
        let Ref::Local(i) = at else {
            break;
        };
        let Some(m) = usize::try_from(i)
            .ok()
            .and_then(|i| i.checked_sub(1))
            .and_then(|i| rows.models.get(i))
        else {
            break;
        };
        name.clone_from(&m.name);
        at = m.parent.clone();
    }
    name
}

/// The diff's shape of a row's shape.
fn shape(s: Shape) -> plandiff::Shape {
    match s {
        Shape::Box => plandiff::Shape::Block,
        Shape::Wedge => plandiff::Shape::Wedge,
        Shape::Cyl => plandiff::Shape::Cylinder,
        Shape::Ball => plandiff::Shape::Ball,
        Shape::Ring => plandiff::Shape::Ring,
    }
}

/// A git command's stdout in `repo`; a failed command is an error with its stderr.
pub fn git(repo: &Path, args: &[&str]) -> Result<String> {
    let out = Command::new("git")
        .arg("-C")
        .arg(repo)
        .args(args)
        .output()
        .map_err(|e| RunError::io(repo, e))?;
    if !out.status.success() {
        return Err(RunError::Git(format!(
            "git {}: {}",
            args.join(" "),
            String::from_utf8_lossy(&out.stderr).trim()
        )));
    }
    String::from_utf8(out.stdout).map_err(|e| RunError::Git(format!("git {}: {e}", args.join(" "))))
}
