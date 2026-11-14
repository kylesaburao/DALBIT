//! The values the analysis reads from their homes: Kit's entries, TrackCodec's alphabet and widths and ShowNames'
//! label, curve and reason tables (each from its module's text), and the venue keys (Kit evaluated by venuekeys.luau,
//! [`crate::bundle`]).

use std::collections::BTreeMap;
use std::fs;
use std::path::Path;

use regex::Regex;

use crate::bundle;
use crate::error::{Error, Result, err};
use crate::py;

/// ShowNames, whose constant tables give the label, curve and reason names (track_analysis.py:94).
pub const NAMES_PATH: &str = "studio/club/client/Show/ShowNames.luau";
/// TrackCodec, whose alphabet and widths the encoding uses (track_analysis.py:95).
pub const CODEC_PATH: &str = "studio/club/client/Show/TrackCodec.luau";
/// ShowNames' tables (track_analysis.py:1107-1109).
pub const SECTION_LABEL_TABLE: &str = "SECTION_LABEL";
pub const REASON_TABLE: &str = "REASON";
pub const CURVE_TABLE: &str = "CURVE";

/// Kit's entry module, whose text the values are read from (track_analysis.py:93). They are read from the text, as
/// track_analysis.py reads them: the `kit` crate's static reading marks all of Kit.ClubLife unknown (a loop in Kit
/// may change it), while each entry read here is a literal.
const KIT_PATH: &str = "studio/build/Kit.luau";
/// Kit.ClubLife.B2B.TempoRange, Kit.ClubLife.PhraseBeats, Kit.ClubLife.BarBeats and Kit.Detail.CLUB_QUIET, each the
/// first match in Kit's text (track_analysis.py:191-196).
const TEMPO_RANGE_PATTERN: &str = r"\n\s*TempoRange = \{ ([\d.]+), ([\d.]+) \}";
const PHRASE_BEATS_PATTERN: &str = r"\n\s*PhraseBeats = (\d+)";
const BAR_BEATS_PATTERN: &str = r"\n\s*BarBeats = (\d+)";
const CLUB_QUIET_PATTERN: &str = r"\n\s*CLUB_QUIET\s*=\s*([\d.]+)";
/// Kit.ClubLife.Tempo's and Kit.ClubLife.Cues' blocks (from the opener to the next line that closes a table at the
/// start of a line) and their entries (track_analysis.py:162-165, 198-199).
const TEMPO_OPENER: &str = "Kit.ClubLife.Tempo = {";
const CUES_OPENER: &str = "Kit.ClubLife.Cues = {";
const BLOCK_END: &str = "\n}";
const TEMPO_ENTRY_PATTERN: &str = r"\n\t(\w+) = ([\d.]+),";
const CUE_ENTRY_PATTERN: &str = r#"\n\t(\w+) = "([^"]*)""#;

/// TrackCodec's locals (track_analysis.py:214-217).
const ALPHABET_PATTERN: &str = r#"\nlocal ALPHABET = "([^"]+)""#;
const LEVEL_DIGITS_PATTERN: &str = r"\nlocal LEVEL_DIGITS = (\d+)";
const TIME_DIGITS_PATTERN: &str = r"\nlocal TIME_DIGITS = (\d+)";
const TIME_UNIT_PATTERN: &str = r"\nlocal TIME_UNIT = ([\de.-]+)";
/// A ShowNames table entry, `Field = "value"` (track_analysis.py:208), and where a table's block ends.
const NAME_PATTERN: &str = r#"(\w+) = "(\w+)""#;
const NAMES_END: &str = "ShowNames.";

/// Kit's values the analysis reads.
#[derive(Clone, Debug, PartialEq)]
pub struct KitValues {
    /// BPM: Kit.ClubLife.B2B.TempoRange's (low, high).
    pub tempo_range: (f64, f64),
    /// Kit.ClubLife.PhraseBeats.
    pub phrase_beats: usize,
    /// Kit.ClubLife.BarBeats.
    pub bar_beats: usize,
    /// Kit.Detail.CLUB_QUIET: the logger's last digit, so silence has a finite log.
    pub quiet: f64,
    /// Kit.ClubLife.Tempo: BPM by track key.
    pub tempo: BTreeMap<String, f64>,
    /// Kit.ClubLife.Cues: each track's cue map.
    pub cues: BTreeMap<String, String>,
}

impl KitValues {
    /// Reads them from the repo's Kit.
    pub fn load(repo: &Path) -> Result<Self> {
        let text = read(repo, KIT_PATH)?;
        let number = |s: &str| py::float(s).ok_or_else(|| Error(format!("{KIT_PATH}: {s} is not a number")));
        let count = |pattern: &str| -> Result<usize> {
            match capture(&text, pattern)?.parse::<usize>() {
                Ok(n) if n > 0 => Ok(n),
                _ => err(format!("{KIT_PATH}: {pattern:?} is not a positive whole number")),
            }
        };
        let range = captures(&text, TEMPO_RANGE_PATTERN)?;
        let (Some(lo), Some(hi)) = (range.first(), range.get(1)) else {
            return err(format!("{KIT_PATH}: TempoRange is not a pair"));
        };
        let mut tempo = BTreeMap::new();
        for (key, bpm) in entries(block(&text, TEMPO_OPENER)?, TEMPO_ENTRY_PATTERN)? {
            tempo.insert(key, number(&bpm)?);
        }
        Ok(Self {
            tempo_range: (number(lo)?, number(hi)?),
            phrase_beats: count(PHRASE_BEATS_PATTERN)?,
            bar_beats: count(BAR_BEATS_PATTERN)?,
            quiet: number(&capture(&text, CLUB_QUIET_PATTERN)?)?,
            tempo,
            cues: entries(block(&text, CUES_OPENER)?, CUE_ENTRY_PATTERN)?
                .into_iter()
                .collect(),
        })
    }
}

/// The text from `opener` to the next line that closes a table at the start of a line.
fn block<'a>(text: &'a str, opener: &str) -> Result<&'a str> {
    let Some(at) = text.find(opener) else {
        return err(format!("{KIT_PATH}: no {opener}"));
    };
    match text[at..].find(BLOCK_END) {
        Some(len) => Ok(&text[at..at + len]),
        None => err(format!("{KIT_PATH}: {opener} never closes")),
    }
}

/// Every (name, value) match of a two-group `pattern` in `text`, in order.
fn entries(text: &str, pattern: &str) -> Result<Vec<(String, String)>> {
    let re = Regex::new(pattern).map_err(|e| Error(e.to_string()))?;
    Ok(re
        .captures_iter(text)
        .map(|c| (c[1].to_owned(), c[2].to_owned()))
        .collect())
}

/// TrackCodec's alphabet and widths.
#[derive(Clone, Debug, PartialEq)]
pub struct Codec {
    pub alphabet: Vec<char>,
    pub level_digits: u32,
    pub time_digits: u32,
    /// s: one time digit's unit.
    pub time_unit: f64,
}

impl Codec {
    /// Reads them from TrackCodec.luau.
    pub fn load(repo: &Path) -> Result<Self> {
        let text = read(repo, CODEC_PATH)?;
        let alphabet = capture(&text, ALPHABET_PATTERN)?;
        let whole = |pattern: &str| -> Result<u32> {
            capture(&text, pattern)?
                .parse()
                .map_err(|e| Error(format!("{CODEC_PATH}: {e}")))
        };
        let unit = capture(&text, TIME_UNIT_PATTERN)?;
        let Some(time_unit) = py::float(&unit) else {
            return err(format!("{CODEC_PATH}: TIME_UNIT {unit} is not a number"));
        };
        Ok(Self {
            alphabet: alphabet.chars().collect(),
            level_digits: whole(LEVEL_DIGITS_PATTERN)?,
            time_digits: whole(TIME_DIGITS_PATTERN)?,
            time_unit,
        })
    }
}

/// The groups of `pattern`'s first match in `text`.
fn captures(text: &str, pattern: &str) -> Result<Vec<String>> {
    let re = Regex::new(pattern).map_err(|e| Error(e.to_string()))?;
    match re.captures(text) {
        Some(c) => Ok(c
            .iter()
            .skip(1)
            .map(|m| m.map_or(String::new(), |m| m.as_str().to_owned()))
            .collect()),
        None => err(format!("no match for {pattern:?}")),
    }
}

/// The first group of `pattern`'s first match in `text`.
fn capture(text: &str, pattern: &str) -> Result<String> {
    captures(text, pattern)?
        .into_iter()
        .next()
        .ok_or_else(|| Error(format!("no group in {pattern:?}")))
}

/// value -> PascalCase field of one of ShowNames' constant tables, in the order of each value's first entry (a later
/// entry with the same value replaces its field), from its `local TABLE: ... = { ... }` block.
pub fn names(repo: &Path, table: &str) -> Result<Vec<(String, String)>> {
    let text = read(repo, NAMES_PATH)?;
    let opener = format!("local {table}:");
    let Some(at) = text.find(&opener) else {
        return err(format!("{NAMES_PATH}: no {opener}"));
    };
    let Some(len) = text[at..].find(NAMES_END) else {
        return err(format!("{NAMES_PATH}: {table} has no {NAMES_END} after it"));
    };
    let re = Regex::new(NAME_PATTERN).map_err(|e| Error(e.to_string()))?;
    let mut out: Vec<(String, String)> = Vec::new();
    for c in re.captures_iter(&text[at..at + len]) {
        let (field, value) = (c[1].to_owned(), c[2].to_owned());
        match out.iter_mut().find(|(v, _)| *v == value) {
            Some(entry) => entry.1 = field,
            None => out.push((value, field)),
        }
    }
    Ok(out)
}

/// The field of `value` in a names table.
pub fn field<'a>(table: &'a [(String, String)], value: &str) -> Result<&'a str> {
    match table.iter().find(|(v, _)| v == value) {
        Some((_, f)) => Ok(f),
        None => err(format!("{NAMES_PATH} has no entry \"{value}\"")),
    }
}

/// Every show venue's track keys in VenueLists' order.
pub fn venue_keys(repo: &Path) -> Result<Vec<String>> {
    bundle::printed_keys(repo, &bundle::VENUE_KEYS)
}

/// The hall's Dj zone track keys.
pub fn hall_keys(repo: &Path) -> Result<Vec<String>> {
    bundle::printed_keys(repo, &bundle::HALL_KEYS)
}

fn read(repo: &Path, path: &str) -> Result<String> {
    fs::read_to_string(repo.join(path)).map_err(|e| Error(format!("cannot read {path}: {e}")))
}
