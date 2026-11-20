//! Two sides' dumps compared: the paths whose value differs, is on one side only, or is a function whose code differs,
//! and each path holding a table met first elsewhere where that table differs; each kept only where no path above it differs; and the [`KitChange`] they make.

use std::collections::BTreeSet;

use super::dump::{Dump, FUNCTION_OPEN, NAME_SEGMENT, REF_OPEN, SEGMENT_SEPARATOR, VALUE_CLOSE};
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
    value.strip_prefix(FUNCTION_OPEN)?.strip_suffix(VALUE_CLOSE)
}

/// A path's named segments below Kit's root.
fn names(path: &str) -> Vec<&str> {
    path.split(SEGMENT_SEPARATOR)
        .skip(1)
        .filter_map(|s| s.strip_prefix(NAME_SEGMENT))
        .collect()
}

/// Whether two function values have the same code (a function no side can read differs).
fn same_function(a: &str, b: &str, sides: &Sides<'_>) -> bool {
    match (
        location(a).and_then(|l| sides.base.code(l)),
        location(b).and_then(|l| sides.head.code(l)),
    ) {
        (Some(a), Some(b)) => a == b,
        _ => false,
    }
}

/// Each side's function code, which the comparison reads besides the dumps.
pub struct Sides<'a> {
    /// The base's function code.
    pub base: &'a dyn FunctionText,
    /// The head's function code.
    pub head: &'a dyn FunctionText,
}

/// The target of a `<ref <path>>` value.
fn ref_target(value: &str) -> Option<&str> {
    value.strip_prefix(REF_OPEN)?.strip_suffix(VALUE_CLOSE)
}

/// Whether `path` is `top` or lies under it.
fn at_or_under(path: &str, top: &str) -> bool {
    path.strip_prefix(top)
        .is_some_and(|rest| rest.is_empty() || rest.starts_with(SEGMENT_SEPARATOR))
}

/// Adds to `differ` each path holding a table met first elsewhere (`<ref <path>>`) where something at or under that
/// path differs, until no more is added.
fn spread_refs(differ: &mut BTreeSet<String>, dumps: [&Dump; 2]) {
    let refs: Vec<(&String, &str)> = dumps
        .iter()
        .flat_map(|d| d.iter())
        .filter_map(|(path, value)| ref_target(value).map(|t| (path, t)))
        .collect();
    loop {
        let reached: Vec<String> = refs
            .iter()
            .filter(|(path, _)| !differ.contains(*path))
            .filter(|(_, target)| {
                differ
                    .range::<str, _>((std::ops::Bound::Included(*target), std::ops::Bound::Unbounded))
                    .next()
                    .is_some_and(|d| at_or_under(d, target))
            })
            .map(|(path, _)| (*path).clone())
            .collect();
        if reached.is_empty() {
            return;
        }
        differ.extend(reached);
    }
}

/// The paths that differ between `base` and `head` (a table met first elsewhere differing where that path does), each
/// only where no path above it differs.
pub fn differing(base: &Dump, head: &Dump, sides: &Sides<'_>) -> Vec<String> {
    let mut differ: BTreeSet<String> = base
        .keys()
        .chain(head.keys())
        .filter(|path| match (base.get(*path), head.get(*path)) {
            (Some(a), Some(b)) if location(a).is_some() || location(b).is_some() => !same_function(a, b, sides),
            (Some(a), Some(b)) => a != b,
            _ => true,
        })
        .cloned()
        .collect();
    spread_refs(&mut differ, [base, head]);
    let mut kept: Vec<String> = Vec::new();
    for path in differ {
        if !kept.last().is_some_and(|k| at_or_under(&path, k)) {
            kept.push(path);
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
