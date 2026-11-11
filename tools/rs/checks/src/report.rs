//! [`Report`]: collects a run's outcomes and notes and writes its lines, its tally and its summary.

use std::collections::BTreeMap;
use std::io::{self, Write};

use crate::error::Error;
use crate::id::{CheckId, ElementId};
use crate::outcome::{Outcome, line_text};
use crate::table::TierTable;
use crate::tier::Tier;

/// A passed check's line word.
pub const PASS_WORD: &str = "PASS";
/// A blocking check's failure.
pub const FAIL_WORD: &str = "FAIL";
/// A warning-tier check's failure.
pub const WARN_WORD: &str = "WARN";
/// A failure between a pair the tier table excepts.
pub const EXCEPTED_WORD: &str = "EXCEPTED";
/// A note from the caller.
pub const INFO_WORD: &str = "INFO";
/// A failure the caller holds back from failing the run (another owner's limit), passed through as given.
pub const GATED_WORD: &str = "GATED";
/// The summary line's first word: `blocking failures n, warnings m, passed p`. The summary holds neither
/// [`FAIL_WORD`] nor [`WARN_WORD`], so `grep FAIL` and `grep WARN` on a log count only real failure lines.
pub const SUMMARY_WORD: &str = "blocking";
/// The summary's name for the blocking failures' count.
pub const SUMMARY_FAILURES: &str = "failures";
/// The summary's name for the warnings' count.
pub const SUMMARY_WARNINGS: &str = "warnings";
/// The summary's name for the passes' count.
pub const SUMMARY_PASSED: &str = "passed";
/// The words no caller text may hold (a note, a message or an element id), so that only a failure's own line holds
/// [`FAIL_WORD`] and only a warning's [`WARN_WORD`].
pub const RESERVED_WORDS: [&str; 2] = [FAIL_WORD, WARN_WORD];
/// The exit code of a run with a blocking failure; any other run exits 0.
pub const FAIL_EXIT: i32 = 1;
/// The exit code of a run without one.
pub const PASS_EXIT: i32 = 0;

/// How one outcome counts, and the word its line starts with.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Verdict {
    /// It passed: [`PASS_WORD`].
    Pass,
    /// A blocking check failed: [`FAIL_WORD`].
    Fail,
    /// A warning-tier check failed: [`WARN_WORD`].
    Warn,
    /// It failed between a pair the tier table excepts: [`EXCEPTED_WORD`].
    Excepted,
}

impl Verdict {
    /// The word the outcome's line starts with.
    pub fn word(self) -> &'static str {
        match self {
            Self::Pass => PASS_WORD,
            Self::Fail => FAIL_WORD,
            Self::Warn => WARN_WORD,
            Self::Excepted => EXCEPTED_WORD,
        }
    }
}

/// How a run's outcomes count.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Counts {
    /// `FAIL` lines: blocking checks that failed.
    pub blocking_fail: usize,
    /// `WARN` lines: warning-tier checks that failed.
    pub warn: usize,
    /// `PASS` lines.
    pub pass: usize,
    /// `EXCEPTED` lines: failures between an excepted pair.
    pub excepted: usize,
}

/// A run's report over one tier table.
#[derive(Debug)]
pub struct Report<'t> {
    table: &'t TierTable,
    notes: Vec<String>,
    /// Each outcome with its verdict, decided when it was added.
    outcomes: Vec<(Outcome, Verdict)>,
}

impl<'t> Report<'t> {
    /// An empty report whose tiers and exceptions come from `table`.
    pub fn new(table: &'t TierTable) -> Self {
        Self {
            table,
            notes: Vec::new(),
            outcomes: Vec::new(),
        }
    }

    /// Adds an outcome. Fails with [`Error::Retired`] if the table retires its check, so a retired check is never
    /// reported.
    pub fn add(&mut self, outcome: Outcome) -> Result<(), Error> {
        let verdict = self.verdict(&outcome)?;
        self.outcomes.push((outcome, verdict));
        Ok(())
    }

    /// Adds an `INFO <text>` line. Fails if `text` holds a line break.
    pub fn info(&mut self, text: &str) -> Result<(), Error> {
        self.note(INFO_WORD, text)
    }

    /// Adds a `GATED <text>` line, which fails nothing. Fails if `text` holds a line break.
    pub fn gated(&mut self, text: &str) -> Result<(), Error> {
        self.note(GATED_WORD, text)
    }

    fn note(&mut self, word: &str, text: &str) -> Result<(), Error> {
        self.notes.push(format!("{word} {}", line_text(text)?));
        Ok(())
    }

    /// How `outcome` counts: the table's exceptions, then its check's tier, decide a failure's verdict. Fails with
    /// [`Error::Retired`] if the table retires its check, whether it passed or not.
    pub fn verdict(&self, outcome: &Outcome) -> Result<Verdict, Error> {
        let tier = self.table.tier_of(&outcome.check)?.tier;
        if outcome.passed {
            return Ok(Verdict::Pass);
        }
        if let Some(partner) = &outcome.partner
            && self.table.is_excepted(&outcome.check, &outcome.element, partner)
        {
            return Ok(Verdict::Excepted);
        }
        Ok(match tier {
            Tier::Blocking => Verdict::Fail,
            Tier::Warning => Verdict::Warn,
        })
    }

    /// The outcomes in line order: by check id, then element, then partner (none first), then failures before
    /// passes, then message, so the order never depends on the order they were added in.
    fn sorted(&self) -> Vec<&(Outcome, Verdict)> {
        let mut sorted: Vec<&(Outcome, Verdict)> = self.outcomes.iter().collect();
        sorted.sort_by(|a, b| line_key(&a.0).cmp(&line_key(&b.0)));
        sorted
    }

    /// How the outcomes count.
    pub fn counts(&self) -> Counts {
        let mut counts = Counts::default();
        for &(_, verdict) in &self.outcomes {
            match verdict {
                Verdict::Pass => counts.pass += 1,
                Verdict::Fail => counts.blocking_fail += 1,
                Verdict::Warn => counts.warn += 1,
                Verdict::Excepted => counts.excepted += 1,
            }
        }
        counts
    }

    /// The blocking checks that failed, with their `FAIL` counts: the most first, then by check id.
    pub fn tally(&self) -> Vec<(usize, &CheckId)> {
        let mut by_check: BTreeMap<&CheckId, usize> = BTreeMap::new();
        for (outcome, _) in self.outcomes.iter().filter(|(_, v)| *v == Verdict::Fail) {
            *by_check.entry(&outcome.check).or_default() += 1;
        }
        let mut tally: Vec<(usize, &CheckId)> = by_check.into_iter().map(|(id, n)| (n, id)).collect();
        tally.sort_by(|a, b| b.0.cmp(&a.0).then_with(|| a.1.cmp(b.1)));
        tally
    }

    /// [`FAIL_EXIT`] if any blocking check failed, else [`PASS_EXIT`].
    pub fn exit_code(&self) -> i32 {
        if self.counts().blocking_fail > 0 {
            FAIL_EXIT
        } else {
            PASS_EXIT
        }
    }

    /// The report's lines, in order: the notes as added; each outcome's line, sorted
    /// (`<WORD> <check id> <element>[ <partner>]: <message>`); the tally, one `<count> <check id>` line per failing
    /// blocking check; and the summary, `blocking failures n, warnings m, passed p` ([`SUMMARY_WORD`]).
    pub fn lines(&self) -> Vec<String> {
        let mut lines = self.notes.clone();
        for (outcome, verdict) in self.sorted() {
            let partner = outcome.partner.as_ref().map(|p| format!(" {p}")).unwrap_or_default();
            let (word, check, element, message) = (verdict.word(), &outcome.check, &outcome.element, &outcome.message);
            lines.push(format!("{word} {check} {element}{partner}: {message}"));
        }
        lines.extend(
            self.tally()
                .into_iter()
                .map(|(count, check)| format!("{count} {check}")),
        );
        let counts = self.counts();
        lines.push(format!(
            "{SUMMARY_WORD} {SUMMARY_FAILURES} {}, {SUMMARY_WARNINGS} {}, {SUMMARY_PASSED} {}",
            counts.blocking_fail, counts.warn, counts.pass
        ));
        lines
    }

    /// Writes [`Report::lines`] to `out`, one per line.
    pub fn write_to(&self, out: &mut impl Write) -> io::Result<()> {
        for line in self.lines() {
            writeln!(out, "{line}")?;
        }
        Ok(())
    }
}

/// The key [`Report::sorted`] orders outcomes by.
type LineKey<'o> = (&'o CheckId, &'o ElementId, &'o Option<ElementId>, bool, &'o str);

fn line_key(o: &Outcome) -> LineKey<'_> {
    (&o.check, &o.element, &o.partner, o.passed, &o.message)
}
