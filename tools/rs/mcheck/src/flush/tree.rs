//! The progress worktree and its branch: made when missing (from the local `progress` branch, else tracking
//! `origin/progress`, else a new orphan branch), committed when its files changed, and pushed when ahead of
//! `origin/progress`. A rejected push fetches and retries independent journal additions after a clean rebase.
//! Never a force push, never a merge.

use std::path::Path;

use super::FlushError;
use super::copy::{Journals, Plan};
use super::git::{self, GitOutput};
use super::snapshot::{self, Files};

/// The branch the events go to.
pub const BRANCH: &str = "progress";
/// The remote it is pushed to.
pub const REMOTE: &str = "origin";
/// The remote-tracking ref of [`BRANCH`].
pub const REMOTE_REF: &str = "refs/remotes/origin/progress";
/// The fetch refspec that updates [`REMOTE_REF`].
const FETCH_REFSPEC: &str = "+refs/heads/progress:refs/remotes/origin/progress";
/// The local branch's ref.
const LOCAL_REF: &str = "refs/heads/progress";
/// The upstream [`BRANCH`] tracks, as rebase and rev-list take it.
const UPSTREAM: &str = "origin/progress";
/// Pushes tried before a flush gives up (each failure but the last is followed by a fetch and a rebase).
pub const PUSH_TRIES: usize = 3;
/// `git ls-remote --exit-code`'s code when the ref doesn't exist.
const LS_REMOTE_NOT_FOUND: i32 = 2;
/// The marker of a worktree's checkout.
const DOT_GIT: &str = ".git";
/// A flush's commit.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Commit {
    /// Its sha.
    pub sha: String,
    /// Its message.
    pub message: String,
}

fn exists(dir: &Path, reference: &str) -> Result<bool, FlushError> {
    Ok(git::run(dir, &["rev-parse", "--verify", "--quiet", reference])?.success)
}

fn path_arg(path: &Path) -> Result<&str, FlushError> {
    path.to_str()
        .ok_or_else(|| FlushError::Setup(format!("{} is not UTF-8", path.display())))
}

fn unexpected() -> FlushError {
    FlushError::Setup("invalid progress checkout, branch or origin".into())
}

fn destination(dir: &Path, push: bool) -> Result<String, FlushError> {
    let mut args = vec!["remote", "get-url", "--all"];
    if push {
        args.push("--push");
    }
    args.push(REMOTE);
    let bytes = git::bytes(dir, &args, None).map_err(|_| unexpected())?;
    let value = std::str::from_utf8(&bytes)
        .ok()
        .and_then(|s| s.strip_suffix('\n'))
        .ok_or_else(unexpected)?;
    if value.is_empty() || value.contains(['\n', '\r']) {
        return Err(unexpected());
    }
    if value.starts_with("file:") && !value.starts_with("file:/") {
        return Err(unexpected());
    }
    if value.contains(':') && !value.starts_with(['/', '.']) {
        return Ok(value.to_owned());
    }
    let path = dir.join(value).canonicalize().map_err(|_| unexpected())?;
    Ok(path_arg(&path)?.to_owned())
}

fn canonical(path: impl AsRef<Path>) -> Result<std::path::PathBuf, FlushError> {
    path.as_ref().canonicalize().map_err(|_| unexpected())
}

fn validate(root: &Path, tree: &Path) -> Result<(), FlushError> {
    if tree.is_symlink() || canonical(tree)? != tree {
        return Err(unexpected());
    }
    let common = canonical(root.join(DOT_GIT))?;
    let record = canonical(git::ok(tree, &["rev-parse", "--absolute-git-dir"])?)?;
    let backlink = std::fs::read_to_string(record.join("gitdir")).map_err(|_| unexpected())?;
    if tree.join(DOT_GIT).is_symlink()
        || record.parent() != Some(common.join("worktrees").as_path())
        || canonical(record.join(backlink.trim_end_matches('\n')))? != tree.join(DOT_GIT)
        || canonical(git::ok(
            tree,
            &["rev-parse", "--path-format=absolute", "--git-common-dir"],
        )?)? != common
        || canonical(git::ok(tree, &["rev-parse", "--show-toplevel"])?)? != tree
        || git::ok(tree, &["symbolic-ref", "--quiet", "HEAD"])? != LOCAL_REF
        || destination(root, false)? != destination(tree, false)?
        || destination(root, true)? != destination(tree, true)?
    {
        return Err(unexpected());
    }
    Ok(())
}

/// Make only a missing worktree. Reuse requires the exact registered sibling, including an unborn progress branch.
pub fn ensure(root: &Path, tree: &Path) -> Result<(), FlushError> {
    let root = canonical(root)?;
    let mut expected = root.as_os_str().to_owned();
    expected.push(super::TREE_SUFFIX);
    if tree.is_symlink()
        || tree.parent().map(canonical).transpose()?.as_deref() != root.parent()
        || tree.file_name() != Path::new(&expected).file_name()
        || canonical(git::ok(&root, &["rev-parse", "--show-toplevel"])?)? != root
        || canonical(git::ok(&root, &["rev-parse", "--absolute-git-dir"])?)? != root.join(DOT_GIT)
    {
        return Err(unexpected());
    }
    let tree = Path::new(&expected);
    if !tree.try_exists().map_err(|_| unexpected())? {
        destination(&root, false)?;
        destination(&root, true)?;
        create(&root, tree)?;
    }
    validate(&root, tree)
}

fn fetch(dir: &Path) -> Result<(), FlushError> {
    git::ok(dir, &["fetch", "--quiet", REMOTE, FETCH_REFSPEC])
        .map_err(|_| FlushError::Setup("cannot fetch origin/progress".into()))?;
    Ok(())
}

fn create(root: &Path, tree: &Path) -> Result<(), FlushError> {
    let tree_arg = path_arg(tree)?;
    if exists(root, LOCAL_REF)? {
        git::ok(root, &["worktree", "add", "--quiet", tree_arg, BRANCH])?;
        return Ok(());
    }
    let remote = git::run(root, &["ls-remote", "--exit-code", "--heads", REMOTE, BRANCH])?;
    match remote {
        GitOutput { success: true, .. } => {
            fetch(root)?;
            git::ok(
                root,
                &[
                    "worktree", "add", "--quiet", "--track", "-b", BRANCH, tree_arg, UPSTREAM,
                ],
            )?;
        }
        GitOutput {
            code: Some(LS_REMOTE_NOT_FOUND),
            ..
        } => {
            git::ok(
                root,
                &["worktree", "add", "--quiet", "--orphan", "-b", BRANCH, tree_arg],
            )?;
        }
        _ => return Err(FlushError::Setup("cannot read origin/progress".into())),
    }
    Ok(())
}

pub(super) fn head(tree: &Path) -> Result<Files, FlushError> {
    if exists(tree, LOCAL_REF)? {
        snapshot::tracked(tree, Some(LOCAL_REF))
    } else {
        Ok(Files::new())
    }
}

pub(super) fn commit(tree: &Path, plan: &Plan) -> Result<Option<Commit>, FlushError> {
    if plan.changes.events == 0 {
        return Ok(None);
    }
    let mut args = vec!["--literal-pathspecs", "add", "--"];
    args.extend(plan.changes.paths.iter().map(String::as_str));
    git::ok(tree, &args)?;
    if snapshot::tracked(tree, None)? != plan.end || snapshot::working(tree)? != plan.end {
        return Err(unexpected());
    }
    let message = plan.changes.message();
    let mut commit = vec![
        "--literal-pathspecs",
        "commit",
        "--only",
        "--quiet",
        "-m",
        &message,
        "--",
    ];
    commit.extend(plan.changes.paths.iter().map(String::as_str));
    git::ok(tree, &commit)?;
    let sha = git::ok(tree, &["rev-parse", "HEAD"])?;
    if snapshot::tracked(tree, Some(&sha))? != plan.end
        || snapshot::tracked(tree, None)? != plan.end
        || snapshot::working(tree)? != plan.end
        || git::ok(tree, &["show", "-s", "--format=%B", &sha])? != message
    {
        return Err(FlushError::Setup("progress files changed during commit".into()));
    }
    Ok(Some(Commit { sha, message }))
}

/// Check every unpublished commit, including those left by a failed push, against its own parent.
pub(super) fn ahead(tree: &Path, journals: &Journals) -> Result<Option<(String, u64)>, FlushError> {
    if !exists(tree, LOCAL_REF)? {
        return Ok(None);
    }
    let tip = git::ok(tree, &["rev-parse", "--verify", LOCAL_REF])?;
    let range = if exists(tree, REMOTE_REF)? {
        format!("{REMOTE_REF}..{tip}")
    } else {
        tip.clone()
    };
    let commits = git::ok(tree, &["rev-list", "--parents", &range])?;
    for row in commits.lines() {
        let mut ids = row.split_whitespace();
        let commit = ids.next().ok_or_else(unexpected)?;
        let base = match ids.next() {
            Some(parent) => snapshot::tracked(tree, Some(parent))?,
            None => Files::new(),
        };
        if ids.next().is_some() {
            return Err(unexpected());
        }
        let files = snapshot::tracked(tree, Some(commit))?;
        let changes = journals.changes(&base, &files)?;
        if changes.events == 0 || git::ok(tree, &["show", "-s", "--format=%B", commit])? != changes.message() {
            return Err(FlushError::Setup(format!("unverified progress commit {commit}")));
        }
    }
    Ok((!commits.is_empty()).then_some((tip, commits.lines().count() as u64)))
}

pub(super) fn push(root: &Path, tree: &Path, journals: &Journals) -> Result<u64, FlushError> {
    for attempt in 1..=PUSH_TRIES {
        validate(root, tree)?;
        let Some((tip, waiting)) = ahead(tree, journals)? else {
            return Ok(0);
        };
        let pushed = git::run(
            tree,
            &[
                "push",
                "--quiet",
                "--no-follow-tags",
                REMOTE,
                &format!("{tip}:{LOCAL_REF}"),
            ],
        )?;
        if pushed.success {
            return Ok(waiting);
        }
        if attempt == PUSH_TRIES {
            break;
        }
        validate(root, tree)?;
        if git::ok(tree, &["rev-parse", "--verify", LOCAL_REF])? != tip {
            return Err(unexpected());
        }
        fetch(tree)?;
        journals.check(&snapshot::tracked(tree, Some(REMOTE_REF))?)?;
        validate(root, tree)?;
        let rebased = git::run(tree, &["rebase", "--quiet", "--no-update-refs", REMOTE_REF])?;
        if !rebased.success {
            let _ = git::run(tree, &["rebase", "--abort"]);
            return Err(FlushError::Setup("progress rebase failed".into()));
        }
        journals.check(&head(tree)?)?;
    }
    Err(FlushError::Setup(format!(
        "progress push failed after {PUSH_TRIES} tries"
    )))
}
