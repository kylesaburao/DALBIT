//! A rib's line and its pieces' frames (`seoul_roof_ribs_layout.py`'s records and frame helpers): the values a rib's
//! layout reads ([`RibRules`]), its line with the faces its ends meet ([`RibLine`]), a chord's frame on S
//! ([`frame_of`]), the centred frames of a run's pieces ([`centred`]), a station's draw-backs ([`bend_back`]), and the
//! parameter windows the span and the holes read ([`interval`], [`rib_side`]).

use geom::{Vec2, Vec3};
use seoul_core::consts::{PyDatum, PyValue, RoofDims};
use seoul_roofshell::{ShellData, ShellEval};

use crate::error::RoofError;
use crate::joint::turn::{TurnPiece, backs};
use crate::joint::wedge::RunFrame;
use crate::joint::{Section, at, py_max, py_min};
use crate::lattice::lines::Line;
use crate::ribs::face::Face;

/// The layout's Python file.
pub const LAYOUT_PY: &str = "studio/context/seoul_roof_ribs_layout.py";
/// A piece's chord sags at most this share of the deck boards' thickness under S (`seoul_roof_ribs_layout.py:75`).
pub const RIB_SAG_SHARE: f64 = 0.5;
/// Two pieces whose facing ends lie within this share of the rib's width meet at a station
/// (`seoul_roof_ribs_layout.py:81`).
pub const STATION_REACH_SHARE: f64 = 0.5;
/// Samples per line over a fill's top (`seoul_roof_ribs_layout.py:83`).
pub const TOP_STEPS: usize = 6;
/// A corner this share of a rib's depth under its piece's top plane lies on it (`seoul_roof_ribs_layout.py:84`).
pub const TOP_PLANE_SHARE: f64 = 1e-6;
/// A chord this share of the rib's width long is not split again for its rise (`seoul_roof_ribs_layout.py:85`).
pub const RISE_MIN_SHARE: f64 = 0.25;
/// Refinements of where a rib's section clears a spine it passes (`seoul_roof_ribs_layout.py:86`).
pub const SPINE_PASSES: usize = 3;
/// A corner line this close to parallel with a face never meets it (`seoul_roof_ribs_layout.py:90`).
pub const PARALLEL: f64 = 1e-9;

/// The datum rows of the layout's constants this package ports, for the drift test.
pub const DATUMS: &[PyDatum] = &[
    datum("RIB_SAG_SHARE", 75, PyValue::Float(RIB_SAG_SHARE)),
    datum("STATION_REACH_SHARE", 81, PyValue::Float(STATION_REACH_SHARE)),
    datum("TOP_STEPS", 83, PyValue::Int(TOP_STEPS as i64)),
    datum("TOP_PLANE_SHARE", 84, PyValue::Float(TOP_PLANE_SHARE)),
    datum("RISE_MIN_SHARE", 85, PyValue::Float(RISE_MIN_SHARE)),
    datum("SPINE_PASSES", 86, PyValue::Int(SPINE_PASSES as i64)),
    datum("PARALLEL", 90, PyValue::Float(PARALLEL)),
];

const fn datum(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: LAYOUT_PY,
        line,
        item: None,
        value,
    }
}

/// What a rib's frames read: its section, the sag, Kit.Detail's tolerances and the hub's clearance.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RibRules {
    /// `RIB_W` across, `RIB_H` deep.
    pub sec: Section,
    /// A chord's most sag under S (`DECK_T * RIB_SAG_SHARE`, the layout's `Sizes.sag`).
    pub sag: f64,
    /// Kit.Detail's `JOINT_TOL`.
    pub joint_tol: f64,
    /// Kit.Detail's `COPLANAR_SET`.
    pub coplanar_set: f64,
    /// `RIB_RISE = PEN_TOL / 2` (`seoul_roof_ribs_layout.py:97`; `PEN_TOL` is Kit.Detail's `COPLANAR_TOL`): a top
    /// stands at most this over S.
    pub rib_rise: f64,
    /// `HUB_CLEAR`: the crown hub's clearance round the root.
    pub hub_clear: f64,
    /// Past a run's end guess its corners still reach this far (`Builder.slack`: the rib's width plus its depth).
    pub slack: f64,
}

impl RibRules {
    /// The rules from Kit.Detail's `JOINT_TOL`, `COPLANAR_SET` and `COPLANAR_TOL` and the roof dims.
    #[must_use]
    pub fn new(joint_tol: f64, coplanar_set: f64, coplanar_tol: f64) -> Self {
        Self {
            sec: Section {
                w: RoofDims::RIB_W,
                h: RoofDims::RIB_H,
            },
            sag: RoofDims::DECK_T * RIB_SAG_SHARE,
            joint_tol,
            coplanar_set,
            rib_rise: coplanar_tol / 2.0,
            hub_clear: RoofDims::HUB_CLEAR,
            slack: RoofDims::RIB_W + RoofDims::RIB_H,
        }
    }

    /// A chord this long is not split again for its rise.
    #[must_use]
    pub fn least(&self) -> f64 {
        self.sec.w * RISE_MIN_SHARE
    }
}

/// A rib's line with the faces its ends meet (`RibLine`).
#[derive(Clone, Debug, PartialEq)]
pub struct RibLine {
    /// The lobe.
    pub lobe: usize,
    /// Its family (`FIRST` or `SECOND`).
    pub family: u32,
    /// Its place in its family's lines (from 0).
    pub pos: usize,
    /// The line.
    pub line: Line,
    /// Its plan direction, unit.
    pub d: Vec2,
    /// Its plan length.
    pub length: f64,
    /// The face its start meets.
    pub start: Face,
    /// The face its end meets.
    pub end: Face,
}

impl RibLine {
    /// The plan point at parameter `s` (`_xy`).
    #[must_use]
    pub fn xy(&self, s: f64) -> Vec2 {
        Vec2::new(self.line.a.x + self.d.x * s, self.line.a.y + self.d.y * s)
    }
}

/// The unit of `a` (`_unit`), an error for a zero vector.
pub fn unit(a: Vec3, what: &'static str) -> Result<Vec3, RoofError> {
    a.normalise().map_err(|_| RoofError::Rib(what))
}

/// The frame of the chord from plan `p0` to `p1` on S (`_frame`): its top centre at `p0`'s point, up S's normal at the
/// middle squared to the chord.
pub fn frame_of(sh: &ShellData, p0: Vec2, p1: Vec2) -> Result<RunFrame, RoofError> {
    let (a, b) = (sh.point(p0)?, sh.point(p1)?);
    let t = unit(b - a, "a chord's run")?;
    let n = sh.normal(Vec2::new((p0.x + p1.x) / 2.0, (p0.y + p1.y) / 2.0))?;
    let up = unit(at(n, &[(t, -n.dot(t))]), "a chord's up")?;
    Ok(RunFrame {
        o: a,
        t,
        up,
        b: t.cross(up),
        length: (b - a).length(),
    })
}

/// The frames of the chords between stations `ss` along `r`, centred ([`centred`]).
pub fn frames_along(sh: &ShellData, r: &RibLine, ss: &[f64], depth: f64) -> Result<Vec<RunFrame>, RoofError> {
    let raw = ss
        .windows(2)
        .map(|w| frame_of(sh, r.xy(w[0]), r.xy(w[1])))
        .collect::<Result<Vec<_>, _>>()?;
    centred(&raw, depth)
}

/// The pieces' frames with every station's centre lines meeting (`_centred`): each station's centre point is S's
/// point there, `depth / 2` under along the mean of its pieces' ups; each piece runs between its two centre points
/// keeping its own up, squared to its new run.
pub fn centred(frames: &[RunFrame], depth: f64) -> Result<Vec<RunFrame>, RoofError> {
    let (Some(first), Some(last)) = (frames.first(), frames.last()) else {
        return Ok(Vec::new());
    };
    let mut tops: Vec<Vec3> = frames.iter().map(|f| f.o).collect();
    tops.push(at(last.o, &[(last.t, last.length)]));
    let mut ups = vec![first.up];
    for w in frames.windows(2) {
        ups.push(unit(w[0].up + w[1].up, "a station's mean up")?);
    }
    ups.push(last.up);
    let cs: Vec<Vec3> = tops
        .iter()
        .zip(&ups)
        .map(|(q, n)| at(*q, &[(*n, -depth / 2.0)]))
        .collect();
    let mut out = Vec::with_capacity(frames.len());
    for (f, c) in frames.iter().zip(cs.windows(2)) {
        let t = unit(c[1] - c[0], "a centred run")?;
        let up = unit(at(f.up, &[(t, -f.up.dot(t))]), "a centred up")?;
        out.push(RunFrame {
            o: at(c[0], &[(up, depth / 2.0)]),
            t,
            up,
            b: t.cross(up),
            length: (c[1] - c[0]).length(),
        });
    }
    Ok(out)
}

/// A frame as a turn's piece: its run and its section axes (across, up).
#[must_use]
pub fn turn_piece(f: &RunFrame) -> TurnPiece {
    TurnPiece {
        t: f.t,
        axes: [f.b, f.up],
    }
}

/// How far each end draws back where piece `f1` meets `f2` at a station (`_bend_back`): through the gate's inner
/// corner, `JOINT_TOL` less each where the bend is too sharp to read as a station.
pub fn bend_back(f1: &RunFrame, f2: &RunFrame, rules: &RibRules) -> Result<(f64, f64), RoofError> {
    let (b1, b2) = backs(&turn_piece(f1), f1.length, &turn_piece(f2), f2.length, rules.sec)?;
    if b1 + b2 > rules.sec.w * STATION_REACH_SHARE {
        return Ok((b1 - rules.joint_tol, b2 - rules.joint_tol));
    }
    Ok((b1, b2))
}

/// The parameters `s` where `|g0 + s g1| <= lim` (`_interval`); an empty window as `(inf, -inf)`.
#[must_use]
pub fn interval(g0: f64, g1: f64, lim: f64) -> (f64, f64) {
    if g1.abs() < PARALLEL {
        return if g0.abs() <= lim {
            (f64::NEG_INFINITY, f64::INFINITY)
        } else {
            (f64::INFINITY, f64::NEG_INFINITY)
        };
    }
    let (a, b) = ((-lim - g0) / g1, (lim - g0) / g1);
    (py_min(a, b), py_max(a, b))
}

/// A section's four corner lines (`_offsets`): `(side, depth, offset)` with `half_w` either side and `y0`, `y1` under
/// the top.
#[must_use]
pub fn offsets(f: &RunFrame, half_w: f64, y0: f64, y1: f64) -> [(f64, f64, Vec3); 4] {
    let off = |v: f64, y: f64| (v, y, at(Vec3::ZERO, &[(f.b, v), (f.up, -y)]));
    [off(-half_w, y0), off(-half_w, y1), off(half_w, y0), off(half_w, y1)]
}

/// How far the rib's section reaches across a plan direction from its top centre line (`_rib_side`).
#[must_use]
pub fn rib_side(f: &RunFrame, sec: Section, across: Vec3) -> f64 {
    offsets(f, sec.w / 2.0, 0.0, sec.h)
        .iter()
        .map(|(_, _, off)| off.dot(across).abs())
        .fold(f64::NEG_INFINITY, py_max)
}
