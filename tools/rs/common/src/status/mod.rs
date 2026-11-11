//! The one-line `<log>.status` file beside a run's log ([`status_path`]), so a probe reads where a run is with one
//! call (docs/BUILDER.md "No polling while you wait"). The line's format is in [`line`]; [`StatusFile`] writes it
//! and [`parse`] reads it.
//!
//! Each write is atomic: the line goes to a temp file in the same folder ([`TEMP_SUFFIX`]), which is renamed over
//! the status file, so a reader sees the old line or the new one, never part of one.

mod line;

use std::io;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

pub use line::{
    DONE_FIELD, ELAPSED_FIELD, ELAPSED_UNIT, FIELD_SEPARATOR, LINE_END, PID_FIELD, ParseError, SOURCES_LOADED,
    STAGE_FIELD, STAGE_START, STARTED_FIELD, STEP_FIELD, STEP_OF, Status, parse, valid_stage,
};

/// The status file's suffix after the log's path.
pub const STATUS_SUFFIX: &str = ".status";
/// The temp file's suffix after the status file's path.
pub const TEMP_SUFFIX: &str = ".tmp";

/// The status file beside the log at `log`: the log's path and [`STATUS_SUFFIX`].
pub fn status_path(log: &Path) -> PathBuf {
    let mut name = log.as_os_str().to_owned();
    name.push(STATUS_SUFFIX);
    PathBuf::from(name)
}

/// Now, in unix seconds.
pub fn unix_now() -> io::Result<u64> {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|since| since.as_secs())
        .map_err(io::Error::other)
}

/// Reads and parses the status file beside the log at `log`.
pub fn read(log: &Path) -> io::Result<Status> {
    let text = std::fs::read_to_string(status_path(log))?;
    parse(&text).map_err(|error| io::Error::new(io::ErrorKind::InvalidData, error))
}

/// Writes a run's status file: every change rewrites the line with the elapsed seconds at that moment.
#[derive(Debug)]
pub struct StatusFile {
    path: PathBuf,
    temp: PathBuf,
    status: Status,
}

impl StatusFile {
    /// Starts the status file for the log at `log`, for this process, at stage [`STAGE_START`], step 0 of
    /// `total_steps`, and writes it.
    pub fn new(log: &Path, total_steps: u32) -> io::Result<Self> {
        let path = status_path(log);
        let mut temp = path.as_os_str().to_owned();
        temp.push(TEMP_SUFFIX);
        let status = Status {
            pid: std::process::id(),
            stage: STAGE_START.to_owned(),
            step: 0,
            steps: total_steps,
            started: unix_now()?,
            elapsed: 0,
            sources_loaded: false,
            done: None,
        };
        let mut file = Self {
            path,
            temp: PathBuf::from(temp),
            status,
        };
        file.write()?;
        Ok(file)
    }

    /// The status as last written.
    pub fn status(&self) -> &Status {
        &self.status
    }

    /// The status file's path.
    pub fn path(&self) -> &Path {
        &self.path
    }

    /// Moves to stage `name`; fails on a name [`valid_stage`] rejects.
    pub fn stage(&mut self, name: &str) -> io::Result<()> {
        if !valid_stage(name) {
            return Err(io::Error::new(
                io::ErrorKind::InvalidInput,
                format!("status: bad stage name {name:?}"),
            ));
        }
        name.clone_into(&mut self.status.stage);
        self.write()
    }

    /// Moves to step `n`; fails past the step count.
    pub fn step(&mut self, n: u32) -> io::Result<()> {
        if n > self.status.steps {
            let steps = self.status.steps;
            return Err(io::Error::new(
                io::ErrorKind::InvalidInput,
                format!("status: step {n} of {steps}"),
            ));
        }
        self.status.step = n;
        self.write()
    }

    /// Marks the run's sources loaded.
    pub fn sources_loaded(&mut self) -> io::Result<()> {
        self.status.sources_loaded = true;
        self.write()
    }

    /// Marks the run ended with `exit_code`.
    pub fn done(&mut self, exit_code: i32) -> io::Result<()> {
        self.status.done = Some(exit_code);
        self.write()
    }

    /// Writes the line with the elapsed seconds now, atomically.
    fn write(&mut self) -> io::Result<()> {
        self.status.elapsed = unix_now()?.saturating_sub(self.status.started);
        std::fs::write(&self.temp, format!("{}{LINE_END}", self.status))?;
        std::fs::rename(&self.temp, &self.path)
    }
}
