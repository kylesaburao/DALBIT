//! Two sides' dumps compared: the paths whose value differs, is on one side only, or is a function whose code differs,
//! each kept only where no path above it differs; and the [`KitChange`] they make.

use std::collections::BTreeSet;

use super::dump::{Dump, FUNCTION_CLOSE, FUNCTION_OPEN, NAME_SEGMENT, SEGMENT_SEPARATOR};
use crate::kitmap::sections::SECTION_DOT;
use crate::kitmap::{KitChange, PALETTE_BLOCK, ValuesCheck};

/// Why the values can't decide a change to Kit.Palette.
pub const PALETTE_VALUES: &str = "a Kit.Palette swatch's value changed (Kit names its swatches in strings)";

/// A function's code on one side, by where the dump says it starts (`<module>:<line>`); None when it can't be read.
pub trait FunctionText {
    /// The code of the functions starting there, each line trimmed and blank lines dropped.
    fn code(&self, location: &str) -> Option<String>;
}

/// A function value's location, from `<function <module>:<line>>`.
fn location(value: &str) -> Option<&str> {
    value.strip_prefix(FUNCTION_OPEN)?.strip_suffix(FUNCTION_CLOSE)
}

/// A path's named segments below Kit's root.
fn names(path: &str) -> Vec<&str> {
    path.split(SEGMENT_SEPARATOR)
        .skip(1)
        .filter_map(|s| s.strip_prefix(NAME_SEGMENT))
        .collect()
}

/// Whether two function values have the same code (a function no side can read differs).
fn same_function(a: &str, b: &str, base: &dyn FunctionText, head: &dyn FunctionText) -> bool {
    match (
        location(a).and_then(|l| base.code(l)),
        location(b).and_then(|l| head.code(l)),
    ) {
        (Some(a), Some(b)) => a == b,
        _ => false,
    }
}

/// The paths that differ between `base` and `head`, each only where no path above it differs.
pub fn differing(base: &Dump, head: &Dump, base_code: &dyn FunctionText, head_code: &dyn FunctionText) -> Vec<String> {
    let mut all: Vec<&String> = base
        .keys()
        .chain(head.keys())
        .collect::<BTreeSet<_>>()
        .into_iter()
        .collect();
    all.retain(|path| match (base.get(*path), head.get(*path)) {
        (Some(a), Some(b)) if location(a).is_some() || location(b).is_some() => {
            !same_function(a, b, base_code, head_code)
        }
        (Some(a), Some(b)) => a != b,
        _ => true,
    });
    let mut kept: Vec<String> = Vec::new();
    for path in all {
        let under_kept = kept.last().is_some_and(|k| {
            path.strip_prefix(k.as_str())
                .is_some_and(|rest| rest.starts_with(SEGMENT_SEPARATOR))
        });
        if !under_kept {
            kept.push(path.clone());
        }
    }
    kept
}

/// The change the differing `paths` make (`deleted`: those only `base` holds), or Err when Kit.Palette's values
/// differ, which values can't follow.
pub fn change_of(paths: &[String], deleted: &BTreeSet<String>) -> Result<KitChange, String> {
    let mut change = KitChange::no_change();
    change.values = ValuesCheck::Compared;
    for path in paths {
        let named = names(path);
        let Some(block) = named.first() else {
            continue;
        };
        if *block == PALETTE_BLOCK {
            return Err(PALETTE_VALUES.to_owned());
        }
        change.blocks.insert((*block).to_owned());
        change.sections.insert(
            named
                .iter()
                .take(2)
                .copied()
                .collect::<Vec<_>>()
                .join(&SECTION_DOT.to_string()),
        );
        if let Some(field) = named.get(1..).and_then(<[&str]>::last) {
            change.fields.insert((*field).to_owned());
            change.keys.insert((*field).to_owned());
        }
        if deleted.contains(path) {
            change.deleted_paths.insert(named.join(&SECTION_DOT.to_string()));
        }
    }
    Ok(change)
}
