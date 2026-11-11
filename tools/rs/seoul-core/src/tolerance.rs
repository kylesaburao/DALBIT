//! The one tolerance table (arch-fable's proposal 1, adopted): each tolerance the Seoul checks and the compaction use,
//! under its Python name, read from its source. A Kit value comes through the kit crate (with its fingerprint); a plain
//! Python literal is a named constant here citing its file and line, and [`python_literal`] reads the Python file's
//! line by name so a test sees a drift. Below's 1e-3 and the Stadium and Roof engine's 0.01 are separate rows (the
//! director's ruling), as are the compaction's two 0.01s.

use cache::Fingerprint;
use kit::Kit;

use crate::error::{Result, SeoulError};

/// `JOIN_GAP` (`studio/context/seoul_rows_compact.py:55`): studs, the most two joined pieces' faces stand apart, or
/// overlap.
pub const JOIN_GAP: f64 = 0.01;
/// `HIDDEN_TOL` (`studio/context/seoul_rows_compact.py:56`): studs, how far a hidden row's corner may stand past its
/// container's face, and how near a face counts as on the container's surface.
pub const HIDDEN_TOL: f64 = 0.01;
/// `OVERLAP_TOL` (`studio/context/seoul_below_overlap.py:79`): Below's overlap engine; rows round to 3 decimals, so
/// touching faces aren't overlaps.
pub const OVERLAP_TOL: f64 = 1e-3;
/// The Kit path of `COPLANAR_TOL` (`seoul_stadium_checks.py:206`, `kit_detail("COPLANAR_TOL")`).
pub const COPLANAR_TOL_PATH: [&str; 2] = ["Detail", "COPLANAR_TOL"];

/// Where a tolerance's value comes from.
#[derive(Clone, Debug, PartialEq)]
pub enum ToleranceSource {
    /// A Kit value by path, with its fingerprint.
    Kit {
        /// The path (`["Detail", "COPLANAR_TOL"]`).
        path: Vec<String>,
        /// Its fingerprint.
        fingerprint: Fingerprint,
    },
    /// A Python literal, as a named constant here.
    Python {
        /// The file, under the repo.
        file: &'static str,
        /// The line it is on when this table was written.
        line: usize,
    },
}

/// One row of the table.
#[derive(Clone, Debug, PartialEq)]
pub struct Tolerance {
    /// The Python name.
    pub name: &'static str,
    /// The value, studs.
    pub value: f64,
    /// Where it comes from.
    pub source: ToleranceSource,
    /// What it decides.
    pub about: &'static str,
}

/// The table's names.
pub const COPLANAR_TOL: &str = "COPLANAR_TOL";
/// `PENETRATION_TOL = COPLANAR_TOL` (`studio/context/seoul_stadium_checks.py:208`): the Stadium and Roof overlap
/// engine's tolerance.
pub const PENETRATION_TOL: &str = "PENETRATION_TOL";
/// The Python files of the literals.
pub const ROWS_COMPACT_PY: &str = "studio/context/seoul_rows_compact.py";
/// Below's overlap module.
pub const BELOW_OVERLAP_PY: &str = "studio/context/seoul_below_overlap.py";
/// The line of `JOIN_GAP` in [`ROWS_COMPACT_PY`].
const JOIN_GAP_LINE: usize = 55;
/// The line of `HIDDEN_TOL`.
const HIDDEN_TOL_LINE: usize = 56;
/// The line of `OVERLAP_TOL` in [`BELOW_OVERLAP_PY`].
const OVERLAP_TOL_LINE: usize = 79;

/// The table, its Kit rows read from `kit`.
pub fn table(kit: &Kit) -> Result<Vec<Tolerance>> {
    let coplanar = kit.number(&COPLANAR_TOL_PATH)?;
    let kit_source = || -> Result<ToleranceSource> {
        Ok(ToleranceSource::Kit {
            path: COPLANAR_TOL_PATH.iter().map(|s| (*s).to_owned()).collect(),
            fingerprint: kit.fingerprint(&COPLANAR_TOL_PATH)?,
        })
    };
    Ok(vec![
        Tolerance {
            name: COPLANAR_TOL,
            value: coplanar,
            source: kit_source()?,
            about: "two faces this close in one plane are coplanar (Kit.Detail.COPLANAR_TOL = JOINT_TOL)",
        },
        Tolerance {
            name: PENETRATION_TOL,
            value: coplanar,
            source: kit_source()?,
            about: "the Stadium and Roof overlap engine: two solids overlapping deeper than this clash",
        },
        Tolerance {
            name: "OVERLAP_TOL",
            value: OVERLAP_TOL,
            source: ToleranceSource::Python {
                file: BELOW_OVERLAP_PY,
                line: OVERLAP_TOL_LINE,
            },
            about: "Below's overlap engine: an overlap deeper than this clashes",
        },
        Tolerance {
            name: "JOIN_GAP",
            value: JOIN_GAP,
            source: ToleranceSource::Python {
                file: ROWS_COMPACT_PY,
                line: JOIN_GAP_LINE,
            },
            about: "the compaction: the most two joined boxes' faces stand apart or overlap",
        },
        Tolerance {
            name: "HIDDEN_TOL",
            value: HIDDEN_TOL,
            source: ToleranceSource::Python {
                file: ROWS_COMPACT_PY,
                line: HIDDEN_TOL_LINE,
            },
            about: "the compaction: how far a hidden row may stand past its container",
        },
    ])
}

/// The value a Python file assigns to `name` on a top-level `NAME = <number>` line (its comment dropped).
pub fn python_literal(text: &str, name: &str) -> Result<f64> {
    let err = |reason: &str| SeoulError::Constant {
        name: name.to_owned(),
        reason: reason.to_owned(),
    };
    for line in text.lines() {
        let Some(rest) = line.strip_prefix(name) else {
            continue;
        };
        let Some(expr) = rest.trim_start().strip_prefix('=') else {
            continue;
        };
        let expr = expr.split_once('#').map_or(expr, |(e, _)| e).trim();
        return expr.parse().map_err(|_| err("isn't a plain number literal"));
    }
    Err(err("has no top-level assignment"))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_a_literal_by_name() {
        let text = "JOIN_GAP = 0.01      # studs\nJOIN_GAPS = 3\nHIDDEN_TOL = 1e-3\n";
        assert_eq!(python_literal(text, "JOIN_GAP").unwrap(), 0.01);
        assert_eq!(python_literal(text, "HIDDEN_TOL").unwrap(), 1e-3);
        assert!(python_literal(text, "NONE").is_err());
    }
}
