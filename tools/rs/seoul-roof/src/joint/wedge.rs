//! The lattice's oak wedges on a rib's run frames (`seoul_roof_ribs_wedge.py`'s geometry; the parts' rows, finishes
//! and flags are the rib node's):
//!
//! - A fill's wedge ([`fill_wedge`]): between a piece's square end and the face it stops at, its right angle along the
//!   end's lagging edge, one leg across the end (the rib's width, or its depth), the other the stop's fill along the
//!   rib, its thickness the end's other side.
//! - A station's caps ([`station_caps`]): where the gate reads the turn as straight on (on the pieces as written) both
//!   ends stand the mitre's mean back from the station. Else each end that would poke past the other's outer face
//!   draws back by its poke over the turn's sine (at least `COPLANAR_SET`), and a cap of the piece's section fills the
//!   length drawn back. An end with no room for its cap (a joint member's length, or its piece left under
//!   `COPLANAR_SET`) keeps its end, counted.
//! - A station's mitre ([`mitre`]): the turn's closers (`joint::mitre::closers`), shaped on the pieces at their full
//!   ends, the gate's points found on them as built with the turn's caps.
//!
//! "As written" is the caller's: `written` maps a box to the bar the plan holds, so the gate's points are found where
//! the gate will find them ([`written`] puts the row on the output lattice).

use geom::Vec3;
use serde::{Deserialize, Serialize};

use crate::joint::bar::Bar;
use crate::joint::corner::{caps, snaps};
use crate::joint::mitre::{Shape, closers};
use crate::joint::{JointRules, Result, Section, at, py_max};

/// A rib's frame at a station (the layout's `Frame`): its top centre at `s = 0`, its run, up and across, and the
/// chord's length to the next station.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct RunFrame {
    /// The top centre at `s = 0` (a station's point on S).
    pub o: Vec3,
    /// Along the chord.
    pub t: Vec3,
    /// Up.
    pub up: Vec3,
    /// `t x up`.
    pub b: Vec3,
    /// The chord's length to the next station.
    pub length: f64,
}

/// A piece of a rib: its frame and its extent along the frame's run.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Piece {
    /// The frame.
    pub f: RunFrame,
    /// Its low end along `t`.
    pub lo: f64,
    /// Its high end.
    pub hi: f64,
}

/// Where a piece end stops at a face and the fill closing the gap behind its last corners (the layout's `Stop`, its
/// geometry).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct FillStop {
    /// The stop along the run.
    pub s: f64,
    /// The fill's leg runs across the rib (its sides lag), else up its depth.
    pub across: bool,
    /// The lagging edge: a side's offset along `b`, or a depth under the top.
    pub far: f64,
    /// The fill's leg along the rib.
    pub fill: f64,
}

/// The fill wedge at `stop.s` on frame `f` (module doc), its right angle along the lagging edge `stop.far`, at the
/// piece's high (+X) end when `high`.
#[must_use]
pub fn fill_wedge(f: &RunFrame, sec: Section, stop: &FillStop, high: bool) -> Shape {
    let (edge, ey, leg, thick) = if stop.across {
        let edge = at(f.o, &[(f.t, stop.s), (f.b, stop.far), (f.up, -sec.h / 2.0)]);
        (edge, f.b * if stop.far > 0.0 { -1.0 } else { 1.0 }, sec.w, sec.h)
    } else {
        let edge = at(f.o, &[(f.t, stop.s), (f.up, -stop.far)]);
        (edge, f.up * if stop.far > 0.0 { 1.0 } else { -1.0 }, sec.h, sec.w)
    };
    let along = if high { f.t } else { f.t * -1.0 };
    Shape {
        c: at(edge, &[(ey, leg / 2.0), (along, stop.fill / 2.0)]),
        ex: ey.cross(along * -1.0),
        ey,
        size: [thick, stop.fill, leg],
    }
}

/// A piece's box as the rib writes it, or the same box over a stretch of its run (a cap).
#[must_use]
pub fn piece_shape(pc: &Piece, sec: Section) -> Shape {
    let f = &pc.f;
    Shape {
        c: at(f.o, &[(f.t, (pc.lo + pc.hi) / 2.0), (f.up, -sec.h / 2.0)]),
        ex: f.t,
        ey: f.up,
        size: [pc.hi - pc.lo, sec.w, sec.h],
    }
}

/// A piece's exact box (before the plan's lattice).
#[must_use]
pub fn piece_bar(pc: &Piece, sec: Section) -> Bar {
    piece_shape(pc, sec).bar()
}

/// A box as the plan holds it: its row on the output lattice, read back as the gate reads it ([`Bar::on_lattice`]).
pub fn written(s: &Shape) -> Result<Bar> {
    s.bar().on_lattice()
}

/// Whether both pieces stand and keep at least `COPLANAR_SET` (`_live`).
#[must_use]
pub fn live(p1: Option<&Piece>, p2: Option<&Piece>, rules: &JointRules) -> bool {
    match (p1, p2) {
        (Some(a), Some(b)) => {
            let least = if b.hi - b.lo < a.hi - a.lo {
                b.hi - b.lo
            } else {
                a.hi - a.lo
            };
            least >= rules.coplanar_set
        }
        _ => false,
    }
}

/// A turn's caps: the two pieces, an end drawn back where it would poke, the caps refilling them (boxes), and how many
/// poking ends had no room for one.
#[derive(Clone, Debug, PartialEq)]
pub struct Capped {
    /// The two pieces.
    pub pieces: (Option<Piece>, Option<Piece>),
    /// The caps.
    pub caps: Vec<Shape>,
    /// Poking ends with no room for a cap.
    pub no_room: usize,
}

/// Whether a cap `cut` long fits: under a joint member's length, and the piece keeps `COPLANAR_SET`.
fn room(pc: &Piece, cut: f64, sec: Section, rules: &JointRules) -> bool {
    cut < rules.joint_aspect * py_max(sec.w, sec.h) && pc.hi - pc.lo - cut >= rules.coplanar_set
}

/// Each end of the turn from `p1`'s high end to `p2`'s low end that would poke past the other's outer face (module
/// doc) drawn back, with its cap; the gate's reading taken on the pieces `written`.
pub fn station_caps<W>(
    p1: Option<Piece>,
    p2: Option<Piece>,
    sec: Section,
    rules: &JointRules,
    written: W,
) -> Result<Capped>
where
    W: Fn(&Shape) -> Result<Bar>,
{
    let (Some(a), Some(b)) = (p1, p2) else {
        return Ok(Capped {
            pieces: (p1, p2),
            caps: Vec::new(),
            no_room: 0,
        });
    };
    if !live(Some(&a), Some(&b), rules) {
        return Ok(Capped {
            pieces: (p1, p2),
            caps: Vec::new(),
            no_room: 0,
        });
    }
    let m = written(&piece_shape(&a, sec))?;
    let n = written(&piece_shape(&b, sec))?;
    if snaps(&m, &n, rules.tol) {
        let mean = (a.f.length - a.hi + b.lo) / 2.0;
        let pieces = (
            Some(Piece {
                hi: a.f.length - mean,
                ..a
            }),
            Some(Piece { lo: mean, ..b }),
        );
        return Ok(Capped {
            pieces,
            caps: Vec::new(),
            no_room: 0,
        });
    }
    let (cut1, cut2) = caps(&m, &n, rules.tol, rules.section)?;
    let mut pieces = [a, b];
    let mut out = Vec::new();
    let mut no_room = 0;
    for (k, cut) in [cut1, cut2].into_iter().enumerate() {
        if cut <= 0.0 {
            continue;
        }
        let cut = py_max(cut, rules.coplanar_set);
        let pc = pieces[k];
        if !room(&pc, cut, sec, rules) {
            no_room += 1;
            continue;
        }
        let high = k == 0;
        let stretch = if high {
            Piece { lo: pc.hi - cut, ..pc }
        } else {
            Piece { hi: pc.lo + cut, ..pc }
        };
        out.push(piece_shape(&stretch, sec));
        pieces[k] = if high {
            Piece { hi: pc.hi - cut, ..pc }
        } else {
            Piece { lo: pc.lo + cut, ..pc }
        };
    }
    let [a, b] = pieces;
    Ok(Capped {
        pieces: (Some(a), Some(b)),
        caps: out,
        no_room,
    })
}

/// The closers of the turn (module doc): shaped on the pieces at their `full` ends, the gate's points found on them as
/// `built` (after every station's caps) with the turn's caps `held`, each read `written`; `choose` picks each pad's
/// way (`joint::mitre::closers`). None when either piece is left out or under `COPLANAR_SET`.
pub fn mitre<W, F>(
    full: (Option<Piece>, Option<Piece>),
    built: (Option<Piece>, Option<Piece>),
    held: &[Shape],
    sec: Section,
    rules: &JointRules,
    written: W,
    choose: F,
) -> Result<Vec<Shape>>
where
    W: Fn(&Shape) -> Result<Bar>,
    F: FnMut(&[Shape], &[Shape]) -> Result<Option<usize>>,
{
    let (Some(p1), Some(p2), Some(b1), Some(b2)) = (full.0, full.1, built.0, built.1) else {
        return Ok(Vec::new());
    };
    if !live(Some(&p1), Some(&p2), rules) || !live(Some(&b1), Some(&b2), rules) {
        return Ok(Vec::new());
    }
    let mw = written(&piece_shape(&b1, sec))?;
    let nw = written(&piece_shape(&b2, sec))?;
    let held = held.iter().map(&written).collect::<Result<Vec<_>>>()?;
    closers(
        &piece_bar(&p1, sec),
        &piece_bar(&p2, sec),
        rules,
        Some((&mw, &nw)),
        &held,
        choose,
    )
}
