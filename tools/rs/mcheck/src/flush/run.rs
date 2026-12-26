//! One flush, run by a caller that holds the flush lock: the stamp, the root check, the worktree, the copy, the
//! commit and the push.

use std::path::Path;

use super::{FlushError, FlushPaths, Flushed, copy, due, git, tree};

/// The args that print the common git dir as an absolute path.
const COMMON_DIR_ARGS: [&str; 3] = ["rev-parse", "--path-format=absolute", "--git-common-dir"];

/// Checks `root` is the main checkout of a repository (the parent of its own common git dir), so a flush never
/// works on a repository that merely contains it.
fn check_root(root: &Path) -> Result<(), FlushError> {
    let common = git::ok(root, &COMMON_DIR_ARGS)?;
    let found = Path::new(&common).parent().map(Path::to_path_buf);
    let same = match (found.map(|path| path.canonicalize()), root.canonicalize()) {
        (Some(Ok(found)), Ok(root)) => found == root,
        _ => false,
    };
    if same {
        Ok(())
    } else {
        Err(FlushError::Setup(format!(
            "{} is not a main checkout (its common git dir is {common})",
            root.display()
        )))
    }
}

/// Runs one flush at `now_ms` (unix milliseconds); the caller holds the flush lock. The stamp is written first, so
/// a flush that fails still counts as the last flush and calls don't retry it at once.
pub fn run(paths: &FlushPaths, now_ms: u64) -> Result<Flushed, FlushError> {
    due::write_stamp(&paths.stamp, now_ms)
        .map_err(|source| FlushError::io(format!("write the stamp {}", paths.stamp.display()), source))?;
    check_root(&paths.root)?;
    tree::ensure(&paths.root, &paths.tree)?;
    let journals = copy::Journals::read(&paths.root)?;
    tree::ahead(&paths.tree, &journals)?;
    let head = tree::head(&paths.tree)?;
    let plan = journals.plan(&head)?;
    plan.apply(&paths.tree, &head)?;
    let commit = tree::commit(&paths.tree, &plan)?;
    let pushed = tree::push(&paths.root, &paths.tree, &journals)?;
    Ok(Flushed::Ran {
        copied: plan.changes.events,
        commit,
        pushed,
    })
}
