//! The cache keys (the crate docs argue what each holds and why that is enough).

use std::collections::BTreeSet;
use std::fs;
use std::path::Path;

use cache::{Fingerprint, FingerprintBuilder};

use crate::analyze::{Target, relpath};
use crate::deps::graph::Content;

/// The domain of an analyze key's global part.
const ANALYZE_GLOBAL: &str = "gate.analyze.global.v1";
/// The domain of an analyze key.
const ANALYZE_KEY: &str = "gate.analyze.v1";
/// The domain of the lint key's global part.
const LINT_GLOBAL: &str = "gate.lint.global.v1";
/// The domain of a lint key.
const LINT_KEY: &str = "gate.lint.v1";
/// The domain of the Luau config files' fingerprint.
const LUAU_CONFIG: &str = "gate.luau-config.v1";
/// The domain of an item name's hash.
const ITEM: &str = "gate.item.v1";
/// The Luau config files luau-lsp reads from a file's folder and every folder above it.
pub const LUAU_CONFIGS: [&str; 2] = [".luaurc", ".config.luau"];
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

/// The Luau config files (each [`LUAU_CONFIGS`] name, present or not) in every folder above any of `paths`, each
/// folder named by its path from `repo` (so every worktree of the repo keys alike).
pub fn luau_configs<'a>(repo: &Path, paths: impl Iterator<Item = &'a Path>) -> Fingerprint {
    let dirs: BTreeSet<&Path> = paths.flat_map(|p| p.ancestors().skip(1)).collect();
    let mut builder = FingerprintBuilder::new(LUAU_CONFIG).u64(dirs.len() as u64);
    for dir in dirs {
        builder = builder.str(&relpath(dir, repo));
        for name in LUAU_CONFIGS {
            builder = add_content(builder.str(name), content(&dir.join(name)));
        }
    }
    builder.finish()
}

/// What every analyze key shares: the gate's code, luau-lsp's version, the definitions file, the sourcemap's bytes
/// and the Luau config files.
pub fn analyze_global(
    code: &Fingerprint,
    version: &str,
    defs: Content,
    sourcemap: &[u8],
    configs: &Fingerprint,
) -> Fingerprint {
    let builder = FingerprintBuilder::new(ANALYZE_GLOBAL).fingerprint(code).str(version);
    add_content(builder, defs)
        .bytes(sourcemap)
        .fingerprint(configs)
        .finish()
}

/// A target's analyze key: the global part, the target's repo-relative path, and every file of its closure with its
/// content. The worktree's own location is left out: a count doesn't depend on it, so worktrees share entries.
pub fn analyze_key(global: &Fingerprint, target: &Target, closure: &[(&str, Content)]) -> Fingerprint {
    let mut builder = FingerprintBuilder::new(ANALYZE_KEY)
        .fingerprint(global)
        .str(&target.path)
        .u64(closure.len() as u64);
    for (display, content) in closure {
        builder = add_content(builder.str(display), *content);
    }
    builder.finish()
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
