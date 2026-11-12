//! A suite's roots from its command, and its closure (`build_suite` and `takes_kit`).

use std::collections::BTreeSet;

use crate::consts::{BUNDLE_RUNNER, GIT_PREFIX, KIT_FILES, KIT_SOURCE_FILE, KIT_TOKEN, LS_PREFIX, is_kit_file};
use crate::crates::built_files;
use crate::patterns::Patterns;
use crate::py::path::normpath;
use crate::py::re::find_all_not_after;
use crate::py::shlex;
use crate::py::text::split_whitespace;
use crate::reads::{Folder, Reader, sh_path_rejects};
use crate::tree::Tree;

/// A suite and what it reads (`Suite`).
#[derive(Debug, Clone)]
pub struct Suite {
    /// Its name.
    pub name: String,
    /// The files its command names.
    pub roots: BTreeSet<String>,
    /// The folders its command lists (`ls:<dir>`).
    pub folders: BTreeSet<Folder>,
    /// Whether its command takes Kit by the `kit` token.
    pub takes_kit: bool,
    /// Every file it reads, transitively.
    pub files: BTreeSet<String>,
    /// The folders its closure reads by a name it can't resolve, and its command's folders.
    pub reach_folders: BTreeSet<Folder>,
    /// The Rust it builds ([`crate::crates`]): the files of the crate its own script names and of the crates that one
    /// depends on, and the workspace-wide files. Not walked; a changed path under RUST_TOOLS_PREFIX selects the suite
    /// only through these.
    pub built: BTreeSet<String>,
}

/// A suite's roots from its command, and its closure (`build_suite`).
pub fn build_suite(tree: &Tree<'_>, p: &Patterns, reader: &mut Reader<'_, '_>, name: &str, cmd: &str) -> Suite {
    let mut roots = BTreeSet::new();
    let mut folders = BTreeSet::new();
    let mut takes_kit = false;
    let tokens =
        shlex::split(cmd).unwrap_or_else(|_| split_whitespace(cmd).into_iter().map(str::to_owned).collect::<Vec<_>>());
    for token in &tokens {
        if token == KIT_TOKEN {
            takes_kit = true;
        } else if let Some(folder) = token.strip_prefix(LS_PREFIX) {
            folders.insert((normpath(folder), false));
        } else {
            let path = if token.starts_with(GIT_PREFIX) {
                token.rsplit(':').next().unwrap_or_default()
            } else {
                token
            };
            if tree.files.contains(path) {
                roots.insert(tree.real(path));
            }
        }
    }
    for m in find_all_not_after(&p.sh_path, cmd, sh_path_rejects) {
        let literal = m.as_str().trim_end_matches('.');
        if tree.files.contains(literal) {
            roots.insert(tree.real(literal));
        }
    }
    roots.remove(BUNDLE_RUNNER);
    let (files, reach) = reader.closure(roots.iter().cloned());
    let reach_folders = reach.union(&folders).cloned().collect();
    let built = built_files(tree, &roots);
    Suite {
        name: name.to_owned(),
        roots,
        folders,
        takes_kit,
        files,
        reach_folders,
        built,
    }
}

/// Whether a suite takes Kit (`takes_kit`).
pub fn takes_kit(suite: &Suite, reader: &mut Reader<'_, '_>) -> bool {
    if suite.takes_kit || suite.files.contains(KIT_SOURCE_FILE) || suite.files.iter().any(|f| is_kit_file(f)) {
        return true;
    }
    if suite.files.iter().any(|p| reader.reads(p).kit) {
        return true;
    }
    suite.reach_folders.iter().any(|(folder, _)| {
        KIT_FILES
            .iter()
            .any(|k| *k == folder || k.strip_prefix(folder.as_str()).is_some_and(|r| r.starts_with('/')))
    })
}
