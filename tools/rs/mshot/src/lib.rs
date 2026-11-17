//! `mshot <dir> <name> [<viewport>]`: files a capture as `docs/<dir>-captures/<name>[-<viewport>].<ext>` under the
//! repository root (the git toplevel of the working directory) and prints the absolute target path.
//!
//! - The source is the newest image (`png`, `jpg`, `jpeg`) inside any folder named `images` under the source root, where
//!   the Claude session saves each `screen_capture` result (the `[Image: source: <path>]` line). The root is
//!   `--source <folder>`, else `/tmp/claude-<uid>`, the uid being the owner of `$HOME`.
//! - `--from <path>` files that explicit image instead.
//! - The target must be ignored by git (`git check-ignore`), which holds the capture folders to `docs/*-captures/`;
//!   anything else is refused, and so is an existing target unless `--force`.
//! - `dir` and `name` and `viewport` are single path components: no separators, no leading dot.
//!
//! Captures are ephemeral and never committed (`docs/ops/captures.md`).

use std::fs;
use std::os::unix::fs::MetadataExt;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::SystemTime;

/// The folder under the source root that holds a session's saved images.
pub const IMAGES_DIR: &str = "images";
/// Image extensions a capture can have (compared lower case).
pub const IMAGE_EXTS: [&str; 3] = ["png", "jpg", "jpeg"];
/// The source root's name before the uid, in the machine's temp folder.
pub const SOURCE_ROOT_PREFIX: &str = "/tmp/claude-";
/// The repository folder holding the capture folders, and a capture folder's suffix after its `<dir>`.
pub const DOCS_DIR: &str = "docs";
/// Suffix of a capture folder's name.
pub const CAPTURES_SUFFIX: &str = "-captures";

/// What the command line asked for.
#[derive(Debug, PartialEq, Eq)]
pub struct Request {
    /// The `<dir>` of `docs/<dir>-captures`.
    pub dir: String,
    /// The record name.
    pub name: String,
    /// Optional viewport suffix.
    pub viewport: Option<String>,
    /// Overwrite an existing target.
    pub force: bool,
    /// An explicit source file.
    pub from: Option<PathBuf>,
    /// A source root replacing the default.
    pub source: Option<PathBuf>,
}

/// Reads the arguments (flags anywhere, then 2 or 3 positionals).
pub fn parse(args: &[String]) -> Result<Request, String> {
    let (mut force, mut from, mut source, mut pos) = (false, None, None, Vec::new());
    let mut it = args.iter();
    while let Some(a) = it.next() {
        match a.as_str() {
            "--force" => force = true,
            "--from" => from = Some(PathBuf::from(it.next().ok_or("--from needs a path")?)),
            "--source" => source = Some(PathBuf::from(it.next().ok_or("--source needs a folder")?)),
            f if f.starts_with("--") => return Err(format!("unknown flag {f}")),
            _ => pos.push(a.clone()),
        }
    }
    if !(2..=3).contains(&pos.len()) {
        return Err("usage: mshot [--force] [--from <path>] [--source <folder>] <dir> <name> [<viewport>]".into());
    }
    for part in &pos {
        if part.is_empty() || part.starts_with('.') || part.contains('/') || part.contains('\\') {
            return Err(format!("`{part}` is not a plain name"));
        }
    }
    let mut pos = pos.into_iter();
    let (dir, name, viewport) = (
        pos.next().unwrap_or_default(),
        pos.next().unwrap_or_default(),
        pos.next(),
    );
    Ok(Request {
        dir,
        name,
        viewport,
        force,
        from,
        source,
    })
}

/// The default source root: `/tmp/claude-<uid>`, the uid read from `$HOME`'s owner.
pub fn default_source() -> Result<PathBuf, String> {
    let home = std::env::var("HOME").map_err(|_| "HOME is not set")?;
    let uid = fs::metadata(&home).map_err(|e| format!("{home}: {e}"))?.uid();
    Ok(PathBuf::from(format!("{SOURCE_ROOT_PREFIX}{uid}")))
}

fn is_image(path: &Path) -> bool {
    path.extension()
        .and_then(|e| e.to_str())
        .is_some_and(|e| IMAGE_EXTS.contains(&e.to_ascii_lowercase().as_str()))
}

fn collect(dir: &Path, in_images: bool, best: &mut Option<(SystemTime, PathBuf)>) {
    let Ok(entries) = fs::read_dir(dir) else { return };
    for entry in entries.flatten() {
        let path = entry.path();
        let Ok(meta) = entry.metadata() else { continue };
        if meta.is_dir() {
            let here = path.file_name().is_some_and(|n| n == IMAGES_DIR);
            collect(&path, here, best);
        } else if in_images && is_image(&path) {
            let Ok(time) = meta.modified() else { continue };
            if best.as_ref().is_none_or(|(t, _)| time > *t) {
                *best = Some((time, path));
            }
        }
    }
}

/// The newest image in an `images` folder under `root`.
pub fn newest_image(root: &Path) -> Result<PathBuf, String> {
    let mut best = None;
    collect(root, false, &mut best);
    best.map(|(_, p)| p)
        .ok_or_else(|| format!("no image in an `{IMAGES_DIR}` folder under {}", root.display()))
}

fn git(root: &Path, args: &[&str]) -> Result<std::process::Output, String> {
    Command::new("git")
        .arg("-C")
        .arg(root)
        .args(args)
        .output()
        .map_err(|e| format!("git: {e}"))
}

/// The git toplevel of `cwd`.
pub fn repo_root(cwd: &Path) -> Result<PathBuf, String> {
    let out = git(cwd, &["rev-parse", "--show-toplevel"])?;
    if !out.status.success() {
        return Err("not inside a git repository".into());
    }
    let top = String::from_utf8_lossy(&out.stdout);
    fs::canonicalize(top.trim()).map_err(|e| e.to_string())
}

/// Copies the source to the target and returns the target's absolute path.
pub fn file_capture(root: &Path, req: &Request, source: &Path) -> Result<PathBuf, String> {
    if !source.is_file() || !is_image(source) {
        return Err(format!("{} is not an image file", source.display()));
    }
    let ext = source
        .extension()
        .and_then(|e| e.to_str())
        .unwrap_or_default()
        .to_ascii_lowercase();
    let stem = match &req.viewport {
        Some(v) => format!("{}-{v}", req.name),
        None => req.name.clone(),
    };
    let folder = root.join(DOCS_DIR).join(format!("{}{CAPTURES_SUFFIX}", req.dir));
    let target = folder.join(format!("{stem}.{ext}"));
    let rel = target.strip_prefix(root).map_err(|e| e.to_string())?;
    let rel = rel.to_str().ok_or("target path is not UTF-8")?;
    let ignored = git(root, &["check-ignore", "-q", "--", rel])?;
    match ignored.status.code() {
        Some(0) => {}
        Some(1) => {
            return Err(format!(
                "{rel} is not ignored by git: captures go in a gitignored docs/*-captures/ folder"
            ));
        }
        _ => {
            return Err(format!(
                "git check-ignore failed: {}",
                String::from_utf8_lossy(&ignored.stderr).trim()
            ));
        }
    }
    if target.exists() && !req.force {
        return Err(format!("{} exists (use --force to overwrite)", target.display()));
    }
    fs::create_dir_all(&folder).map_err(|e| format!("{}: {e}", folder.display()))?;
    fs::copy(source, &target).map_err(|e| format!("copy to {}: {e}", target.display()))?;
    Ok(target)
}

/// The whole command: parse, find the source, file it.
pub fn run(args: &[String]) -> Result<PathBuf, String> {
    let req = parse(args)?;
    let cwd = std::env::current_dir().map_err(|e| e.to_string())?;
    let root = repo_root(&cwd)?;
    let source = match (&req.from, &req.source) {
        (Some(path), _) => path.clone(),
        (None, Some(dir)) => newest_image(dir)?,
        (None, None) => newest_image(&default_source()?)?,
    };
    file_capture(&root, &req, &source)
}
