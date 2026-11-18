//! The Kit values the checks read: `_vitrine_report` (render_plan.py:4262) reads Kit's `CallDistance` from Kit's source
//! text, as the Python does through `studio/gates/kit_source.py`.

use std::path::Path;

use crate::num::{Float, Num};

/// Kit's source files, in `kit_source.py`'s `KIT_MODULES` order, relative to the repository's top.
const KIT_FILES: [&str; 2] = [
    "studio/build/Kit.luau",
    "studio/services/ReplicatedStorage/DalbitShared/KitPalette.luau",
];
/// The start of the line the Python's regex `^\tCallDistance = (-?[\d.]+),` matches.
const CALL_DISTANCE_LINE: &str = "\tCallDistance = ";

/// What the checks read of Kit.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Kit {
    /// `Kit.Lifts.CallDistance`: studs from a rider to a call panel's prompt, as a float.
    pub call_distance: Num,
}

impl Kit {
    /// Reads Kit's source files under `repo` (the repository's top).
    ///
    /// # Panics
    /// When a file can't be read or no line matches, as the Python's `kit_text()` and `re.search(...).group(1)`
    /// raise.
    #[must_use]
    pub fn read(repo: &Path) -> Kit {
        let text: String = KIT_FILES
            .iter()
            .map(|f| std::fs::read_to_string(repo.join(f)).unwrap_or_else(|e| panic!("{f}: {e}")))
            .collect();
        Kit::from_text(&text)
    }

    /// The values in Kit's text (the files concatenated): the first line the regex matches decides.
    ///
    /// # Panics
    /// When no line matches (`AttributeError` in the Python), or the matched text isn't a float.
    #[must_use]
    pub fn from_text(text: &str) -> Kit {
        let value = text
            .split('\n')
            .find_map(|line| {
                let rest = line.strip_prefix(CALL_DISTANCE_LINE)?;
                let end = rest
                    .find(|c: char| !(c.is_ascii_digit() || c == '.' || c == '-'))
                    .unwrap_or(rest.len());
                let (number, after) = rest.split_at(end);
                let numeric = !number.strip_prefix('-').unwrap_or(number).is_empty();
                (numeric && after.starts_with(',')).then_some(number)
            })
            .unwrap_or_else(|| panic!("AttributeError: no `CallDistance = N,` line in Kit's text"));
        let call_distance: f64 = value
            .parse()
            .unwrap_or_else(|e| panic!("ValueError: CallDistance {value:?}: {e}"));
        Kit {
            call_distance: Float(call_distance),
        }
    }

    /// Kit as the checkout this crate was built in holds it.
    ///
    /// # Panics
    /// As [`Kit::read`].
    #[must_use]
    pub fn of_this_checkout() -> Kit {
        Kit::read(&Path::new(env!("CARGO_MANIFEST_DIR")).join("../../.."))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_first_matching_line_decides() {
        let kit = Kit::from_text("Lifts = {\n\tCallDistance = 10,  -- note\n\tCallDistance = 3,\n}");
        assert_eq!(kit.call_distance.f().to_bits(), 10.0_f64.to_bits());
        assert!(!kit.call_distance.is_int());
    }

    #[test]
    fn a_line_with_other_text_after_the_number_is_not_a_match() {
        assert_eq!(
            Kit::from_text("\tCallDistance = 4 + 1,\n\tCallDistance = 2.5,").call_distance,
            2.5
        );
    }

    #[test]
    #[should_panic(expected = "CallDistance")]
    fn a_missing_line_is_a_panic() {
        let _ = Kit::from_text("local x = 1");
    }
}
