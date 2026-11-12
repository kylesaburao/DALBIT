//! The hold's parity cases: a temp hold file (the harness points `MOONLIGHT_HOLD_FILE` at it for every case) holding a
//! picked suite, a suite picks reach, a suite nothing picks, and no suite, for both verdicts; and corrupt holds.

use super::cases::{Case, HoldFile};
use crate::consts::{KIT_ENTRY, KIT_SOURCE_FILE, RUN_LINE};

/// A suite `--files` of its own test file picks directly.
const PICKED: &str = "gates/tests/hold_test.py";
/// The test file that picks it.
const PICKED_FILE: &str = "studio/gates/tests/hold_test.py";
/// A suite many Kit readers reach: their closures read its script (studio/npc/tests/kit.luau).
const REACHED: &str = "npc/tests/kit.luau";
/// A suite that reaches it, by its own test file.
const REACHING_FILE: &str = "studio/club/tests/cues.luau";
/// A suite no small diff picks.
const UNPICKED: &str = "seoul_plan_check";
/// A file under studio/context/, which waits for the clear.
const CONTEXT_FILE: &str = "studio/context/district_plan.py";
/// A process script: the answer is its own tests and the smoke run, never the full suite.
const PROCESS_FILE: &str = "studio/gates/machine_lock.py";

/// A hold file's JSON holding `suites`.
fn hold_json(suites: &[&str], regen: &str) -> String {
    let names: Vec<String> = suites.iter().map(|s| format!("\"{s}\"")).collect();
    format!(
        "{{\"suites\": [{}], \"user\": \"parity\", \"where\": \"/scratch\", \"reason\": \"a parity case\", \
         \"since\": \"2026-11-11T00:00:00\", \"regen\": {regen}}}\n",
        names.join(", ")
    )
}

fn case(name: &str, args: &[&str], hold: HoldFile) -> Case {
    Case {
        hold: Some(hold),
        ..Case::plain(name, args)
    }
}

/// Every hold case.
pub fn hold_cases() -> Vec<Case> {
    let held = |suites: &[&str]| HoldFile::Text(hold_json(suites, "null"));
    let mut cases = vec![
        case("hold: a held pick", &["--files", PICKED_FILE], held(&[PICKED])),
        case("hold: a reaching pick", &["--files", REACHING_FILE], held(&[REACHED])),
        case(
            "hold: Kit readers reach the held suite (waits)",
            &["--files", KIT_ENTRY],
            held(&[REACHED]),
        ),
        case("hold: lands", &["--files", PICKED_FILE], held(&[UNPICKED])),
        case(
            "hold: waits on the full suite",
            &["--files", KIT_SOURCE_FILE],
            held(&[UNPICKED]),
        ),
        case(
            "hold: a process script lands on its smoke run",
            &["--files", PROCESS_FILE],
            held(&[UNPICKED]),
        ),
        case(
            "hold: waits on studio/context",
            &["--files", CONTEXT_FILE],
            held(&[UNPICKED]),
        ),
        case(
            "hold: no suites held, a process script",
            &["--files", PROCESS_FILE],
            held(&[]),
        ),
        case(
            "hold: a tag and the default base",
            &[],
            HoldFile::Text(hold_json(&[REACHED], "\"regen-1\"")),
        ),
        case("hold: a base ref", &["HEAD~5"], held(&[REACHED, UNPICKED])),
    ];
    let corrupt: [(&str, &str); 9] = [
        ("hold corrupt: truncated JSON", "{\"suites\": [\"a\""),
        ("hold corrupt: not JSON", RUN_LINE),
        ("hold corrupt: empty", ""),
        ("hold corrupt: not an object", "[\"a\"]"),
        ("hold corrupt: suites not a list", "{\"suites\": \"a\"}"),
        ("hold corrupt: a text key missing", "{\"suites\": [], \"user\": \"u\"}"),
        (
            "hold corrupt: regen missing",
            "{\"suites\": [], \"user\": \"u\", \"where\": \"w\", \"reason\": \"\", \"since\": \"s\"}",
        ),
        (
            "hold corrupt: regen empty",
            "{\"suites\": [], \"user\": \"u\", \"where\": \"w\", \"reason\": \"\", \"since\": \"s\", \"regen\": \"\"}",
        ),
        ("hold corrupt: extra data", "{} {}"),
    ];
    cases.extend(
        corrupt
            .iter()
            .map(|(name, text)| case(name, &["--files", PICKED_FILE], HoldFile::Text((*text).to_owned()))),
    );
    cases.push(case(
        "hold corrupt: a folder",
        &["--files", PICKED_FILE],
        HoldFile::Folder,
    ));
    cases
}
