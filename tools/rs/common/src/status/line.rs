//! The status line's format and parser. One line, fields joined by [`FIELD_SEPARATOR`], always in this order:
//!
//! `pid 4242; stage build; step 2 of 6; started 1762900000; elapsed 41s; sources loaded; done exit 0`
//!
//! `sources loaded` appears once the run has loaded its sources, and `done exit <code>` once it has ended.
//! `started` is the run's start in unix seconds and `elapsed` the seconds from the start to the line's last write.

use std::fmt;

/// Joins the fields.
pub const FIELD_SEPARATOR: &str = "; ";
/// The run's process id.
pub const PID_FIELD: &str = "pid ";
/// The stage the run is in.
pub const STAGE_FIELD: &str = "stage ";
/// The step, as `step <n> of <total>`.
pub const STEP_FIELD: &str = "step ";
/// Between a step and the step count.
pub const STEP_OF: &str = " of ";
/// The run's start in unix seconds.
pub const STARTED_FIELD: &str = "started ";
/// Seconds from the start to the last write, as `elapsed <n>s`.
pub const ELAPSED_FIELD: &str = "elapsed ";
/// After the elapsed seconds.
pub const ELAPSED_UNIT: &str = "s";
/// Present once the run has loaded its sources.
pub const SOURCES_LOADED: &str = "sources loaded";
/// The run's end, as `done exit <code>`.
pub const DONE_FIELD: &str = "done exit ";
/// The stage a run is in before it names one.
pub const STAGE_START: &str = "start";
/// The end of the file's one line.
pub const LINE_END: char = '\n';
/// Characters a stage name can't hold, since they would end the line.
const LINE_BREAKS: [char; 2] = ['\n', '\r'];

/// One status line, parsed.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Status {
    /// The run's process id.
    pub pid: u32,
    /// The stage the run is in ([`STAGE_START`] until it names one).
    pub stage: String,
    /// The step the run is on (0 before the first).
    pub step: u32,
    /// The run's number of steps.
    pub steps: u32,
    /// The run's start, in unix seconds.
    pub started: u64,
    /// Seconds from the start to the line's last write.
    pub elapsed: u64,
    /// True once the run has loaded its sources.
    pub sources_loaded: bool,
    /// The run's exit code once it has ended.
    pub done: Option<i32>,
}

impl Status {
    /// The run's elapsed seconds at `now` (unix seconds): live from the start while it runs, the last written
    /// elapsed once it has ended.
    pub fn elapsed_at(&self, now: u64) -> u64 {
        match self.done {
            Some(_) => self.elapsed,
            None => now.saturating_sub(self.started),
        }
    }
}

impl fmt::Display for Status {
    /// The status line, without its newline.
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let sep = FIELD_SEPARATOR;
        write!(f, "{PID_FIELD}{}{sep}{STAGE_FIELD}{}", self.pid, self.stage)?;
        write!(f, "{sep}{STEP_FIELD}{}{STEP_OF}{}", self.step, self.steps)?;
        write!(
            f,
            "{sep}{STARTED_FIELD}{}{sep}{ELAPSED_FIELD}{}{ELAPSED_UNIT}",
            self.started, self.elapsed
        )?;
        if self.sources_loaded {
            write!(f, "{sep}{SOURCES_LOADED}")?;
        }
        if let Some(code) = self.done {
            write!(f, "{sep}{DONE_FIELD}{code}")?;
        }
        Ok(())
    }
}

/// Why a status line didn't parse.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ParseError {
    /// The line as read.
    pub line: String,
    /// What was wrong with it.
    pub reason: &'static str,
}

impl fmt::Display for ParseError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "status line {:?}: {}", self.line, self.reason)
    }
}

impl std::error::Error for ParseError {}

/// True when `stage` can stand in a status line: non-empty, with no field separator and no line break.
pub fn valid_stage(stage: &str) -> bool {
    !stage.is_empty() && !stage.contains(FIELD_SEPARATOR) && !stage.contains(LINE_BREAKS)
}

/// Parses a status file's contents (one line, its newline optional).
pub fn parse(text: &str) -> Result<Status, ParseError> {
    let line = text.strip_suffix(LINE_END).unwrap_or(text);
    let fail = |reason| ParseError {
        line: line.to_owned(),
        reason,
    };
    let mut fields = line.split(FIELD_SEPARATOR);
    let mut next = |prefix: &str, reason| {
        fields
            .next()
            .and_then(|f| f.strip_prefix(prefix))
            .ok_or_else(|| fail(reason))
    };
    let pid = next(PID_FIELD, "no pid")?.parse().map_err(|_| fail("bad pid"))?;
    let stage = next(STAGE_FIELD, "no stage")?.to_owned();
    let (step, steps) = next(STEP_FIELD, "no step")?
        .split_once(STEP_OF)
        .ok_or_else(|| fail("bad step"))?;
    let step = step.parse().map_err(|_| fail("bad step"))?;
    let steps = steps.parse().map_err(|_| fail("bad step count"))?;
    let started = next(STARTED_FIELD, "no start")?
        .parse()
        .map_err(|_| fail("bad start"))?;
    let elapsed = next(ELAPSED_FIELD, "no elapsed")?;
    let elapsed = elapsed
        .strip_suffix(ELAPSED_UNIT)
        .and_then(|s| s.parse().ok())
        .ok_or_else(|| fail("bad elapsed"))?;
    let mut status = Status {
        pid,
        stage,
        step,
        steps,
        started,
        elapsed,
        sources_loaded: false,
        done: None,
    };
    let mut rest = line.split(FIELD_SEPARATOR).skip(5).peekable();
    if rest.next_if_eq(&SOURCES_LOADED).is_some() {
        status.sources_loaded = true;
    }
    if let Some(field) = rest.next() {
        let code = field.strip_prefix(DONE_FIELD).ok_or_else(|| fail("unknown field"))?;
        status.done = Some(code.parse().map_err(|_| fail("bad exit code"))?);
    }
    if rest.next().is_some() {
        return Err(fail("fields after done"));
    }
    Ok(status)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample() -> Status {
        Status {
            pid: 4242,
            stage: "build".to_owned(),
            step: 2,
            steps: 6,
            started: 1_762_900_000,
            elapsed: 41,
            sources_loaded: true,
            done: None,
        }
    }

    #[test]
    fn formats_the_documented_line() {
        assert_eq!(
            sample().to_string(),
            "pid 4242; stage build; step 2 of 6; started 1762900000; elapsed 41s; sources loaded"
        );
        let done = Status {
            done: Some(0),
            ..sample()
        };
        assert!(done.to_string().ends_with("; sources loaded; done exit 0"));
    }

    #[test]
    fn round_trips_every_shape() {
        for sources_loaded in [false, true] {
            for done in [None, Some(0), Some(1), Some(-9)] {
                let status = Status {
                    sources_loaded,
                    done,
                    ..sample()
                };
                assert_eq!(parse(&format!("{status}\n")), Ok(status.clone()));
                assert_eq!(parse(&status.to_string()), Ok(status));
            }
        }
    }

    #[test]
    fn rejects_bad_lines() {
        for line in [
            "",
            "pid x; stage a; step 1 of 2; started 1; elapsed 1s",
            "pid 1; stage a; step 1/2; started 1; elapsed 1s",
            "pid 1; stage a; step 1 of 2; started 1; elapsed 1",
            "pid 1; stage a; step 1 of 2; started 1; elapsed 1s; other",
            "pid 1; stage a; step 1 of 2; started 1; elapsed 1s; done exit 0; sources loaded",
        ] {
            assert!(parse(line).is_err(), "{line}");
        }
    }

    #[test]
    fn live_elapsed() {
        assert_eq!(sample().elapsed_at(1_762_900_100), 100);
        assert_eq!(
            Status {
                done: Some(0),
                ..sample()
            }
            .elapsed_at(1_762_900_100),
            41
        );
    }

    #[test]
    fn stage_names() {
        assert!(valid_stage("build"));
        assert!(valid_stage("a;b"));
        assert!(!valid_stage(""));
        assert!(!valid_stage("a; b"));
        assert!(!valid_stage("a\nb"));
    }
}
