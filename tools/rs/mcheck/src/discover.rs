//! Finds the caller's repository by reading files, as git does, without starting git: the nearest `.git` above the
//! caller's folder (a folder, or a file whose `gitdir: <path>` line names the worktree's git dir), then the git dir's
//! `commondir` file (a linked worktree's way to the shared git dir), and `HEAD`'s `ref:` line for the branch. Git's
//! repository search stops below `GIT_CEILING_DIRECTORIES`, and so does this one. Anything else is reported as
//! unexpected, so [`crate::root`] asks git instead.

use std::ffi::OsString;
use std::fs;
use std::path::{Component, Path, PathBuf};

/// The marker of a checkout: a folder (a main checkout) or a file (a linked worktree).
const DOT_GIT: &str = ".git";
/// The prefix of a `.git` file's one line.
const GITDIR_PREFIX: &str = "gitdir:";
/// A linked worktree's git dir names the shared git dir in this file.
const COMMONDIR: &str = "commondir";
/// The file every git dir holds.
const HEAD: &str = "HEAD";
/// The folder every common git dir holds.
const OBJECTS: &str = "objects";
/// The prefix of a symbolic HEAD.
const REF_PREFIX: &str = "ref:";
/// The prefix of a branch's ref.
const BRANCH_PREFIX: &str = "refs/heads/";
/// The variable naming git's ceiling folders, and its separator.
pub const CEILING_ENV: &str = "GIT_CEILING_DIRECTORIES";
const CEILING_SEPARATOR: char = ':';
/// Git's variables that change which repository git finds; when one is set, only git can answer.
pub const LOCATION_ENV: [&str; 3] = ["GIT_DIR", "GIT_COMMON_DIR", "GIT_WORK_TREE"];

/// What the file walk found.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Found {
    /// A repository: the caller's git dir and the shared (common) git dir.
    Repo {
        /// The worktree's own git dir (the main checkout's `.git`, or `.git/worktrees/<name>`).
        git_dir: PathBuf,
        /// The common git dir.
        common_dir: PathBuf,
    },
    /// No `.git` between the caller's folder and the ceiling or the filesystem's root.
    Nothing,
    /// A layout the walk doesn't read; the reason.
    Unexpected(String),
}

/// `path` with `.` and `..` components resolved lexically.
fn normalize(path: &Path) -> PathBuf {
    let mut out = PathBuf::new();
    for component in path.components() {
        match component {
            Component::CurDir => {}
            Component::ParentDir => {
                out.pop();
            }
            other => out.push(other),
        }
    }
    out
}

/// The ceiling folders of `value` (absolute entries only, as given and canonicalized).
pub fn ceilings(value: Option<OsString>) -> Vec<PathBuf> {
    let Some(value) = value else { return Vec::new() };
    let text = value.to_string_lossy().into_owned();
    let mut out = Vec::new();
    for entry in text
        .split(CEILING_SEPARATOR)
        .map(Path::new)
        .filter(|path| path.is_absolute())
    {
        out.push(normalize(entry));
        if let Ok(real) = entry.canonicalize() {
            out.push(real);
        }
    }
    out
}

/// The git dir a `.git` file names, relative to the folder holding it.
fn gitdir_file(dot_git: &Path, folder: &Path) -> Result<PathBuf, String> {
    let text = fs::read_to_string(dot_git).map_err(|error| format!("{}: {error}", dot_git.display()))?;
    let named = text
        .trim_end()
        .strip_prefix(GITDIR_PREFIX)
        .map(str::trim)
        .ok_or_else(|| format!("{} has no {GITDIR_PREFIX} line", dot_git.display()))?;
    Ok(normalize(&folder.join(named)))
}

/// Reads the repository found from the git dir `git_dir`.
fn read_repo(git_dir: PathBuf) -> Found {
    if !git_dir.join(HEAD).is_file() {
        return Found::Unexpected(format!("{} has no {HEAD}", git_dir.display()));
    }
    let commondir = git_dir.join(COMMONDIR);
    let common_dir = if commondir.exists() {
        match fs::read_to_string(&commondir) {
            Ok(text) => normalize(&git_dir.join(text.trim_end())),
            Err(error) => return Found::Unexpected(format!("{}: {error}", commondir.display())),
        }
    } else {
        git_dir.clone()
    };
    if !common_dir.join(OBJECTS).is_dir() {
        return Found::Unexpected(format!("{} has no {OBJECTS}", common_dir.display()));
    }
    Found::Repo { git_dir, common_dir }
}

/// Walks up from `cwd` (absolute) to the nearest `.git`, never into a folder of `ceilings`.
pub fn discover(cwd: &Path, ceilings: &[PathBuf]) -> Found {
    let mut folder = normalize(cwd);
    loop {
        let dot_git = folder.join(DOT_GIT);
        match fs::metadata(&dot_git) {
            Ok(meta) if meta.is_dir() => return read_repo(dot_git),
            Ok(meta) if meta.is_file() => {
                return match gitdir_file(&dot_git, &folder) {
                    Ok(git_dir) => read_repo(git_dir),
                    Err(reason) => Found::Unexpected(reason),
                };
            }
            Ok(_) => return Found::Unexpected(format!("{} is neither a folder nor a file", dot_git.display())),
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => {}
            Err(error) => return Found::Unexpected(format!("{}: {error}", dot_git.display())),
        }
        match folder.parent() {
            Some(parent) if !ceilings.iter().any(|ceiling| ceiling == parent) => folder = parent.to_path_buf(),
            _ => return Found::Nothing,
        }
    }
}

/// The branch `HEAD` in `git_dir` names: `Ok(Some)` for a branch, `Ok(None)` when detached (a sha), and an error for
/// any other content.
pub fn head_branch(git_dir: &Path) -> Result<Option<String>, String> {
    let head = git_dir.join(HEAD);
    let text = fs::read_to_string(&head).map_err(|error| format!("{}: {error}", head.display()))?;
    let text = text.trim_end();
    if let Some(target) = text.strip_prefix(REF_PREFIX) {
        return target
            .trim()
            .strip_prefix(BRANCH_PREFIX)
            .map(|branch| Some(branch.to_owned()))
            .ok_or_else(|| format!("{} points outside {BRANCH_PREFIX}: {text:?}", head.display()));
    }
    if !text.is_empty() && text.chars().all(|c| c.is_ascii_hexdigit()) {
        return Ok(None);
    }
    Err(format!("{} holds {text:?}", head.display()))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn normalize_resolves_dots_lexically() {
        let path = normalize(Path::new("/m/.git/worktrees/wt/../.././x"));
        assert_eq!(path, Path::new("/m/.git/x"));
    }

    #[test]
    fn ceilings_take_absolute_entries() {
        let found = ceilings(Some("/a/b::rel:/c".into()));
        assert!(found.contains(&PathBuf::from("/a/b")));
        assert!(found.contains(&PathBuf::from("/c")));
        assert!(!found.iter().any(|path| path == Path::new("rel")));
        assert!(ceilings(None).is_empty());
    }
}
