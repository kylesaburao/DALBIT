//! Laying one run of a rib (`Builder.run` up to its pieces' ends, `end_at` and `fill`'s draw-back in
//! `seoul_roof_ribs_layout.py`): its stations, its centred frames, the past_end two-step (design rule B6: the stop on
//! the end frame, then the stations laid to it, once), each station's draw-backs, each end's stop at its face and the
//! run's built plan range. The pieces' caps, fills and mitres are the rib parts' (package P14): a cap never moves a
//! run's outer end, so the range stands without them.

use geom::Vec3;
use seoul_roofshell::{ShellData, ShellEval};
use serde::{Deserialize, Serialize};

use crate::error::RoofError;
use crate::joint::at;
use crate::joint::wedge::{Piece, RunFrame};
use crate::lattice::crossings::RibSpan;
use crate::lattice::lines::LobeLines;
use crate::ribs::face::{Face, FaceKind, PlaneSolid, near};
use crate::ribs::follow::{Turn, pitch_down_at};
use crate::ribs::members::Members;
use crate::ribs::rib::{RibLine, RibRules, TOP_PLANE_SHARE, TOP_STEPS, bend_back, frames_along};
use crate::ribs::stations::{Back, Run, past_end, stations};
use crate::ribs::stop::{Stop, stop};

/// A face's kind and key, as a run's end records it.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct FaceRef {
    /// What the face is.
    pub kind: FaceKind,
    /// Its member's index, or for a rib's side its first family rib's place in its family's lines.
    pub key: usize,
}

impl FaceRef {
    /// The face's kind and key.
    #[must_use]
    pub fn of(face: &Face) -> Self {
        Self {
            kind: face.kind,
            key: face.key,
        }
    }
}

/// Where a run's end piece stops at its face.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct EndStop {
    /// The piece it cuts (its place in the run).
    pub piece: usize,
    /// The stop.
    pub stop: Stop,
    /// Whether it landed on a solid, not only the face's planes.
    pub landed: bool,
    /// How far the piece's end draws back off its fill's turn.
    pub back: f64,
    /// The piece's end along its run.
    pub cut: f64,
}

/// One laid run of a rib.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RunFrames {
    /// Its start along the rib's line.
    pub a: f64,
    /// Its end.
    pub b: f64,
    /// The face its start meets.
    pub start: Option<FaceRef>,
    /// The face its end meets.
    pub end: Option<FaceRef>,
    /// The run as first guessed, when past_end moved an end out to its stop.
    pub moved_from: Option<RibSpan>,
    /// Its stations along the line.
    pub stations: Vec<f64>,
    /// Each crossing it runs through: (the second family rib's place in its lines, its station's index).
    pub crossings: Vec<(usize, usize)>,
    /// Its pieces' centred frames.
    pub frames: Vec<RunFrame>,
    /// Each inner station's draw-backs: the piece before's, the piece after's.
    pub backs: Vec<(f64, f64)>,
    /// Its start's and end's stops at their faces.
    pub stops: [Option<EndStop>; 2],
    /// The faces its start and end meet, which the rib's parts stop at again on the solids they land on.
    pub faces: [Option<Face>; 2],
    /// Its built plan range along the line, when a piece stands.
    pub extent: Option<(f64, f64)>,
}

impl RunFrames {
    /// Its pieces: each one's stations along the line and its frame.
    #[must_use]
    pub fn pieces(&self) -> Vec<(f64, f64, RunFrame)> {
        self.stations
            .windows(2)
            .zip(&self.frames)
            .map(|(w, f)| (w[0], w[1], *f))
            .collect()
    }
}

/// The full face's corners then the bottom edge's, as signs on the wedge's local X, Y and Z (`seoul_rows.corners`).
const WEDGE_CORNERS: [[f64; 3]; 6] = [
    [-1.0, -1.0, 1.0],
    [-1.0, 1.0, 1.0],
    [1.0, -1.0, 1.0],
    [1.0, 1.0, 1.0],
    [-1.0, -1.0, -1.0],
    [1.0, -1.0, -1.0],
];

/// The fill wedge's corners on the piece's top plane (`_top_points`' corners), each as its point and its reach along
/// the fill from the piece's end. `fill_wedge` lays the wedge's local Z against the run (`ex x ey = -along`), so a
/// corner on its full face lies at the end and one on its bottom edge a fill's leg past it; its X and Y run along the
/// rib's up and across: the corners are found in the piece's frame, exactly, then placed.
fn top_corners(f: &RunFrame, rules: &RibRules, stop: &Stop, high: bool) -> Vec<(Vec3, f64)> {
    let (w, h) = (rules.sec.w, rules.sec.h);
    let sigma = if high { 1.0 } else { -1.0 };
    let mut out = Vec::new();
    for [sx, sy, sz] in WEDGE_CORNERS {
        let reach = if sz > 0.0 { 0.0 } else { stop.fill };
        let (across, depth) = if stop.across {
            let side = if stop.far > 0.0 { -1.0 } else { 1.0 };
            (
                stop.far + side * w / 2.0 + sy * side * w / 2.0,
                -h / 2.0 - sx * side * sigma * h / 2.0,
            )
        } else {
            let side = if stop.far > 0.0 { 1.0 } else { -1.0 };
            (
                sx * side * sigma * w / 2.0,
                -stop.far + side * h / 2.0 + sy * side * h / 2.0,
            )
        };
        if depth >= -h * TOP_PLANE_SHARE {
            out.push((
                at(f.o, &[(f.t, stop.s + sigma * reach), (f.b, across), (f.up, depth)]),
                reach,
            ));
        }
    }
    out
}

/// The draw-back of the fill wedge at `stop` on frame `f` (`Builder.fill`): the wedge turns tip down until its top
/// stands at most `RIB_RISE` over S, and the piece's end draws back with it.
pub fn fill_back(sh: &ShellData, rules: &RibRules, f: &RunFrame, stop: &Stop, high: bool) -> Result<f64, RoofError> {
    Ok(fill_turn(sh, rules, f, stop, high)?.map_or(0.0, |t| t.back()))
}

/// The fill wedge's turn at `stop` on frame `f` ([`fill_back`]'s): `None` when its top already stands at most
/// `RIB_RISE` over S.
pub fn fill_turn(
    sh: &ShellData,
    rules: &RibRules,
    f: &RunFrame,
    stop: &Stop,
    high: bool,
) -> Result<Option<Turn>, RoofError> {
    let h = rules.sec.h;
    let along = if high { f.t } else { f.t * -1.0 };
    let pivot = at(f.o, &[(f.t, stop.s), (f.up, -h)]);
    let tops = top_corners(f, rules, stop, high);
    let mut points = Vec::new();
    for (i, &(a, ra)) in tops.iter().enumerate() {
        for &(b, rb) in &tops[i + 1..] {
            for k in 0..=TOP_STEPS {
                let share = k as f64 / TOP_STEPS as f64;
                points.push((at(a, &[(b - a, share)]), ra + (rb - ra) * share));
            }
        }
    }
    let height = |p| Ok(sh.height(p)?);
    let angle = pitch_down_at(&height, &points, pivot, along, f.up, rules.rib_rise)?;
    if angle <= 0.0 {
        return Ok(None);
    }
    Ok(Some(Turn {
        pivot,
        along,
        up: f.up,
        angle,
        depth: h,
    }))
}

/// Cuts a run's end at a face (`end_at`) on the members' stand-ins ([`cut_end`]).
fn end_at(
    c: &LobeCtx<'_>,
    pieces: &mut [Option<Piece>],
    face: &Face,
    high: bool,
) -> Result<Option<EndStop>, RoofError> {
    let near = |x: Vec3, radius: f64| near(&c.members.placed, x.plan(), radius).into_iter().cloned().collect();
    let back = |f: &RunFrame, s: &Stop, high: bool| (c.back)(c.sh, c.rules, f, s, high);
    cut_end(c.rules, &back, pieces, face, high, &near)
}

/// The solids an end's corners may land on besides its face's: those reaching within a radius of the end's top
/// centre.
pub type NearFn<'a> = dyn Fn(Vec3, f64) -> Vec<PlaneSolid> + 'a;

/// Cuts a run's end at a face (`end_at`): the end piece (or, when the face lies past it, the next one in) stops at its
/// first corner's contact on the face or a solid `near` gives, less its fill's draw-back (`back`, which the caller
/// makes 0 for a fill it doesn't lay); a piece left under `COPLANAR_SET` is dropped.
pub fn cut_end(
    rules: &RibRules,
    back: &Back<'_>,
    pieces: &mut [Option<Piece>],
    face: &Face,
    high: bool,
    near: &NearFn<'_>,
) -> Result<Option<EndStop>, RoofError> {
    let order: Vec<usize> = if high {
        (0..pieces.len()).rev().collect()
    } else {
        (0..pieces.len()).collect()
    };
    for k in order {
        let Some(pc) = pieces[k] else { continue };
        let end = at(pc.f.o, &[(pc.f.t, if high { pc.hi } else { pc.lo })]);
        let solids = near(end, pc.f.length + rules.slack);
        let solids: Vec<&PlaneSolid> = solids.iter().collect();
        let (got, landed) = stop(&pc.f, rules, face, &solids, high, if high { pc.lo } else { pc.hi });
        let Some(got) = got else { return Ok(None) };
        let back = if got.fill > rules.coplanar_set {
            back(&pc.f, &got, high)?
        } else {
            0.0
        };
        let cut = if high { got.s - back } else { got.s + back };
        let short = if high {
            cut <= pc.lo + rules.coplanar_set
        } else {
            cut >= pc.hi - rules.coplanar_set
        };
        if short {
            pieces[k] = None;
            continue;
        }
        pieces[k] = Some(if high {
            Piece { hi: cut, ..pc }
        } else {
            Piece { lo: cut, ..pc }
        });
        return Ok(Some(EndStop {
            piece: k,
            stop: got,
            landed,
            back,
            cut,
        }));
    }
    Ok(None)
}

/// What laying a rib reads: the shell, the rules, the members, the lobe's lines and the fill's draw-back rule
/// ([`fill_back`]; a test may pass another).
#[derive(Clone, Copy)]
pub struct LobeCtx<'a> {
    /// The shell.
    pub sh: &'a ShellData,
    /// The rules.
    pub rules: &'a RibRules,
    /// The members.
    pub members: &'a Members,
    /// The lobe's lines.
    pub lines: &'a LobeLines,
    /// A fill's draw-back at a stop.
    pub back: BackFn,
}

/// A fill's draw-back at a stop on a frame, at the piece's high end or its low.
pub type BackFn = fn(&ShellData, &RibRules, &RunFrame, &Stop, bool) -> Result<f64, RoofError>;

/// Lays run `run` of rib `r` (module doc).
pub fn lay_run(c: &LobeCtx<'_>, r: &RibLine, run: &Run) -> Result<RunFrames, RoofError> {
    let (ss, crossings) = stations(c.sh, r, run, c.rules)?;
    let frames = frames_along(c.sh, r, &ss, c.rules.sec.h)?;
    let back = |f: &RunFrame, s: &Stop, high: bool| (c.back)(c.sh, c.rules, f, s, high);
    if let Some(moved) = past_end(c.sh, c.rules, &c.members.placed, run, (&ss, &frames), &back)? {
        let (ss, crossings) = stations(c.sh, r, &moved, c.rules)?;
        let frames = frames_along(c.sh, r, &ss, c.rules.sec.h)?;
        let mut laid = finish(c, &moved, ss, crossings, frames)?;
        laid.moved_from = Some(RibSpan { s0: run.a, s1: run.b });
        return Ok(laid);
    }
    finish(c, run, ss, crossings, frames)
}

/// The pieces' draw-backs, the ends' stops and the built range of a run's stations and frames.
fn finish(
    c: &LobeCtx<'_>,
    run: &Run,
    ss: Vec<f64>,
    crossings: Vec<(usize, usize)>,
    frames: Vec<RunFrame>,
) -> Result<RunFrames, RoofError> {
    let mut pieces: Vec<Option<Piece>> = frames
        .iter()
        .map(|f| {
            Some(Piece {
                f: *f,
                lo: 0.0,
                hi: f.length,
            })
        })
        .collect();
    let mut backs = Vec::with_capacity(frames.len().saturating_sub(1));
    for (k, w) in frames.windows(2).enumerate() {
        let (b0, b1) = bend_back(&w[0], &w[1], c.rules)?;
        if let Some(p) = pieces[k].as_mut() {
            p.hi -= b0;
        }
        if let Some(p) = pieces[k + 1].as_mut() {
            p.lo = b1;
        }
        backs.push((b0, b1));
    }
    let mut stops = [None, None];
    for (i, (high, face)) in [(false, &run.start), (true, &run.end)].into_iter().enumerate() {
        if let Some(face) = face {
            stops[i] = end_at(c, &mut pieces, face, high)?;
        }
    }
    let live: Vec<(usize, Piece)> = pieces
        .iter()
        .enumerate()
        .filter_map(|(k, p)| p.map(|p| (k, p)))
        .collect();
    let extent = match (live.first(), live.last()) {
        (Some(&(k0, p0)), Some(&(k1, p1))) => Some((
            ss[k0] + p0.lo * (ss[k0 + 1] - ss[k0]) / p0.f.length,
            ss[k1] + p1.hi * (ss[k1 + 1] - ss[k1]) / p1.f.length,
        )),
        _ => None,
    };
    Ok(RunFrames {
        a: run.a,
        b: run.b,
        start: run.start.as_ref().map(FaceRef::of),
        end: run.end.as_ref().map(FaceRef::of),
        moved_from: None,
        stations: ss,
        crossings,
        frames,
        backs,
        stops,
        faces: [run.start.clone(), run.end.clone()],
        extent,
    })
}
