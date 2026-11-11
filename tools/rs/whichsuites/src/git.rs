//! The git calls, as the Python makes them: the same argv in the repo's folder, stdout read in text mode (UTF-8 with
//! replacement, universal newlines), stderr captured and dropped, and the exit status reported, not raised.

use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use crate::error::Error;
use crate::py::text::{decode, strip};

/// The git program.
const GIT: &str = "git";

/// A git command's outcome.
pub struct GitOutput {
    /// Whether it exited 0.
    pub ok: bool,
    /// Its stdout, as Python's text mode reads it.
    pub stdout: String,
}

/// Runs git in one repo.
pub struct Git {
    repo: PathBuf,
}

impl Git {
    /// Git in `repo`.
    pub fn new(repo: &Path) -> Self {
        Self {
            repo: repo.to_path_buf(),
        }
    }

    /// Runs `git <args>` in the repo (which_suites.py `git`).
    pub fn run(&self, args: &[&str]) -> Result<GitOutput, Error> {
        let output = Command::new(GIT)
            .args(args)
            .current_dir(&self.repo)
            .stdin(Stdio::null())
            .output()
            .map_err(|source| Error::Io {
                what: format!("{GIT} {}", args.join(" ")),
                source,
            })?;
        Ok(GitOutput {
            ok: output.status.success(),
            stdout: decode(&output.stdout),
        })
    }

    /// Runs `git <args>` and fails on a non-zero exit (`check=True`).
    pub fn checked(&self, args: &[&str]) -> Result<String, Error> {
        let out = self.run(args)?;
        if out.ok {
            Ok(out.stdout)
        } else {
            Err(Error::Git(format!("{GIT} {}", args.join(" "))))
        }
    }
}

/// The top folder of the git repo holding `dir`.
pub fn toplevel(dir: &Path) -> Result<PathBuf, Error> {
    let git = Git::new(dir);
    let out = git.run(&["rev-parse", "--show-toplevel"])?;
    if !out.ok {
        return Err(Error::NoRepo(dir.display().to_string()));
    }
    Ok(PathBuf::from(strip(&out.stdout)))
}
