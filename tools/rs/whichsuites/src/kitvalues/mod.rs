//! Kit's values at the base and at the head, compared: which blocks' evaluated values differ, so a change that moves
//! Kit's code between its files with every value the same, or edits only comments and layout, reaches no Kit reader,
//! and a value change reaches only the readers of the blocks whose values differ (the values Kit computes from it
//! included, as they differ too; a function by its own code, so a local read only inside function bodies can change
//! unseen).
//!
//! Each side's sources ([`sources`]: the entry module, the siblings its text requires, the plan module and the stubs'
//! host; the base's from git, the head's from the working tree) are evaluated by `luau` under the stubs every offline
//! load of Kit uses ([`dump`]), the script written to a temporary file. A function's value is the module and line its
//! definition starts on, and its code is read from that module's text ([`functext`]). [`compare`] lists the paths
//! that differ (a value, a path on one side only, a function whose code differs or can't be read on a side, and a
//! path holding a table met first at a path that differs) and
//! makes the [`KitChange`]: the blocks, the `Block.Key` sections, each path's last key as a field, and the paths only
//! the base holds as deleted. Kit.Palette's values are named in strings elsewhere in Kit, so a difference there isn't
//! decided here. When either side can't be read, written or evaluated, [`change_between`] says why and the caller
//! reads Kit's changed lines instead.

pub mod compare;
pub mod dump;
pub mod functext;
pub mod sources;

use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::path::PathBuf;
use std::sync::atomic::{AtomicUsize, Ordering};

use crate::kitmap::KitChange;
use dump::Dump;
use sources::KitSources;

/// How many dump scripts this process has written: with the process id, each script's file is its own, as runs in
/// one process (the tests) can overlap.
static SCRIPTS_WRITTEN: AtomicUsize = AtomicUsize::new(0);
/// The dump script's file name, before the process id, the serial and the side.
const SCRIPT_PREFIX: &str = "which_suites-kit-values";
/// The base side's name in the script's file name and in messages.
const BASE_SIDE: &str = "base";
/// The head side's name.
const HEAD_SIDE: &str = "head";
/// The dump script's extension.
const SCRIPT_EXT: &str = ".luau";

/// One side's dump and each module's text by the name the dump gives it.
struct Side {
    dump: Dump,
    texts: BTreeMap<String, String>,
}

impl compare::FunctionText for Side {
    fn code(&self, location: &str) -> Option<String> {
        let (module, line) = location.rsplit_once(dump::LOCATION_COLON)?;
        functext::code_at(self.texts.get(module)?, line.parse().ok()?)
    }
}

/// A temporary file removed when dropped.
struct Scratch(PathBuf);

impl Drop for Scratch {
    fn drop(&mut self) {
        // Best effort: a file left in the temp dir costs nothing a run reads.
        let _ = fs::remove_file(&self.0);
    }
}

/// Evaluates one side's sources, `name` telling the sides apart.
fn evaluate(sources: &KitSources, name: &str) -> Result<Side, String> {
    let serial = SCRIPTS_WRITTEN.fetch_add(1, Ordering::Relaxed);
    let file = format!("{SCRIPT_PREFIX}-{}-{serial}-{name}{SCRIPT_EXT}", std::process::id());
    let script = Scratch(std::env::temp_dir().join(file));
    fs::write(&script.0, dump::script(sources)).map_err(|error| format!("the dump can't be written ({error})"))?;
    let dump = dump::run(&script.0).map_err(|why| format!("{name}: {why}"))?;
    let texts = sources
        .files()
        .into_iter()
        .map(|(path, text)| (sources::module_name(path).to_owned(), text.to_owned()))
        .collect();
    Ok(Side { dump, texts })
}

/// The change between the `base` and `head` sources by their values, or why the values can't decide it.
pub fn change_between(base: &KitSources, head: &KitSources) -> Result<KitChange, String> {
    let base = evaluate(base, BASE_SIDE)?;
    let head = evaluate(head, HEAD_SIDE)?;
    let sides = compare::Sides {
        base: &base,
        head: &head,
    };
    let paths = compare::differing(&base.dump, &head.dump, &sides);
    let deleted: BTreeSet<String> = paths.iter().filter(|p| !head.dump.contains_key(*p)).cloned().collect();
    compare::change_of(&paths, &deleted)
}
