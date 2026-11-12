//! Each tower's name in square seal-script Hangul as stroke rectangles in a unit square, ported from
//! `studio/context/seoul_towerkit_glyphs.py` (brief 60 item 10 and its "The seals read left to right" answer): the
//! drawings are its `ART` ([`super::art`]), cut into bars by its `_cut`, its rectangles its `_rect`, its syllable boxes
//! its `_SYLLABLE_RUNS`.
//!
//! Units: the unit square, x right and y up, 0 to 1 each way, as the face reads from in front (a sign, not the
//! mirrored stamp). A stroke is one module wide; a letter's own gaps are at least one module, two jamo of a syllable
//! two apart, two syllables three apart (the Python's drawing rules), so every gap is at least a stroke at any scale.

use seoul_core::facts::tower_key::TowerKey;

use super::art::{GUST, INK, NEEDLE, SKY_GATE};

/// A rectangle in the unit square: `[x0, y0, x1, y1]`, x right and y up.
pub type Rect = [f64; 4];

/// A run of modules on a grid, row 0 the top (`seoul_towerkit_glyphs.Run`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Run {
    /// The top row.
    pub row: usize,
    /// The left column.
    pub col: usize,
    /// The rows it spans.
    pub rows: usize,
    /// The columns it spans.
    pub cols: usize,
}

const fn run(row: usize, col: usize, rows: usize, cols: usize) -> Run {
    Run { row, col, rows, cols }
}

/// 바람's and 바늘's syllable boxes in reading order (`seoul_towerkit_glyphs.py` line 152, `_SYLLABLE_RUNS`).
const TWO_COLUMNS: [Run; 2] = [run(0, 0, 21, 9), run(0, 12, 21, 9)];
/// 하늘문's syllable boxes in reading order: 하 and 늘 across the top, 문 centred below (line 152).
const SKY_GATE_SYLLABLES: [Run; 3] = [run(0, 0, 15, 15), run(0, 18, 15, 13), run(18, 8, 13, 15)];

/// The tower's name in Hangul (`seoul_towers_values.TOWERS`' Korean column, lines 71 to 75).
pub fn hangul(tower: TowerKey) -> &'static str {
    match tower {
        TowerKey::Needle => "바늘",
        TowerKey::Gust => "바람",
        TowerKey::SkyGate => "하늘문",
    }
}

/// The tower's name drawn on its grid, rows top first (`ART`).
pub fn art(tower: TowerKey) -> &'static [&'static str] {
    match tower {
        TowerKey::Needle => &NEEDLE,
        TowerKey::Gust => &GUST,
        TowerKey::SkyGate => &SKY_GATE,
    }
}

/// The name's grid side in modules: a stroke is `1 / modules` of the unit square (`modules`).
pub fn modules(tower: TowerKey) -> usize {
    art(tower).len()
}

/// The name's strokes as runs of modules, in cut order (`_cut`).
pub fn runs(tower: TowerKey) -> Vec<Run> {
    cut(art(tower))
}

/// The name's strokes in the unit square, in cut order (`strokes`).
pub fn strokes(tower: TowerKey) -> Vec<Rect> {
    let side = modules(tower);
    runs(tower).iter().map(|r| rect(side, r)).collect()
}

/// The name's syllables in reading order, each with the unit-square box its strokes lie in (`SYLLABLES`).
pub fn syllables(tower: TowerKey) -> Vec<(char, Rect)> {
    let boxes: &[Run] = match tower {
        TowerKey::Needle | TowerKey::Gust => &TWO_COLUMNS,
        TowerKey::SkyGate => &SKY_GATE_SYLLABLES,
    };
    let side = modules(tower);
    hangul(tower)
        .chars()
        .zip(boxes)
        .map(|(syl, r)| (syl, rect(side, r)))
        .collect()
}

/// A run on a grid of `side` modules as a unit-square rectangle, y up (`_rect`).
pub fn rect(side: usize, r: &Run) -> Rect {
    let s = side as f64;
    [
        r.col as f64 / s,
        (side - r.row - r.rows) as f64 / s,
        (r.col + r.cols) as f64 / s,
        (side - r.row) as f64 / s,
    ]
}

/// How many free modules run from `(r, c)`, down when `down` else across (`_run_length`).
fn run_length(free: &[Vec<bool>], r: usize, c: usize, down: bool) -> usize {
    let at = |k: usize| if down { (r + k, c) } else { (r, c + k) };
    let mut n = 0;
    while free
        .get(at(n).0)
        .and_then(|row| row.get(at(n).1))
        .copied()
        .unwrap_or(false)
    {
        n += 1;
    }
    n
}

/// The grid's ink as bars (`_cut`): repeatedly the longest straight run of modules not yet taken, ties to the top row,
/// then the left column, then across before down, so a crossing or a turn becomes bars that abut and never overlap.
fn cut(grid: &[&str]) -> Vec<Run> {
    let mut free: Vec<Vec<bool>> = grid.iter().map(|row| row.bytes().map(|b| b == INK).collect()).collect();
    let mut runs = Vec::new();
    loop {
        // (length, row, column, down), the Python's key (-length, row, column, down) at its minimum.
        let mut best: Option<(usize, usize, usize, bool)> = None;
        for (r, row) in free.iter().enumerate() {
            for (c, _) in row.iter().enumerate().filter(|(_, f)| **f) {
                for down in [false, true] {
                    let len = run_length(&free, r, c, down);
                    let better = best.is_none_or(|(bl, br, bc, bd)| {
                        (std::cmp::Reverse(len), r, c, down) < (std::cmp::Reverse(bl), br, bc, bd)
                    });
                    if better {
                        best = Some((len, r, c, down));
                    }
                }
            }
        }
        let Some((len, r, c, down)) = best else {
            return runs;
        };
        runs.push(if down { run(r, c, len, 1) } else { run(r, c, 1, len) });
        for k in 0..len {
            let (rr, cc) = if down { (r + k, c) } else { (r, c + k) };
            free[rr][cc] = false;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::super::art::BLANK;
    use super::*;

    #[test]
    fn every_grid_is_square_and_each_name_has_its_syllables() {
        for t in TowerKey::ALL {
            let side = modules(t);
            assert!(art(t).iter().all(|row| row.len() == side), "{}", hangul(t));
            let ink_or_blank = art(t)
                .iter()
                .flat_map(|row| row.bytes())
                .all(|b| b == INK || b == BLANK);
            assert!(ink_or_blank, "{}: only INK and BLANK (`_check_grid`)", hangul(t));
            assert_eq!(syllables(t).len(), hangul(t).chars().count(), "{}", hangul(t));
        }
    }

    #[test]
    fn a_turn_cuts_into_abutting_bars() {
        // An L: the stem down the left (longest, 3), then the foot's remainder across.
        let runs = cut(&["#..", "#..", "###"]);
        assert_eq!(runs, [run(0, 0, 3, 1), run(2, 1, 1, 2)]);
    }
}
