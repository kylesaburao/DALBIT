//! run_suites.py's named constants, each with its Python name and value (studio/gates/run_suites.py unless noted).

use std::time::Duration;

/// The folder suites live under (`STUDIO`).
pub const STUDIO: &str = "studio";
/// The folder segment that marks a test (`TESTS_SEGMENT`).
pub const TESTS_SEGMENT: &str = "tests";
/// A suite's file extensions (`SUITE_EXTS`).
pub const SUITE_EXTS: [&str; 3] = [".luau", ".sh", ".py"];
/// A Python file's extension.
pub const PY_EXT: &str = ".py";
/// A shell script's extension.
pub const SH_EXT: &str = ".sh";
/// The header's length in lines (`HEADER_LINES`).
pub const HEADER_LINES: usize = 60;
/// A suite's time before its group is ended (`SUITE_TIMEOUT_S`).
pub const SUITE_TIMEOUT_S: u64 = 1800;
/// The output lines a FAIL shows (`TAIL_LINES`).
pub const TAIL_LINES: usize = 15;
/// A suite's group's time to end on SIGTERM before it gets SIGKILL (`STOP_GRACE_S`).
pub const STOP_GRACE: Duration = Duration::from_secs(5);
/// How often a stop checks whether the suites' groups have ended (`STOP_POLL_S`).
pub const STOP_POLL: Duration = Duration::from_millis(50);
/// A stopped run exits with this plus the signal's number (`SIGNAL_EXIT_BASE`).
pub const SIGNAL_EXIT_BASE: i32 = 128;
/// Printed in place of the DONE line when a signal stops the run (`STOPPED_LINE`, without its newline).
pub const STOPPED_LINE: &str = "STOPPED by signal {name}: ended {count} suites";
/// The script that runs the test named after it, so the test names the suite (`BUNDLE_RUNNER`).
pub const BUNDLE_RUNNER: &str = "studio/gates/luau_bundle.py";
/// What joins commands in a suite's command line (`cmd.split("&&")`).
pub const AND_THEN: &str = "&&";
/// The shell a suite's command runs under (`["sh", "-c", cmd]`).
pub const SHELL: &str = "sh";
/// The shell's option that takes the command as text.
pub const SHELL_COMMAND: &str = "-c";
/// The indent of a FAIL's tail lines and of the self-test's shown lines (`"     "`).
pub const INDENT: &str = "     ";

/// Suites that fail on main for a reason outside this runner, by name, with the reason (`KNOWN`): they print KNOWN
/// instead of FAIL and don't fail the run. A suite comes off the list the moment its fix lands.
pub const KNOWN: &[(&str, &str)] = &[];

/// A passing suite's line (`f"PASS {name} ({last})"`).
pub const PASS_LINE: &str = "PASS {name} ({last})";
/// Under a passing KNOWN suite (`f"     {name} passes: take it off run_suites.py's KNOWN"`).
pub const KNOWN_PASSES: &str = "     {name} passes: take it off run_suites.py's KNOWN";
/// A failing suite's first line (`f"{label} {name} ({status})"`).
pub const FAIL_HEAD: &str = "{label} {name} ({status})";
/// The label of a failing suite.
pub const FAIL_LABEL: &str = "FAIL";
/// The label of a failing KNOWN suite.
pub const KNOWN_LABEL: &str = "KNOWN";
/// After a failing KNOWN suite's head (`f" [known: {KNOWN[name]}]"`).
pub const KNOWN_REASON: &str = " [known: {reason}]";
/// A suite's status when it exited (`f"exit {p.returncode}"`).
pub const STATUS_EXIT: &str = "exit {code}";
/// A suite's status when it outlived [`SUITE_TIMEOUT_S`] (`f"timed out after {SUITE_TIMEOUT_S} s"`).
pub const STATUS_TIMED_OUT: &str = "timed out after {seconds} s";
/// A suite's status when the run stopped before it started.
pub const STATUS_NOT_STARTED: &str = "not started: the run is stopping";
/// The run's last line (`f"DONE {passed} passed, {failed} failed"`).
pub const DONE_LINE: &str = "DONE {passed} passed, {failed} failed";
/// After the DONE line's counts when KNOWN suites failed (`f", {known} known failures"`).
pub const DONE_KNOWN: &str = ", {known} known failures";
/// A `--list` line (`f"{name}: {cmd}"`).
pub const LIST_LINE: &str = "{name}: {cmd}";
/// A test file whose command sits past the header (`late_command_problems`).
pub const LATE_COMMAND: &str = "FAIL {path}:{line} run command past line {header}, move it into the header: {text}";
/// The exit code of a failed run, and of a late command.
pub const FAIL_EXIT: i32 = 1;

/// The self-test's name in its PASS or FAIL line (`SELF_TEST_NAME`).
pub const SELF_TEST_NAME: &str = "lock queue";
/// A self-test taker's line once it holds its lock (`SELF_TEST_READY`).
pub const SELF_TEST_READY: &str = "holding";
/// The self-test's temporary pool file (`SELF_TEST_LOCK_FILE`).
pub const SELF_TEST_LOCK_FILE: &str = "full-suite.lock";
/// The self-test's temporary full-suite lock file (`SELF_TEST_FULL_LOCK_FILE`).
pub const SELF_TEST_FULL_LOCK_FILE: &str = "full-suite.lock.fullsuite";
/// The temporary pool's slots: two holders hold at once, a third and a fourth taker wait (`SELF_TEST_POOL`).
pub const SELF_TEST_POOL: usize = 2;
/// Fails a hung self-test; never waited on when it passes (`SELF_TEST_TIMEOUT_S`).
pub const SELF_TEST_TIMEOUT: Duration = Duration::from_secs(30);
