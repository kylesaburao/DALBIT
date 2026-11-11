//! What the gatherers collect and the renderer prints: plain data, so tests build it by hand.

/// One unlanded branch.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct BranchRow {
    /// The branch's short name.
    pub name: String,
    /// Its tip's short sha.
    pub short: String,
    /// Its last commit's time, in unix seconds.
    pub committed: u64,
    /// Commits ahead of and behind origin/main, or why they weren't counted.
    pub counts: Result<(u64, u64), String>,
    /// The worktree it is checked out in, if any.
    pub worktree: Option<String>,
}

/// The branches block.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Branches {
    /// The rows shown, newest first.
    pub rows: Vec<BranchRow>,
    /// Branches past the row limit.
    pub more: usize,
}

/// Where a job is.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum JobState {
    /// Not done, and its pid is alive.
    Running,
    /// Done with this exit code.
    Done(i32),
    /// Not done, and its pid is gone.
    Dead,
    /// Its meta file could not be read; why.
    Unreadable(String),
}

/// One job.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct JobRow {
    /// The job id (the folder's name when the meta can't be read).
    pub id: String,
    /// The check's name.
    pub check: String,
    /// The short sha.
    pub short: String,
    /// The job's state.
    pub state: JobState,
    /// Its status file's stage, step and step count, or why the status wasn't read.
    pub stage: Result<(String, u32, u32), String>,
    /// Its start, in unix seconds.
    pub started: u64,
    /// Seconds run: live from the start while running, else the status's last elapsed.
    pub elapsed: u64,
}

/// The jobs block.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Jobs {
    /// The rows shown: running first, then finished, newest first.
    pub rows: Vec<JobRow>,
    /// Jobs past the row limit.
    pub more: usize,
}

/// The pool block.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct PoolState {
    /// Slots free.
    pub free: usize,
    /// Slots in the pool.
    pub size: usize,
    /// The full-suite lock's holder, `None` when free, or why it wasn't probed.
    pub full_suite: Result<Option<String>, String>,
}

/// The places block.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Places {
    /// `places.sh status`'s output lines.
    pub lines: Vec<String>,
    /// Why it failed (its exit code, or why it didn't run), if it did.
    pub failure: Option<String>,
}

/// Everything one screen shows.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Snapshot {
    /// The window, in hours.
    pub hours: u64,
    /// When it was gathered, in unix seconds.
    pub now: u64,
    /// The branches, or why they weren't read.
    pub branches: Result<Branches, String>,
    /// The jobs folder read, for the heading.
    pub jobs_root: String,
    /// The jobs, or why they weren't read.
    pub jobs: Result<Jobs, String>,
    /// The pool, or why it wasn't probed.
    pub pool: Result<PoolState, String>,
    /// The places.
    pub places: Places,
}
