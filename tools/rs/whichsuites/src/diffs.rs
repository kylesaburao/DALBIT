//! What a diff changed, from git: the changed paths and Kit's changed lines (`default_base`,
//! `changed_between`, `kit_change_between`, `_file_change`, `_palette_change`, `_show` and `parse_hunks`). The
//! working tree is always the head side.

use std::collections::BTreeSet;
use std::path::Path;

use crate::consts::{KIT_ENTRY, KIT_MODULES, KIT_MODULES_FILE, PALETTE_MODULE, UPSTREAM};
use crate::error::Error;
use crate::git::Git;
use crate::kitmap::{self, KitChange, code_of};
use crate::patterns::Patterns;
use crate::py::errors::decode_strict;
use crate::py::path::join;
use crate::py::re::group;
use crate::py::text::{splitlines, strip};

/// A side's changed line ranges: (1-based first line, count).
pub type Ranges = Vec<(usize, usize)>;

/// The count a hunk header leaves out.
const DEFAULT_COUNT: usize = 1;

/// The merge-base with UPSTREAM, or None when git has none (`default_base`).
pub fn default_base(git: &Git) -> Result<Option<String>, Error> {
    let out = git.run(&["merge-base", "HEAD", UPSTREAM])?;
    Ok(out.ok.then(|| strip(&out.stdout).to_owned()))
}

/// The paths changed between `base` and the working tree, untracked files included; None when git can't diff
/// (`changed_between`).
pub fn changed_between(git: &Git, base: &str) -> Result<Option<BTreeSet<String>>, Error> {
    let out = git.run(&["diff", "--name-only", "--no-renames", base])?;
    if !out.ok {
        return Ok(None);
    }
    let mut paths: BTreeSet<String> = splitlines(&out.stdout).into_iter().map(str::to_owned).collect();
    let others = git.run(&["ls-files", "--others", "--exclude-standard"])?;
    paths.extend(splitlines(&others.stdout).into_iter().map(str::to_owned));
    Ok(Some(paths))
}

/// ([(old first, count)], [(new first, count)]) from `git diff -U0` text (`parse_hunks`).
pub fn parse_hunks(p: &Patterns, diff: &str) -> (Ranges, Ranges) {
    let number = |caps: &regex::Captures<'_>, n: usize| caps.get(n).and_then(|m| m.as_str().parse::<usize>().ok());
    let mut old = Vec::new();
    let mut new = Vec::new();
    for m in p.hunk.captures_iter(diff) {
        old.push((
            number(&m, 1).unwrap_or_default(),
            number(&m, 2).unwrap_or(DEFAULT_COUNT),
        ));
        new.push((
            number(&m, 3).unwrap_or_default(),
            number(&m, 4).unwrap_or(DEFAULT_COUNT),
        ));
    }
    (old, new)
}

/// Reads Kit's sources from git and the working tree.
pub struct KitDiff<'a> {
    /// Git in the repo.
    pub git: &'a Git,
    /// The repo's root.
    pub repo: &'a Path,
    /// The patterns.
    pub p: &'a Patterns,
}

impl KitDiff<'_> {
    /// A file at `reference`, or in the working tree for None; None when it can't be read (`_show`).
    fn show(&self, reference: Option<&str>, path: &str) -> Result<Option<String>, Error> {
        let Some(reference) = reference else {
            let full = join(&self.repo.to_string_lossy(), path);
            return match std::fs::read(&full) {
                Ok(bytes) => decode_strict(bytes).map(Some).map_err(|_| Error::Decode(full.clone())),
                Err(_) => Ok(None),
            };
        };
        let shown = self.git.run(&["show", &format!("{reference}:{path}")])?;
        Ok(shown.ok.then_some(shown.stdout))
    }

    /// The change of Kit's sources between `base` and the working tree, or EVERY if git can't say or Kit's module list
    /// changed (`kit_change_between`).
    pub fn kit_change_between(&self, base: &str) -> Result<KitChange, Error> {
        let list = self.git.run(&["diff", "-U0", base, "--", KIT_MODULES_FILE])?;
        if !list.ok || !list.stdout.is_empty() {
            return Ok(KitChange::every());
        }
        let mut change = KitChange::no_change();
        for &path in KIT_MODULES {
            let diff = self.git.run(&["diff", "-U0", base, "--", path])?;
            if !diff.ok {
                return Ok(KitChange::every());
            }
            if diff.stdout.is_empty() {
                continue;
            }
            let (old_ranges, new_ranges) = parse_hunks(self.p, &diff.stdout);
            let side = if path == PALETTE_MODULE {
                self.palette_change(path, base, &old_ranges, &new_ranges)?
            } else {
                self.file_change(path, base, &old_ranges, &new_ranges)?
            };
            change = kitmap::merge(&change, &side);
        }
        Ok(change)
    }

    fn file_change(&self, path: &str, base: &str, old: &Ranges, new: &Ranges) -> Result<KitChange, Error> {
        let old_text = self.show(Some(base), path)?;
        let new_text = self.show(None, path)?;
        let (Some(old_text), Some(new_text)) = (old_text, new_text) else {
            return Ok(KitChange::every());
        };
        Ok(kitmap::file_change(self.p, &old_text, &new_text, old, new))
    }

    /// Kit.Palette's changed swatches, spread through Kit by their names (`_palette_change`).
    fn palette_change(&self, path: &str, base: &str, old: &Ranges, new: &Ranges) -> Result<KitChange, Error> {
        let Some(kit_text) = self.show(None, KIT_ENTRY)? else {
            return Ok(KitChange::every());
        };
        let mut keys = BTreeSet::new();
        for (reference, ranges) in [(Some(base), old), (None, new)] {
            let Some(text) = self.show(reference, path)? else {
                return Ok(KitChange::every());
            };
            let lines: Vec<&str> = text.split('\n').collect();
            for &(first, count) in ranges {
                let start = first.saturating_sub(1).min(lines.len());
                let end = (start + count).min(lines.len());
                for line in &lines[start..end] {
                    let code = code_of(self.p, line);
                    if let Some(word) = self.p.word.captures(&code) {
                        keys.insert(group(&word, 0).to_owned());
                    }
                }
            }
        }
        Ok(kitmap::palette_change(self.p, &kit_text, &keys))
    }
}
