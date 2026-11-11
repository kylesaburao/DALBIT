//! The check tiers, the check line writer and the tally every plan generator shares (brief 62; the plan's "The
//! tiers", the director's answer 1 and arch-fable's proposal 7, which the director accepted).
//!
//! - [`CheckId`] names a check (`tool.section.part.clear_of_fills`), [`ElementId`] the element it looked at; both are
//!   validated.
//! - [`TierTable`] reads a generator's checked-in table ([`table`] gives the format): each check's [`Tier`],
//!   [`Tier::Blocking`] or [`Tier::Warning`], the checks it retires, and accepted exceptions as named element pairs.
//!   A check the table doesn't list is blocking until the user's check review assigns it; [`TierTable::tier_of`] says
//!   which. A retired check is never reported: [`Report::add`] refuses it ([`Error::Retired`]).
//! - [`Outcome`] is one result: check, element (and the partner element of a check between two), passed, message.
//! - [`Report`] collects outcomes (deciding each one's [`Verdict`] as it is added) and `INFO`/`GATED` notes and writes the run's lines. [`Report::exit_code`] is 1 only
//!   when a blocking check failed.
//!
//! # The lines
//!
//! ```text
//! INFO <text>                                  the caller's notes, first, in the order added
//! GATED <text>
//! PASS <check id> <element>: <message>         then one line per outcome, sorted by check id, then element,
//! FAIL <check id> <element>: <message>         then partner, then the order added; a check between two elements
//! WARN <check id> <element>: <message>         writes `<element> <partner>` in the element field
//! EXCEPTED <check id> <element> <partner>: <message>
//! <count> <check id>                           the tally: one line per failing blocking check, the most first
//! blocking failures <n>, warnings <m>, passed <p>   the summary, last
//! ```
//!
//! `FAIL` is a blocking check's failure and `WARN` a warning-tier check's. A failure between a pair the table
//! excepts, in either order, is `EXCEPTED` and fails nothing, whatever the tier. The tally is the grouping
//! `docs/BUILDER.md` reads a log with (`grep FAIL <log> | sed -E 's/[0-9.-]+/#/g' | sort | uniq -c | sort -rn`), per
//! check id instead of per normalised line, as `<count> <check id>` (the count unpadded, as `mjob`'s report writes it).
//! Only a blocking failure's line holds `FAIL` and only a warning's holds `WARN`: the tally and the summary
//! ([`SUMMARY_WORD`]) hold neither, and a note, a message or an element id holding either is an
//! [`Error::ReservedWord`] ([`RESERVED_WORDS`]). So `grep FAIL` (and `mjob`'s report) counts exactly the blocking
//! failures, and a clean run has no line it matches.
//!
//! # Differences from `seoul_plan.py`'s lines
//!
//! `seoul_plan.py` prints `PASS <num> <message>` and `FAIL <num> <message>` for the core's numbered checks
//! (`1.` to `4.`), `PASS <section>: <message>` and `FAIL <section>: <message>` for a section's, `INFO <num> <text>`,
//! one `GATED fall limit: ...` line (or a `PASS fall limit: ...`), a `NOTE ...` line, and ends on `ALL PASS` or
//! `FAILED`, exiting 1 on any FAIL. Its sections' warnings go to stderr as `<module>: WARN <message>` and fail nothing.
//! Here:
//! - a check line names a check id and an element instead of a check number or a section key, and the lines are
//!   sorted, not in the order the checks ran;
//! - `WARN` is a warning-tier check's failure on stdout, in the same form as `FAIL`;
//! - `EXCEPTED` is new (named exception pairs in place of the `ACCEPT_*` counts);
//! - `INFO` and `GATED` take the caller's text as given and come first; a `NOTE` is an `INFO`;
//! - the tally and the summary line replace `ALL PASS` and `FAILED`; the exit code is 1 only on a blocking FAIL.

mod error;
mod id;
mod outcome;
mod report;
pub mod table;
mod tier;

pub use error::{Error, TableProblem};
pub use id::{CHECK_ID_CHARS, CHECK_ID_MIN_SEGMENTS, CHECK_ID_SEPARATOR, CheckId, ELEMENT_ID_FORBIDDEN, ElementId};
pub use outcome::Outcome;
pub use report::{
    Counts, EXCEPTED_WORD, FAIL_EXIT, FAIL_WORD, GATED_WORD, INFO_WORD, PASS_EXIT, PASS_WORD, RESERVED_WORDS, Report,
    SUMMARY_FAILURES, SUMMARY_PASSED, SUMMARY_WARNINGS, SUMMARY_WORD, Verdict, WARN_WORD,
};
pub use table::{RETIRED_WORD, TierTable};
pub use tier::{BLOCKING_WORD, DEFAULT_TIER, Tier, TierOf, TierSource, WARNING_WORD};
