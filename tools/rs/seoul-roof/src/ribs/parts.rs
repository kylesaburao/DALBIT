//! The rib parts (package P14): `roof.rib.l<k>.f<fam>.<idx:03>` (rows `house.roof.rib.<k>.<fam>.<idx:03d>`, keep-outs
//! `lattice`), placed in decision 8's reservation order: the members' `structure`, the `hub` and the `node` plates
//! through its tiles, then the `lattice` parts of the lower-index ribs of its family it touches and, for a second
//! family rib, of the first family ribs it lands on.
//!
//! Each of its runs ([`rib_parts`]) is laid on its frames (`ribs::pieces`): its ends stop again on what they land on
//! (decision 7: a member's end on the members' real solids, a second family end on the first family rib's built
//! parts, never the frames' stand-ins or planes; an end draws back for its fill only when the keep-outs lay that
//! fill), then its fills, caps, mitres and pads; each part is placed against the keep-outs in that fixed order, never
//! in rounds (`ribs::reserve`, design row B1), an end's fill tried first for its piece's draw-back.

use geom::Vec3;
use graph::{BuildInputs, Node, NodeId};
use keepout::{KeepOut, KeepOutClass, KeepOutSource};
use seoul_core::rows::Shape as RowShape;
use seoul_roofshell::ShellData;
use serde::{Deserialize, Serialize};

use crate::element::ElementOut;
use crate::error::RoofError;
use crate::names::ids;
use crate::names::keepout::{HUB, LATTICE, NODE, STRUCTURE, class};
use crate::names::kinds::{Layer, RIB};
use crate::names::rows::family::FIRST;
use crate::names::rows::rib_id as rib_source;
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::shell_id;
use crate::ribs::RibKey;
use crate::ribs::emit::{LatticeRows, Look, keep_outs};
use crate::ribs::face::{Face, FaceKind, PlaneSolid, box_solid};
use crate::ribs::frames::{RibFrames, ribframes_id};
use crate::ribs::lay::{NearFn, RunFrames};
use crate::ribs::pieces::{LatticePart, PadRule, PartCounts, PartCtx, backed, cut_ends, lay_parts};
use crate::ribs::reads::{kit_sources, near_planes, planes_of, read, registry, rules_from};
use crate::ribs::reserve::{PlaceCounts, Placed, Reserve};

/// A rib node's place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RibSpec {
    /// The rib.
    pub rib: RibKey,
    /// The keep-out tiles its region touches (`structure`, `hub`, `node`).
    pub tiles: Vec<NodeId>,
    /// Lower-index ribs of its family it touches.
    pub touching: Vec<u32>,
    /// For a SECOND rib, the FIRST ribs it lands on.
    pub landed: Vec<u32>,
}

/// One built piece: its stations along the rib's line and its place in the rib's parts (`rib_parts`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct BuiltPiece {
    /// The station it starts at.
    pub s0: f64,
    /// The station it ends at.
    pub s1: f64,
    /// Its place in [`RibOut::parts`].
    pub part: usize,
    /// Its run.
    pub run: usize,
    /// Its place in its run.
    pub k: usize,
}

/// How one run end stopped in the parts stage: its run, which end, its face's kind, whether it landed on a solid,
/// and how far its cut moved from the frames' (when it cut the same piece).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct EndLanded {
    /// Its run.
    pub run: usize,
    /// The run's high end.
    pub high: bool,
    /// What its face is.
    pub kind: FaceKind,
    /// Whether it landed on a solid, not only its face's planes.
    pub landed: bool,
    /// Its cut less the frames' cut of the same piece.
    pub moved: Option<f64>,
    /// What placing did to its fill, when it has one.
    pub fill: Option<Fate>,
}

/// What placing a part against the keep-outs did to it.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum Fate {
    /// Laid whole.
    Whole,
    /// Laid shorter.
    Cut,
    /// Not laid.
    Out,
}

/// What laying a rib counted.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct RibCounts {
    /// Laying the parts.
    pub laid: PartCounts,
    /// Placing them against the keep-outs.
    pub placed: PlaceCounts,
}

impl RibCounts {
    /// The sums of two counts.
    #[must_use]
    pub fn plus(self, o: Self) -> Self {
        Self {
            laid: self.laid.plus(o.laid),
            placed: self.placed.plus(o.placed),
        }
    }
}

/// A rib's built parts (node `roof.rib.<key>`'s facts): its parts as laid (the rows hold them on the output lattice;
/// the pieces' and caps' tops are the deck's cover, and the fills', caps' and pads' tops over S what the deck and skin
/// clear), its pieces' stations, its built plan range along its line and its counts.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RibOut {
    /// The rib.
    pub rib: RibKey,
    /// Its place in its family's lines.
    pub pos: usize,
    /// Its parts, run by run, each run's in `emit`'s order.
    pub parts: Vec<LatticePart>,
    /// Its pieces.
    pub pieces: Vec<BuiltPiece>,
    /// How its runs' ends stopped.
    pub ends: Vec<EndLanded>,
    /// Its built plan range along its line (`rib_extent`), from its runs' pieces as laid, before placing cuts them
    /// against the keep-outs (an end's draw-back already follows its fill's placing).
    pub extent: Option<(f64, f64)>,
    /// What laying it counted.
    pub counts: RibCounts,
}

/// The planes of a laid part as a rib end lands on it (`_box_solid`: a box's top and bottom left out; a wedge's every
/// face).
pub fn part_planes(p: &LatticePart) -> Result<PlaneSolid, RoofError> {
    if p.kind.wedge() {
        planes_of(&p.shape.wedge_solid()?)
    } else {
        Ok(box_solid(&p.shape))
    }
}

/// A built part an end may land on: its first family rib's place in its family's lines (a rib face's key), its
/// centre, its reach from it (half its box's diagonal) and its planes (`Placed`).
#[derive(Clone, Debug, PartialEq)]
pub struct Landed {
    /// Its rib's place.
    pub rib: usize,
    /// The centre.
    pub c: Vec3,
    /// Its reach.
    pub reach: f64,
    /// Its planes.
    pub planes: PlaneSolid,
}

impl Landed {
    /// A laid part of the rib at place `rib` as an end lands on it.
    pub fn of(rib: usize, p: &LatticePart) -> Result<Self, RoofError> {
        let [x, y, z] = p.shape.size;
        Ok(Self {
            rib,
            c: p.shape.c,
            reach: (x * x + y * y + z * z).sqrt() / 2.0,
            planes: part_planes(p)?,
        })
    }
}

/// What a rib's ends land on: the members' keep-outs of `classes` near an end (`_near`'s stand-ins), and the parts of
/// the first family ribs it lands on.
pub struct Landing<'a, S: KeepOutSource + ?Sized> {
    /// The keep-outs.
    pub source: &'a S,
    /// The classes an end lands on there (`structure`).
    pub classes: &'a [KeepOutClass],
    /// The landed ribs' parts.
    pub landed: &'a [Landed],
}

impl<S: KeepOutSource + ?Sized> Landing<'_, S> {
    /// The members' solids reaching within `radius` of `x` (`_near`).
    pub fn near(&self, x: Vec3, radius: f64) -> Result<Vec<PlaneSolid>, RoofError> {
        near_planes(self.source, self.classes, x, radius)
    }

    /// A run's face as its end lands in the parts stage, never on the frames' stand-ins or side planes: a member's on
    /// the members' solids near its end; a first family rib's side on that rib's parts reaching within `radius` of the
    /// end (a cross piece's face, which holds its rib's built solids already, keeps them); a hub's as it is.
    pub fn face(&self, face: &Face, end: Vec3, radius: f64) -> Result<Face, RoofError> {
        let mut out = face.clone();
        match face.kind {
            FaceKind::Hub => return Ok(out),
            FaceKind::Bound(_) => out.solids = self.near(end, radius)?,
            FaceKind::Rib if face.solids.is_empty() => {
                out.solids = self
                    .landed
                    .iter()
                    .filter(|l| l.rib == face.key && (l.c - end).length() <= l.reach + radius)
                    .map(|l| l.planes.clone())
                    .collect();
            }
            FaceKind::Rib => {}
        }
        out.sides.clear();
        Ok(out)
    }
}

/// A run's ends' top centres (start, end).
fn run_ends(run: &RunFrames) -> Option<[Vec3; 2]> {
    let first = run.frames.first()?;
    let last = run.frames.last()?;
    Some([first.o, last.o + last.t * last.length])
}

/// A rib's parts (module doc) from its frames: each run laid, its ends landing on `landing`, its pads clear of `pads`,
/// every part placed against `reserve`.
pub fn rib_parts<S: KeepOutSource + ?Sized>(
    c: &PartCtx<'_>,
    frames: &RibFrames,
    landing: &Landing<'_, S>,
    pads: &PadRule<'_, S>,
    reserve: &Reserve<'_, S>,
) -> Result<RibOut, RoofError> {
    let mut out = RibOut {
        rib: frames.rib,
        pos: frames.pos,
        parts: Vec::new(),
        pieces: Vec::new(),
        ends: Vec::new(),
        extent: None,
        counts: RibCounts::default(),
    };
    for (n, run) in frames.runs.iter().enumerate() {
        lay_run_parts(c, (n, run), landing, pads, reserve, &mut out)?;
    }
    Ok(out)
}

/// One run's parts into `out`.
fn lay_run_parts<S: KeepOutSource + ?Sized>(
    c: &PartCtx<'_>,
    (n, run): (usize, &RunFrames),
    landing: &Landing<'_, S>,
    pads: &PadRule<'_, S>,
    reserve: &Reserve<'_, S>,
    out: &mut RibOut,
) -> Result<(), RoofError> {
    let Some(ends) = run_ends(run) else {
        return Ok(());
    };
    let reach = c.rules.slack;
    let mut faces: [Option<Face>; 2] = [None, None];
    for ((slot, f), end) in faces.iter_mut().zip(&run.faces).zip(ends) {
        if let Some(f) = f {
            *slot = Some(landing.face(f, end, reach)?);
        }
    }
    let mut pieces = backed(&run.frames, &run.backs);
    let failed = std::cell::RefCell::new(None);
    let near = |x: Vec3, radius: f64| {
        landing.near(x, radius).unwrap_or_else(|e| {
            failed.borrow_mut().get_or_insert(e);
            Vec::new()
        })
    };
    let near: &NearFn<'_> = &near;
    let standing = pieces.iter().flatten().count();
    let stops = cut_ends(c, &mut pieces, &faces, near, reserve)?;
    if let Some(e) = failed.into_inner() {
        return Err(e);
    }
    let dropped = standing - pieces.iter().flatten().count();
    out.counts.laid.short += u32::try_from(dropped).unwrap_or(u32::MAX);
    let first_end = out.ends.len();
    for (es, high) in &stops {
        let i = usize::from(*high);
        let frames_cut = run.stops[i].filter(|f| f.piece == es.piece).map(|f| es.cut - f.cut);
        if let Some(face) = &faces[i] {
            out.ends.push(EndLanded {
                run: n,
                high: *high,
                kind: face.kind,
                landed: es.landed,
                moved: frames_cut,
                fill: None,
            });
        }
    }
    let laid = lay_parts(c, &run.frames, &pieces, &stops, pads)?;
    out.counts.laid = out.counts.laid.plus(laid.counts);
    let live: Vec<(usize, f64, f64)> = laid
        .pieces
        .iter()
        .enumerate()
        .filter_map(|(k, p)| p.map(|p| (k, p.lo, p.hi)))
        .collect();
    let ss = &run.stations;
    if let (Some(&(k0, lo, _)), Some(&(k1, _, hi))) = (live.first(), live.last()) {
        let along = |k: usize, s: f64| ss[k] + s * (ss[k + 1] - ss[k]) / run.frames[k].length;
        let e = (along(k0, lo), along(k1, hi));
        out.extent = Some(out.extent.map_or(e, |(a, b)| (a.min(e.0), b.max(e.1))));
    }
    let mut fates = Vec::with_capacity(laid.parts.len());
    for part in &laid.parts {
        let placed = match reserve.place(part, &mut out.counts.placed)? {
            Placed::Whole(p) => {
                fates.push(Fate::Whole);
                p
            }
            Placed::Cut(p) => {
                fates.push(Fate::Cut);
                p
            }
            Placed::Out => {
                fates.push(Fate::Out);
                continue;
            }
        };
        if let Some((k, _)) = placed.piece {
            out.pieces.push(BuiltPiece {
                s0: ss[k],
                s1: ss[k + 1],
                part: out.parts.len(),
                run: n,
                k,
            });
        }
        out.parts.push(placed);
    }
    let pieces_laid = laid.parts.iter().filter(|p| p.piece.is_some()).count();
    let mut fill = pieces_laid;
    for (end, (es, _)) in out.ends[first_end..].iter_mut().zip(&stops) {
        if es.stop.fill > c.rules.coplanar_set {
            end.fill = fates.get(fill).copied();
            fill += 1;
        }
    }
    Ok(())
}

/// Writes a rib's (or a cross piece's) parts under sourceId `sid`.
pub fn write_parts(rows: &mut LatticeRows, parts: &[LatticePart], sid: &str) -> Result<(), RoofError> {
    for p in parts {
        let shape = if p.kind.wedge() { RowShape::Wedge } else { RowShape::Box };
        rows.part(shape, &p.shape, sid, p.kind.component(), Look::Oak)?;
    }
    Ok(())
}

/// `roof.rib.<key>`.
pub fn rib_id(rib: RibKey) -> Result<NodeId, RoofError> {
    ids::roof(RIB, &ids::rib_key(rib.lobe, rib.family, rib.index))
}

/// The classes a lattice part clears (decision 8), a pad clears (design row B5), and an end lands on.
pub fn classes() -> Result<[Vec<KeepOutClass>; 3], RoofError> {
    Ok([
        vec![class(STRUCTURE)?, class(HUB)?, class(NODE)?, class(LATTICE)?],
        vec![class(NODE)?, class(LATTICE)?, class(STRUCTURE)?],
        vec![class(STRUCTURE)?],
    ])
}

/// A rib's rows and `lattice` keep-outs, its facts [`RibOut`].
pub fn build_rib(inputs: &BuildInputs, spec: &RibSpec) -> BuildResult<RibOut> {
    let id = rib_id(spec.rib)?;
    let shell: ElementOut<ShellData> = read(inputs, &shell_id()?)?;
    let frames: ElementOut<RibFrames> = read(inputs, &ribframes_id(spec.rib)?)?;
    let (rules, joint) = rules_from(inputs)?;
    let mut lists = Vec::new();
    let mut landed = Vec::new();
    for &index in &spec.touching {
        let o: ElementOut<RibOut> = read(inputs, &rib_id(RibKey { index, ..spec.rib })?)?;
        lists.push(o.keep_outs);
    }
    for &index in &spec.landed {
        let first = RibKey {
            family: FIRST,
            index,
            ..spec.rib
        };
        let o: ElementOut<RibOut> = read(inputs, &rib_id(first)?)?;
        for p in &o.facts.parts {
            landed.push(Landed::of(o.facts.pos, p)?);
        }
        lists.push(o.keep_outs);
    }
    let lists: Vec<&[KeepOut]> = lists.iter().map(Vec::as_slice).collect();
    let reg = registry(inputs, &spec.tiles, &lists)?;
    let [clear, pad, land] = classes()?;
    let own = class(LATTICE)?;
    let c = PartCtx {
        sh: &shell.facts,
        rules: &rules,
        joint: &joint,
    };
    let landing = Landing {
        source: &reg,
        classes: &land,
        landed: &landed,
    };
    let pads = PadRule {
        source: &reg,
        classes: &pad,
        owner: &id,
        own: &own,
    };
    let reserve = Reserve {
        source: &reg,
        classes: &clear,
        least: rules.coplanar_set,
        tol: joint.tol,
    };
    let out = rib_parts(&c, &frames.facts, &landing, &pads, &reserve)?;
    let mut rows = LatticeRows::new(&id)?;
    let r = spec.rib;
    write_parts(&mut rows, &out.parts, &rib_source(r.lobe, r.family, r.index))?;
    let rows = rows.finish();
    let keep = keep_outs(&id, &own, &rows)?;
    Ok(ElementOut {
        rows,
        keep_outs: keep,
        facts: out,
        layout: (),
    })
}

/// `roof.rib.<key>`: the shell, its frames, the tiles, the lower-index ribs of its family it touches, then the FIRST
/// ribs it lands on, and Kit.Detail's values.
pub fn rib_node(ctx: &NodeCtx, spec: &RibSpec) -> Result<Node, RoofError> {
    let touching = spec
        .touching
        .iter()
        .map(|&index| rib_id(RibKey { index, ..spec.rib }))
        .collect::<Result<Vec<_>, _>>()?;
    let landed = spec
        .landed
        .iter()
        .map(|&index| {
            rib_id(RibKey {
                family: FIRST,
                index,
                ..spec.rib
            })
        })
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Fill)
        .node(&shell_id()?)?
        .node(&ribframes_id(spec.rib)?)?
        .nodes(&spec.tiles)?
        .nodes(&touching)?
        .nodes(&landed)?
        .sources(&kit_sources()?);
    let key = ids::rib_key(spec.rib.lobe, spec.rib.family, spec.rib.index);
    let spec = spec.clone();
    element_node(ctx, RIB, &key, inputs, move |i| build_rib(i, &spec))
}
