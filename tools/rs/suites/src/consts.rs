//! run_suites.py's named constants, each with its Python name and `file:line` (studio/gates/run_suites.py unless
//! noted). Discovery's constants (`STUDIO`, `TESTS_SEGMENT`, `SUITE_EXTS`, `HEADER_LINES`, `BUNDLE_RUNNER`) are the
//! whichsuites crate's, the one port of discovery.

use std::time::Duration;

/// A suite's time before its group is ended (`SUITE_TIMEOUT_S`, studio/gates/run_suites.py:74).
pub const SUITE_TIMEOUT_S: u64 = 1800;
/// The output lines a FAIL shows (`TAIL_LINES`, studio/gates/run_suites.py:75).
pub const TAIL_LINES: usize = 15;
/// A suite's group's time to end on SIGTERM before it gets SIGKILL (`STOP_GRACE_S`, studio/gates/run_suites.py:78).
pub const STOP_GRACE: Duration = Duration::from_secs(5);
/// How often a stop checks whether the suites' groups have ended (`STOP_POLL_S`, studio/gates/run_suites.py:79).
pub const STOP_POLL: Duration = Duration::from_millis(50);
/// A stopped run exits with this plus the signal's number (`SIGNAL_EXIT_BASE`, studio/gates/run_suites.py:80).
pub const SIGNAL_EXIT_BASE: i32 = 128;
/// Printed in place of the DONE line when a signal stops the run (`STOPPED_LINE`, studio/gates/run_suites.py:81, without its newline).
pub const STOPPED_LINE: &str = "STOPPED by signal {name}: ended {count} suites";
/// The shell a suite's command runs under (`["sh", "-c", cmd]`, studio/gates/run_suites.py:219).
pub const SHELL: &str = "sh";
/// The shell's option that takes the command as text (studio/gates/run_suites.py:219).
pub const SHELL_COMMAND: &str = "-c";
/// The indent of a FAIL's tail lines and of the self-test's shown lines (`"     "`, studio/gates/run_suites.py:282).
pub const INDENT: &str = "     ";

/// Suites that fail on main for a reason outside this runner, by name, with the reason (`KNOWN`): they print KNOWN
/// instead of FAIL and don't fail the run. A suite comes off the list the moment its fix lands (studio/gates/run_suites.py:106).
pub const KNOWN: &[(&str, &str)] = &[];

/// A passing suite's line (`f"PASS {name} ({last})"`, studio/gates/run_suites.py:276).
pub const PASS_LINE: &str = "PASS {name} ({last})";
/// Under a passing KNOWN suite (`f"     {name} passes: take it off run_suites.py's KNOWN"`, studio/gates/run_suites.py:278).
pub const KNOWN_PASSES: &str = "     {name} passes: take it off run_suites' KNOWN";
/// A failing suite's first line (`f"{label} {name} ({status})"`, studio/gates/run_suites.py:281).
pub const FAIL_HEAD: &str = "{label} {name} ({status})";
/// The label of a failing suite (studio/gates/run_suites.py:280).
pub const FAIL_LABEL: &str = "FAIL";
/// The label of a failing KNOWN suite (studio/gates/run_suites.py:280).
pub const KNOWN_LABEL: &str = "KNOWN";
/// After a failing KNOWN suite's head (`f" [known: {KNOWN[name]}]"`, studio/gates/run_suites.py:281).
pub const KNOWN_REASON: &str = " [known: {reason}]";
/// A suite's status when it exited (`f"exit {p.returncode}"`, studio/gates/run_suites.py:258).
pub const STATUS_EXIT: &str = "exit {code}";
/// A suite's status when it outlived [`SUITE_TIMEOUT_S`] (`f"timed out after {SUITE_TIMEOUT_S} s"`, studio/gates/run_suites.py:265).
pub const STATUS_TIMED_OUT: &str = "timed out after {seconds} s";
/// A suite's status when the run stopped before it started (studio/gates/run_suites.py:255).
pub const STATUS_NOT_STARTED: &str = "not started: the run is stopping";
/// The run's last line (`f"DONE {passed} passed, {failed} failed"`, studio/gates/run_suites.py:504).
pub const DONE_LINE: &str = "DONE {passed} passed, {failed} failed";
/// After the DONE line's counts when KNOWN suites failed (`f", {known} known failures"`, studio/gates/run_suites.py:505).
pub const DONE_KNOWN: &str = ", {known} known failures";
/// A `--list` line (`f"{name}: {cmd}"`, studio/gates/run_suites.py:493).
pub const LIST_LINE: &str = "{name}: {cmd}";
/// A test file whose command sits past the header (`late_command_problems`, studio/gates/run_suites.py:153).
pub const LATE_COMMAND: &str = "FAIL {path}:{line} run command past line {header}, move it into the header: {text}";
/// The exit code of a failed run, of a late command (`sys.exit(1 ...)`, studio/gates/run_suites.py:506), and of an
/// `--only` name that matches no suite (`select::NO_SUITE`).
pub const FAIL_EXIT: i32 = 1;

/// The self-test's name in its PASS or FAIL line (`SELF_TEST_NAME`, studio/gates/run_suites.py:83).
pub const SELF_TEST_NAME: &str = "lock queue";
/// A self-test taker's line once it holds its lock (`SELF_TEST_READY`, studio/gates/run_suites.py:84).
pub const SELF_TEST_READY: &str = "holding";
/// The self-test's temporary pool file (`SELF_TEST_LOCK_FILE`, studio/gates/run_suites.py:85).
pub const SELF_TEST_LOCK_FILE: &str = "full-suite.lock";
/// The self-test's temporary full-suite lock file (`SELF_TEST_FULL_LOCK_FILE`, studio/gates/run_suites.py:86).
pub const SELF_TEST_FULL_LOCK_FILE: &str = "full-suite.lock.fullsuite";
/// The temporary pool's slots: two holders hold at once, a third and a fourth taker wait (`SELF_TEST_POOL`, studio/gates/run_suites.py:87).
pub const SELF_TEST_POOL: usize = 2;
/// Fails a hung self-test; never waited on when it passes (`SELF_TEST_TIMEOUT_S`, studio/gates/run_suites.py:88).
pub const SELF_TEST_TIMEOUT: Duration = Duration::from_secs(30);
