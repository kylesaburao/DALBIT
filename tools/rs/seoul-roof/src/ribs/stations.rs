//! A run's stations along its rib (`seoul_roof_ribs_stations.py`; director decision 9 and design rules B6 and B7):
//!
//! - [`stations`]: the run's ends and every crossing it runs through, and between them the splits [`sag_split`] makes
//!   (the fewest even pieces within the sag, each split again where its chord stands more than `RIB_RISE` over S),
//!   then settled: a turn too slight for its pieces (one end's draw-back to the gate's inner corner would cut its
//!   piece back past `BACK_SHARE`) has its shorter piece's split stations moved or merged, by the Python's literal
//!   candidate rule (the far split dropped, else the turn's own, else the far split moved toward its next station in
//!   [`MOVE_STEPS`] steps), a change holding only while every chord it makes keeps the sag and `RIB_RISE` and the
//!   slight turns fall. The ends and crossings never move.
//! - [`past_end`]: the fixed two-step of rule B6: the stop on the end frame, then (the caller) the stations laid to
//!   it, when the end piece would run on past its station standing more than `RIB_RISE` over S.

use std::collections::BTreeSet;

use geom::Vec2;
use seoul_core::consts::{PyDatum, PyValue};
use seoul_roofshell::{ShellData, ShellEval};

use crate::error::RoofError;
use crate::joint::turn::{reach_backs, straight};
use crate::joint::wedge::RunFrame;
use crate::joint::{BACK_SHARE, at, div, py_max};
use crate::ribs::face::{Face, Placed, near};
use crate::ribs::follow::{rise_split, stands_over};
use crate::ribs::rib::{RibLine, RibRules, frames_along, turn_piece};
use crate::ribs::stop::{Stop, stop};

/// The module's Python file.
pub const STATIONS_PY: &str = "studio/context/seoul_roof_ribs_stations.py";
/// Tries moving a far split, evenly up to its next station (`seoul_roof_ribs_stations.py:37`).
pub const MOVE_STEPS: usize = 8;
/// Changes per run, a guard (`seoul_roof_ribs_stations.py:38`).
pub const MAX_SETTLE: usize = 64;
/// A station span splits into at most this many pieces, a guard (`seoul_roof_ribs_stations.py:39`).
pub const SAG_SPLIT_MAX: usize = 64;

/// The datum rows of the constants above, for the drift test.
pub const DATUMS: &[PyDatum] = &[
    datum("MOVE_STEPS", 37, MOVE_STEPS),
    datum("MAX_SETTLE", 38, MAX_SETTLE),
    datum("SAG_SPLIT_MAX", 39, SAG_SPLIT_MAX),
];

const fn datum(name: &'static str, line: usize, value: usize) -> PyDatum {
    PyDatum {
        name,
        file: STATIONS_PY,
        line,
        item: None,
        value: PyValue::Int(value as i64),
    }
}

/// A run along a rib line: its plan parameters and the faces its ends meet (`None`: a station shared with the next
/// run).
#[derive(Clone, Debug, PartialEq)]
pub struct Run {
    /// Its start.
    pub a: f64,
    /// Its end.
    pub b: f64,
    /// The face its start meets.
    pub start: Option<Face>,
    /// The face its end meets.
    pub end: Option<Face>,
    /// The crossings a first family rib runs through: (parameter, the second family rib's place in its lines).
    pub inner: Vec<(f64, usize)>,
}

/// S's height at a plan point, as the follow module reads it.
fn height(sh: &ShellData) -> impl Fn(Vec2) -> Result<f64, RoofError> + '_ {
    move |p| Ok(sh.height(p)?)
}

/// Whether the turn from `f1` to `f2` is a corner to the gate yet too slight for its pieces (`_slight`).
fn slight(f1: &RunFrame, f2: &RunFrame, rules: &RibRules) -> Result<bool, RoofError> {
    let (p1, p2) = (turn_piece(f1), turn_piece(f2));
    if straight(&p1, &p2, rules.sec, rules.joint_tol) {
        return Ok(false);
    }
    let Some((b1, b2)) = reach_backs(&p1, &p2, rules.sec)? else {
        return Ok(false);
    };
    let share = py_max(
        div(b1, f1.length, "a slight turn")?,
        div(b2, f2.length, "a slight turn")?,
    );
    Ok(share > BACK_SHARE)
}

/// How far S stands over the chord pq's middle (`_sag`).
fn sag(sh: &ShellData, p: Vec2, q: Vec2) -> Result<f64, RoofError> {
    let m = Vec2::new((p.x + q.x) / 2.0, (p.y + q.y) / 2.0);
    Ok(sh.height(m)? - (sh.height(p)? + sh.height(q)?) / 2.0)
}

/// `s0`, the stations between, `s1` (`_sag_split`, module doc).
pub fn sag_split(sh: &ShellData, r: &RibLine, s0: f64, s1: f64, rules: &RibRules) -> Result<Vec<f64>, RoofError> {
    let even = |n: usize| -> Vec<f64> { (0..=n).map(|k| s0 + (s1 - s0) * k as f64 / n as f64).collect() };
    let mut ss = even(SAG_SPLIT_MAX);
    for n in 1..=SAG_SPLIT_MAX {
        let cand = even(n);
        let mut ok = true;
        for w in cand.windows(2) {
            if sag(sh, r.xy(w[0]), r.xy(w[1]))? > rules.sag {
                ok = false;
                break;
            }
        }
        if ok {
            ss = cand;
            break;
        }
    }
    let h = height(sh);
    let xy = |s: f64| r.xy(s);
    let mut out = vec![ss[0]];
    for w in ss.windows(2) {
        out.extend(
            rise_split(&h, &xy, w[0], w[1], rules.least(), rules.rib_rise)?
                .into_iter()
                .skip(1),
        );
    }
    Ok(out)
}

/// Whether the chord a..b keeps the sag and `RIB_RISE` (`_chord_ok`).
fn chord_ok(sh: &ShellData, r: &RibLine, a: f64, b: f64, rules: &RibRules) -> Result<bool, RoofError> {
    if sag(sh, r.xy(a), r.xy(b))? > rules.sag {
        return Ok(false);
    }
    let xy = |s: f64| r.xy(s);
    Ok(rise_split(&height(sh), &xy, a, b, rules.least(), rules.rib_rise)?.len() == 2)
}

/// The slight turns among the frames.
fn count(frames: &[RunFrame], rules: &RibRules) -> Result<usize, RoofError> {
    let mut n = 0;
    for w in frames.windows(2) {
        if slight(&w[0], &w[1], rules)? {
            n += 1;
        }
    }
    Ok(n)
}

/// The first slight turn not skipped (`_first_slight`): the index of its first piece.
fn first_slight(frames: &[RunFrame], rules: &RibRules, skip: &BTreeSet<usize>) -> Result<Option<usize>, RoofError> {
    for (k, w) in frames.windows(2).enumerate() {
        if !skip.contains(&(k + 1)) && slight(&w[0], &w[1], rules)? {
            return Ok(Some(k));
        }
    }
    Ok(None)
}

/// `ss` without its `i`th station.
fn without(ss: &[f64], i: usize) -> Vec<f64> {
    ss.iter()
        .enumerate()
        .filter(|&(j, _)| j != i)
        .map(|(_, &s)| s)
        .collect()
}

/// The candidate station lists settling the turn at `ss[k + 1]` (`_tries`, the module doc's order).
fn tries(ss: &[f64], k: usize, frames: &[RunFrame], fixed: &BTreeSet<usize>) -> Result<Vec<Vec<f64>>, RoofError> {
    let turn = k + 1;
    let far = if frames[k].length <= frames[k + 1].length {
        k
    } else {
        k + 2
    };
    let mut out = Vec::new();
    if !fixed.contains(&far) {
        out.push(without(ss, far));
    }
    if !fixed.contains(&turn) {
        out.push(without(ss, turn));
    }
    if !fixed.contains(&far) {
        let next = if far < turn { far.checked_sub(1) } else { Some(far + 1) };
        let next = next
            .and_then(|i| ss.get(i))
            .ok_or(RoofError::Rib("a settle's far split has no next station"))?;
        for step in 1..MOVE_STEPS {
            let mut moved = ss.to_vec();
            moved[far] = ss[far] + (next - ss[far]) * step as f64 / MOVE_STEPS as f64;
            out.push(moved);
        }
    }
    Ok(out)
}

/// The chords in `new` that `old` lacks (`_changed`).
fn changed(old: &[f64], new: &[f64]) -> Vec<(f64, f64)> {
    let have: Vec<(f64, f64)> = old.windows(2).map(|w| (w[0], w[1])).collect();
    new.windows(2)
        .map(|w| (w[0], w[1]))
        .filter(|c| !have.contains(c))
        .collect()
}

/// The settle (`_settle`, module doc): at most [`MAX_SETTLE`] changes, the stations `fixed` never moved.
fn settle(sh: &ShellData, r: &RibLine, ss: Vec<f64>, fixed: &[f64], rules: &RibRules) -> Result<Vec<f64>, RoofError> {
    let mut ss = ss;
    let mut skip = BTreeSet::new();
    for _ in 0..MAX_SETTLE {
        let frames = frames_along(sh, r, &ss, rules.sec.h)?;
        let Some(k) = first_slight(&frames, rules, &skip)? else {
            return Ok(ss);
        };
        let held: BTreeSet<usize> = (0..ss.len()).filter(|&i| fixed.contains(&ss[i])).collect();
        let mut settled = false;
        for new in tries(&ss, k, &frames, &held)? {
            let mut ok = true;
            for (a, b) in changed(&ss, &new) {
                if !chord_ok(sh, r, a, b, rules)? {
                    ok = false;
                    break;
                }
            }
            if !ok {
                continue;
            }
            if count(&frames_along(sh, r, &new, rules.sec.h)?, rules)? >= count(&frames, rules)? {
                continue;
            }
            ss = new;
            settled = true;
            break;
        }
        if !settled {
            skip.insert(k + 1);
        }
    }
    Ok(ss)
}

/// A run's stations along its line, and each crossing's: (the second family rib's place, its index in the stations).
pub type Stations = (Vec<f64>, Vec<(usize, usize)>);

/// The run's stations and each crossing's station: (the second family rib's place, its index in the stations)
/// (`stations`, module doc).
pub fn stations(sh: &ShellData, r: &RibLine, run: &Run, rules: &RibRules) -> Result<Stations, RoofError> {
    let mut inner: Vec<(f64, usize)> = run
        .inner
        .iter()
        .copied()
        .filter(|&(s, _)| run.a < s && s < run.b)
        .collect();
    inner.sort_by(|x, y| x.0.total_cmp(&y.0).then(x.1.cmp(&y.1)));
    let mut fixed = vec![run.a];
    fixed.extend(inner.iter().map(|&(s, _)| s));
    fixed.push(run.b);
    let mut ss = vec![fixed[0]];
    for w in fixed.windows(2) {
        let split = sag_split(sh, r, w[0], w[1], rules)?;
        ss.extend(split.iter().skip(1).take(split.len().saturating_sub(2)));
        ss.push(w[1]);
    }
    let ss = settle(sh, r, ss, &fixed, rules)?;
    let mut at_ = Vec::with_capacity(inner.len());
    for &(s, j) in &inner {
        let i = ss
            .iter()
            .position(|&x| x == s)
            .ok_or(RoofError::Rib("a crossing lost its station"))?;
        at_.push((j, i));
    }
    Ok((ss, at_))
}

/// The draw-back of the fill at a stop (`Builder.fill`'s), from the end frame, the stop and the end.
pub type Back<'a> = dyn Fn(&RunFrame, &Stop, bool) -> Result<f64, RoofError> + 'a;

/// The run with an end moved out to where its end piece stops, when the piece would run on past the end's station
/// standing more than `RIB_RISE` over S out to where it ends (its stop less its fill's draw-back); `None` when neither
/// end moves (`past_end`).
pub fn past_end(
    sh: &ShellData,
    rules: &RibRules,
    placed: &[Placed],
    run: &Run,
    (ss, frames): (&[f64], &[RunFrame]),
    back: &Back<'_>,
) -> Result<Option<Run>, RoofError> {
    let mut moved = run.clone();
    let mut any = false;
    let last = frames
        .len()
        .checked_sub(1)
        .ok_or(RoofError::Rib("a run with no pieces"))?;
    for (high, end, k) in [(false, &run.start, 0), (true, &run.end, last)] {
        let Some(face) = end else { continue };
        let f = &frames[k];
        let tip = if high { f.length } else { 0.0 };
        let p = at(f.o, &[(f.t, tip)]);
        let solids = near(placed, p.plan(), f.length + rules.slack);
        let (got, _) = stop(f, rules, face, &solids, high, f.length - tip);
        let Some(got) = got else { continue };
        let drawn = if got.fill > rules.coplanar_set {
            back(f, &got, high)?
        } else {
            0.0
        };
        let cut = if high { got.s - drawn } else { got.s + drawn };
        if if high { cut <= tip } else { cut >= tip } {
            continue;
        }
        if stands_over(&height(sh), f.o, f.t, (tip, cut), rules.rib_rise)? {
            let at_s = ss[k] + got.s * (ss[k + 1] - ss[k]) / f.length;
            if high {
                moved.b = at_s;
            } else {
                moved.a = at_s;
            }
            any = true;
        }
    }
    Ok(any.then_some(moved))
}
