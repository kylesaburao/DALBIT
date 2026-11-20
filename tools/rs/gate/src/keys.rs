//! The cache keys (the crate docs argue what each holds and why that is enough).

use std::collections::BTreeSet;
use std::fs;
use std::path::Path;

use cache::{ENTRY_SUFFIX, FINGERPRINT_HEX_LEN, Fingerprint, FingerprintBuilder};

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
const ITEM: &str = "gate.item.v2";
/// The key's leading hex digits that end an item's name ([`item`]).
const KEY_TAG_LEN: usize = 16;
/// Joins the parts of an item's name.
const ITEM_SEPARATOR: char = '-';
/// Joins an entry file's item and key (`<item>.<key hex>.bin`, the cache's entry name).
const ENTRY_SEPARATOR: char = '.';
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

/// A file's entries of one kind: the kind, then a hash of the path (an encoded path can pass the cache's item length).
pub fn family(kind: &str, path: &str) -> String {
    format!(
        "{kind}{ITEM_SEPARATOR}{}",
        FingerprintBuilder::new(ITEM).str(kind).str(path).finish().to_hex()
    )
}

/// A cache item's name: the file's [`family`], then the key's first [`KEY_TAG_LEN`] hex digits. Each key is its own
/// item, so a write, which deletes its item's other entries, leaves the file's entries at other keys (the base's
/// beside the tree's, another worktree's) in place; `store` bounds how many a family keeps.
pub fn item(kind: &str, path: &str, key: &Fingerprint) -> String {
    let hex = key.to_hex();
    format!("{}{ITEM_SEPARATOR}{}", family(kind, path), &hex[..KEY_TAG_LEN])
}

/// The [`family`] of a cache entry's file name written for an [`item`]; `None` for any other name.
pub fn family_of_entry(file_name: &str) -> Option<&str> {
    let stem = file_name.strip_suffix(ENTRY_SUFFIX)?;
    let (item, key) = stem.rsplit_once(ENTRY_SEPARATOR)?;
    let (family, tag) = item.rsplit_once(ITEM_SEPARATOR)?;
    let (kind, hash) = family.split_once(ITEM_SEPARATOR)?;
    let ours = [ANALYZE_ITEM, LINT_ITEM].contains(&kind)
        && is_hex(hash, FINGERPRINT_HEX_LEN)
        && is_hex(tag, KEY_TAG_LEN)
        && is_hex(key, FINGERPRINT_HEX_LEN)
        && key.starts_with(tag);
    ours.then_some(family)
}

/// Whether `text` is `len` lowercase hex digits (a fingerprint's form).
fn is_hex(text: &str, len: usize) -> bool {
    text.len() == len && text.bytes().all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::temp::TempDir;

    #[test]
    fn an_item_names_its_key_and_its_entry_names_its_family() {
        let key = |text: &str| FingerprintBuilder::new(ITEM).str(text).finish();
        let (one, two) = (key("one"), key("two"));
        let fam = family(ANALYZE_ITEM, "studio/a/M.luau");
        assert_ne!(
            item(ANALYZE_ITEM, "studio/a/M.luau", &one),
            item(ANALYZE_ITEM, "studio/a/M.luau", &two)
        );
        assert_ne!(fam, family(LINT_ITEM, "studio/a/M.luau"));
        let entry = format!(
            "{}.{}{ENTRY_SUFFIX}",
            item(ANALYZE_ITEM, "studio/a/M.luau", &one),
            one.to_hex()
        );
        assert_eq!(family_of_entry(&entry), Some(fam.as_str()));
        let mismatched = format!(
            "{}.{}{ENTRY_SUFFIX}",
            item(ANALYZE_ITEM, "studio/a/M.luau", &one),
            two.to_hex()
        );
        assert_eq!(family_of_entry(&mismatched), None, "the tag is the key's");
        assert_eq!(
            family_of_entry(&format!("{fam}.{}{ENTRY_SUFFIX}", one.to_hex())),
            None,
            "an untagged item"
        );
        assert_eq!(family_of_entry(&format!("{entry}.1-0.tmp")), None, "a temp file");
    }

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
