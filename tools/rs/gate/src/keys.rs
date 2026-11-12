//! The cache keys (the crate docs argue what each holds and why that is enough).

use std::collections::BTreeSet;
use std::fs;
use std::path::Path;

use cache::{Fingerprint, FingerprintBuilder};

use crate::analyze::{Target, relpath};
use crate::deps::graph::Content;

/// The domain of an analyze key's global part.
const ANALYZE_GLOBAL: &str = "gate.analyze.global.v2";
/// The domain of an analyze key.
const ANALYZE_KEY: &str = "gate.analyze.v2";
/// The domain of the lint key's global part.
const LINT_GLOBAL: &str = "gate.lint.global.v1";
/// The domain of a lint key.
const LINT_KEY: &str = "gate.lint.v1";
/// The domain of the Luau config files' fingerprint.
const LUAU_CONFIG: &str = "gate.luau-config.v2";
/// The domain of an item name's hash.
const ITEM: &str = "gate.item.v1";
/// The Luau config file luau-lsp reads in a file's folder and every folder above it, unless a folder's
/// [`ROBLOXRC`] stands in for it.
pub const LUAURC: &str = ".luaurc";
/// The Luau config files luau-lsp reads from a file's folder and every folder above it.
pub const LUAU_CONFIGS: [&str; 2] = [LUAURC, ".config.luau"];
/// The older config file luau-lsp 1.70.1 reads in a folder only where that folder's [`LUAURC`] can't be read
/// (`WorkspaceFileResolver::readConfigRec`).
pub const ROBLOXRC: &str = ".robloxrc";
/// The files at the repo root that configure selene (its config, the standard library it names and that library's
/// base, each in either form) and StyLua (its config and its ignore file).
pub const LINT_CONFIGS: [&str; 7] = [
    "selene.toml",
    "moonlight.yml",
    "moonlight.toml",
    "roblox.yml",
    "roblox.toml",
    "stylua.toml",
    ".styluaignore",
];
/// Marks a file that isn't there.
const ABSENT: &str = "absent";
/// The prefixes of the two kinds of cache item.
pub const ANALYZE_ITEM: &str = "analyze";
pub const LINT_ITEM: &str = "lint";

/// The gate's own code: every source file of this crate, hashed by its build script.
pub fn code_hash() -> Option<Fingerprint> {
    Fingerprint::from_hex(env!("CODE_HASH")).ok()
}

/// A file's content.
pub fn content(path: &Path) -> Content {
    match fs::metadata(path) {
        Ok(meta) if meta.is_file() => {
            fs::read(path).map_or(Content::Absent, |b| Content::File(Fingerprint::of_bytes(&b)))
        }
        _ => Content::Absent,
    }
}

fn add_content(builder: FingerprintBuilder, content: Content) -> FingerprintBuilder {
    match content {
        Content::File(fp) => builder.fingerprint(&fp),
        Content::Absent => builder.str(ABSENT),
    }
}

/// The Luau config files (each [`LUAU_CONFIGS`] name, present or not, and [`ROBLOXRC`] where the folder's
/// [`LUAURC`] is absent) in every folder above any of `paths`, each folder named by its path from `repo` (so every
/// worktree of the repo keys alike).
pub fn luau_configs<'a>(repo: &Path, paths: impl Iterator<Item = &'a Path>) -> Fingerprint {
    let dirs: BTreeSet<&Path> = paths.flat_map(|p| p.ancestors().skip(1)).collect();
    let mut builder = FingerprintBuilder::new(LUAU_CONFIG).u64(dirs.len() as u64);
    for dir in dirs {
        builder = builder.str(&relpath(dir, repo));
        for name in LUAU_CONFIGS {
            builder = add_content(builder.str(name), content(&dir.join(name)));
        }
        if content(&dir.join(LUAURC)) == Content::Absent {
            builder = add_content(builder.str(ROBLOXRC), content(&dir.join(ROBLOXRC)));
        }
    }
    builder.finish()
}

/// What every analyze key shares: the gate's code, luau-lsp's version and the definitions file.
pub fn analyze_global(code: &Fingerprint, version: &str, defs: Content) -> Fingerprint {
    let builder = FingerprintBuilder::new(ANALYZE_GLOBAL).fingerprint(code).str(version);
    add_content(builder, defs).finish()
}

/// A target's analyze key: the global part, the target's repo-relative path, every file of its closure with its
/// content, the Luau config files above its closure ([`luau_configs`]) and the view of the sourcemap its analysis can
/// read (`deps::view`). The worktree's own location is left out: a count doesn't depend on it, so worktrees share
/// entries.
pub fn analyze_key(
    global: &Fingerprint,
    target: &Target,
    closure: &[(&str, Content)],
    configs: &Fingerprint,
    view: &Fingerprint,
) -> Fingerprint {
    let mut builder = FingerprintBuilder::new(ANALYZE_KEY)
        .fingerprint(global)
        .str(&target.path)
        .u64(closure.len() as u64);
    for (display, content) in closure {
        builder = add_content(builder.str(display), *content);
    }
    builder.fingerprint(configs).fingerprint(view).finish()
}

/// What every lint key shares: the gate's code, selene's and StyLua's versions and their config files.
pub fn lint_global(code: &Fingerprint, selene: &str, stylua: &str, repo: &Path) -> Fingerprint {
    let mut builder = FingerprintBuilder::new(LINT_GLOBAL)
        .fingerprint(code)
        .str(selene)
        .str(stylua);
    for name in LINT_CONFIGS {
        builder = add_content(builder.str(name), content(&repo.join(name)));
    }
    builder.finish()
}

/// A file's lint key: the global part, its path as passed, and its content.
pub fn lint_key(global: &Fingerprint, path: &str, content: Content) -> Fingerprint {
    add_content(FingerprintBuilder::new(LINT_KEY).fingerprint(global).str(path), content).finish()
}

/// A cache item's name: its kind, then a hash of the path (an encoded path can pass the cache's item length).
pub fn item(kind: &str, path: &str) -> String {
    format!(
        "{kind}-{}",
        FingerprintBuilder::new(ITEM).str(kind).str(path).finish().to_hex()
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::temp::TempDir;

    #[test]
    fn configs_cover_only_the_folders_above_the_paths() {
        let dir = TempDir::new().unwrap();
        let repo = dir.path();
        let file = repo.join("a/b/File.luau");
        let configs = || luau_configs(repo, [file.as_path()].into_iter());
        let before = configs();
        fs::create_dir_all(repo.join("c")).unwrap();
        fs::write(repo.join("c").join(LUAURC), "{}").unwrap();
        assert_eq!(before, configs(), "a config in a folder above no path");
        fs::create_dir_all(repo.join("a")).unwrap();
        fs::write(repo.join("a").join(LUAURC), "{}").unwrap();
        assert_ne!(before, configs(), "a config in a folder above the path");
    }

    #[test]
    fn a_robloxrc_counts_only_where_luau_lsp_reads_it() {
        let dir = TempDir::new().unwrap();
        let repo = dir.path();
        let file = repo.join("a/b/File.luau");
        fs::create_dir_all(repo.join("a/b")).unwrap();
        fs::create_dir_all(repo.join("c")).unwrap();
        let configs = || luau_configs(repo, [file.as_path()].into_iter());
        let before = configs();
        fs::write(repo.join("c").join(ROBLOXRC), "{}").unwrap();
        assert_eq!(before, configs(), "a .robloxrc in a folder above no path");
        fs::write(repo.join("a/b").join(ROBLOXRC), "{}").unwrap();
        let with_robloxrc = configs();
        assert_ne!(
            before, with_robloxrc,
            "a .robloxrc above the path, with no .luaurc beside it"
        );
        fs::write(repo.join("a/b").join(LUAURC), "{}").unwrap();
        let shadowed = configs();
        fs::write(repo.join("a/b").join(ROBLOXRC), "{\"x\": 1}").unwrap();
        assert_eq!(shadowed, configs(), "a .robloxrc beside a .luaurc is never read");
    }
}
