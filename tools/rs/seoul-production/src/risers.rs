//! `production.riser.<n>` and `production.risers.all` (layer 1, package PR1, `seoul_production_risers.py`): each
//! compound's service riser, and their list, which the Stadium's openings and Below read.
//!
//! The fit ([`riser_fit`], the Python's rule kept operation for operation in the archive frame, so the box keeps the
//! page's thousandths): the archive shaft's section, its long side along the route, at the plinth face whose outward
//! normal is nearest the compound's buried cable route, square to the compound; against the fence's inner face, slid
//! across the face to the candidate nearest its middle clear of every cabinet with its base's reveal
//! ([`riser_across`]), then pushed out clear of the column base plates standing across from it ([`plate_floor`]),
//! never past the plinth's edge. [`riser`] fits it and holds it to its compound's `compound-floor` keep-outs: the well
//! (the box carried up through the plinth) clears every cabinet's and base plate's (a blocking assertion). A fence
//! foot reaches over the well's edge where the riser stands against the fence, as the Python builds it
//! ([`crate::compounds::floor::FloorKind::riser_clears`]).

use geom::Vec2;
use geom::pymath::dist_312;
use geom::pymath::{degrees, radians};
use geom::solid::Block;
use geom::{Frame, RowAngles, Solid, Vec3};
use graph::{BuildInputs, Node, NodeId, SourceId};
use keepout::KeepOut;
use keepout::place::clash;
use seoul_core::archive::{Geometry, Object};
use seoul_core::facts::production::RiserBox;
use seoul_core::frames::Frames;
use seoul_core::sources::frames_from;
use seoul_core::{ElementId, ElementRows};

use crate::compound_index::{mid, objects_from};
use crate::compounds::detail::{BASE_PLATE, CAB_BASE, FIT_TOL, L1_FLOOR_M, QUARTER, role};
use crate::compounds::floor::{CompoundFloor, FloorOut, RiserSite, compound_floor_id, frame_sources};
use crate::compounds::plan::extent;
use crate::compounds::table::{local, pt, world};
use crate::error::{ProductionError, Result};
use crate::names::ids::{self, ALL};
use crate::names::kinds::{Layer, RISER, RISERS};
use crate::names::rows::{numbered, source};
use crate::node::{BuildResult, ElementOut, Inputs, NodeCtx, element_node};
use crate::portal::{r, v};

/// The faces of a plinth a riser may stand at.
const FACES: u32 = 4;

/// An error naming its reason.
fn fit_error(reason: String) -> ProductionError {
    ProductionError::Name(format!("seoul_production_risers: {reason}"))
}

/// `_riser_across`: the offset across the face nearest its middle, within ±`limit`, outside every blocked (lo, hi)
/// interval (touching allowed); `None` when none is.
#[must_use]
pub fn riser_across(blocked: &[(f64, f64)], limit: f64) -> Option<f64> {
    let candidates = std::iter::once(0.0).chain(blocked.iter().flat_map(|&(lo, hi)| [lo, hi]));
    let mut best: Option<f64> = None;
    for c in candidates {
        let ok = c.abs() <= limit + FIT_TOL && !blocked.iter().any(|&(lo, hi)| lo < c && c < hi);
        if ok && best.is_none_or(|b| c.abs() < b.abs()) {
            best = Some(c);
        }
    }
    best
}

/// The riser's section along the face's normal and across it.
#[derive(Clone, Copy, Debug)]
struct Section {
    depth: f64,
    across: f64,
}

/// `_cabinet_spans`: the offsets across the face where a riser at `s_n` along the normal would meet a cabinet with its
/// base's reveal.
fn cabinet_spans(frame: ([f64; 3], f64), s_n: f64, riser: Section, site: &RiserSite, reveal: f64) -> Vec<(f64, f64)> {
    let mut out = Vec::new();
    for cab in &site.cabinets {
        let (cn, ct) = local(frame.0, frame.1, cab.centre);
        if (cn - s_n).abs() < extent(cab.size, cab.rot, frame.1) + reveal + riser.depth / 2.0 {
            let reach = extent(cab.size, cab.rot, frame.1 + QUARTER) + reveal + riser.across / 2.0;
            out.push((ct - reach, ct + reach));
        }
    }
    out
}

/// `_plate_floor`: the least offset along the normal at which the riser's inner face clears every column base plate
/// across from it on the plinth's centre side (`s_n` when none reaches it).
fn plate_floor(frame: ([f64; 3], f64), s_n: f64, s_t: f64, riser: Section, site: &RiserSite) -> f64 {
    let mut floor = s_n;
    for &(start, width) in &site.columns {
        let half = width * BASE_PLATE[0] / 2.0;
        let (cn, ct) = local(frame.0, frame.1, start);
        if cn < s_n && (ct - s_t).abs() < half + riser.across / 2.0 && cn + half > s_n - riser.depth / 2.0 {
            floor = floor.max(cn + half + riser.depth / 2.0);
        }
    }
    floor
}

/// The archive objects the fit reads beside its compound: every production shaft, every buried cable route, the stage.
#[derive(Clone, Copy, Debug)]
pub struct RiserArchive<'a> {
    /// The shafts.
    pub shafts: &'a [&'a Object],
    /// The cable routes.
    pub routes: &'a [&'a Object],
    /// The stage.
    pub stage: &'a Object,
}

/// The first of `objs` nearest `p` in plan by `key`'s point (`min`'s).
fn nearest<'a>(objs: &[&'a Object], p: [f64; 3], key: impl Fn(&Object) -> Result<[f64; 3]>) -> Result<&'a Object> {
    let mut best: Option<(f64, &Object)> = None;
    for &o in objs {
        let q = key(o)?;
        let d = dist_312(Vec2::new(q[0], q[1]), Vec2::new(p[0], p[1]));
        if best.is_none_or(|(b, _)| d < b) {
            best = Some((d, o));
        }
    }
    best.map(|(_, o)| o)
        .ok_or_else(|| fit_error("no object to stand on".to_owned()))
}

/// A cable route's first point.
fn route_start(o: &Object) -> Result<[f64; 3]> {
    match &o.geometry {
        Geometry::Polyline { points_m, .. } => points_m
            .first()
            .copied()
            .ok_or_else(|| fit_error(format!("{} has no points", o.id))),
        _ => Err(fit_error(format!("{} isn't a polyline", o.id))),
    }
}

/// `_route_direction`: the plan direction (archive degrees) of the cable route starting nearest `centre`.
fn route_direction(routes: &[&Object], centre: [f64; 3]) -> Result<f64> {
    let route = nearest(routes, centre, route_start)?;
    let Geometry::Polyline { points_m, .. } = &route.geometry else {
        return Err(fit_error(format!("{} isn't a polyline", route.id)));
    };
    let (first, last) = (points_m[0], points_m[points_m.len() - 1]);
    Ok(degrees((last[1] - first[1]).atan2(last[0] - first[0])))
}

/// The stage's bottom (the street).
fn stage_bottom(stage: &Object) -> Result<f64> {
    match &stage.geometry {
        Geometry::Cylinder { z_min, .. } | Geometry::Annulus { z_min, .. } => Ok(*z_min),
        _ => Err(fit_error(format!("{} has no z_min", stage.id))),
    }
}

/// `_riser`: compound `site.n`'s riser box.
pub fn riser_fit(frames: &Frames, site: &RiserSite, archive: &RiserArchive<'_>) -> Result<RiserBox> {
    let g = &site.plinth;
    let (centre, rot) = (g.centre, g.rot);
    let shaft = nearest(archive.shafts, centre, mid)?;
    let Geometry::Box { size, .. } = &shaft.geometry else {
        return Err(fit_error(format!("{} isn't a box", shaft.id)));
    };
    let riser = Section {
        across: size[0],
        depth: size[1],
    };
    let route = route_direction(archive.routes, centre)?;
    let mut k = 0;
    let mut best = f64::NEG_INFINITY;
    for i in 0..FACES {
        let c = radians(rot + QUARTER * f64::from(i) - route).cos();
        if c > best {
            (k, best) = (i, c);
        }
    }
    let frame = (centre, rot + QUARTER * f64::from(k));
    let even = k % 2 == 0;
    let swap = |h: (f64, f64)| if even { h } else { (h.1, h.0) };
    let plinth_half = swap((g.size[0] / 2.0, g.size[1] / 2.0));
    let fence_half = swap(site.fence_half);
    let reveal = CAB_BASE[1] / frames.studs(1.0);
    let s_n = plinth_half.0.min(fence_half.0 - site.fence_t / 2.0) - riser.depth / 2.0;
    let limit = plinth_half.1.min(fence_half.1 - site.fence_t / 2.0) - riser.across / 2.0;
    let s_t = riser_across(&cabinet_spans(frame, s_n, riser, site, reveal), limit).ok_or_else(|| {
        fit_error(format!(
            "{} has no clear place for its riser on its route face",
            site.plinth_id
        ))
    })?;
    let s_n = plate_floor(frame, s_n, s_t, riser, site);
    if s_n > plinth_half.0 - riser.depth / 2.0 + FIT_TOL {
        return Err(fit_error(format!(
            "{}'s riser can't clear its column base plates inside the plinth",
            site.plinth_id
        )));
    }
    if cabinet_spans(frame, s_n, riser, site, reveal)
        .iter()
        .any(|&(lo, hi)| lo < s_t && s_t < hi)
    {
        return Err(fit_error(format!(
            "{}'s riser, pushed clear of its base plates, meets a cabinet",
            site.plinth_id
        )));
    }
    let street = stage_bottom(archive.stage)?;
    let c = world(centre, frame.1, s_n, s_t, (street + L1_FLOOR_M) / 2.0);
    let s = [riser.depth, riser.across, street - L1_FLOOR_M];
    Ok(RiserBox {
        index: site.n,
        id: numbered(source::RISER, site.n),
        source_object_id: shaft.id.clone(),
        c: pt(frames, c),
        s: v(Vec3::new(frames.studs(s[0]), frames.studs(s[1]), frames.studs(s[2]))),
        yaw: r(frames.yaw(frame.1)),
    })
}

/// The riser's well: its plan footprint carried through the plinth (bottom to top), as a solid.
pub fn well_solid(floor: &CompoundFloor, riser: &RiserBox) -> Result<Solid> {
    let plinth = &floor.parts.plinth;
    let angles = RowAngles {
        yaw: riser.yaw,
        pitch: 0.0,
        roll: 0.0,
    };
    let centre = Vec3::new(riser.c.x, riser.c.y, plinth.c.z);
    let size = Vec3::new(riser.s.x, riser.s.y, plinth.s.z);
    let block = Block::new(Frame::from_row(centre, angles), size)
        .map_err(|e| fit_error(format!("{}'s well: {e}", riser.id)))?;
    Ok(Solid::Block(block))
}

/// Holds the riser to its floor: its well clears every keep-out of a kind the riser clears (cabinets with their
/// reveal, base plates) beyond `FIT_TOL` (the page's rounding of a touching fit). An error naming the first it cuts.
pub fn check_riser_clear(floor: &CompoundFloor, keep_outs: &[KeepOut], riser: &RiserBox) -> Result<()> {
    if keep_outs.len() != floor.items.len() {
        return Err(fit_error(format!(
            "compound {}: {} floor keep-outs for {} items",
            floor.parts.index,
            keep_outs.len(),
            floor.items.len()
        )));
    }
    let well = well_solid(floor, riser)?;
    for (item, k) in floor.items.iter().zip(keep_outs) {
        if item.kind.riser_clears() && clash(&well, k.solid(), FIT_TOL)? {
            return Err(fit_error(format!(
                "{} cuts a {:?}'s floor at {:?}",
                riser.id, item.kind, item.rect
            )));
        }
    }
    Ok(())
}

/// `riser(n, .., floor)`: compound `n`'s riser, fitted and held clear of its floor's keep-outs.
pub fn riser(n: u32, frames: &Frames, archive: &RiserArchive<'_>, floor: &FloorOut) -> Result<RiserBox> {
    if floor.layout.site.n != n {
        return Err(fit_error(format!(
            "riser {n} given compound {}'s floor",
            floor.layout.site.n
        )));
    }
    let out = riser_fit(frames, &floor.layout.site, archive)?;
    check_riser_clear(&floor.layout, &floor.keep_outs, &out)?;
    Ok(out)
}

/// `production.riser.<n>`.
pub fn riser_id(n: u32) -> Result<NodeId> {
    ids::production(RISER, &ids::number_key(n))
}

/// `production.risers.all`.
pub fn risers_id() -> Result<NodeId> {
    ids::production(RISERS, ALL)
}

/// An element output with no rows.
fn no_rows<F>(id: &NodeId, facts: F) -> Result<ElementOut<F>> {
    Ok(ElementOut {
        rows: ElementRows::new(ElementId::new(id.as_str())?),
        keep_outs: Vec::new(),
        facts,
        layout: (),
    })
}

/// A riser's build: its compound's floor, the frames, then the shafts, the cable routes and the stage.
pub fn build_riser(inputs: &BuildInputs, n: u32, archive: &[SourceId]) -> BuildResult<RiserBox> {
    let floor = inputs.node::<FloorOut>(&compound_floor_id(n)?)?;
    let frames = frames_from(inputs)?;
    let read = objects_from(inputs, archive)?;
    let refs: Vec<&Object> = read.iter().collect();
    let pick = |r: &str| refs.iter().copied().filter(|o| o.role == r).collect::<Vec<_>>();
    let (shafts, routes, stages) = (pick(role::SHAFT), pick(role::CABLE_ROUTE), pick(role::STAGE));
    let [stage] = stages.as_slice() else {
        return Err(fit_error(format!("{} {} read, expected one", stages.len(), role::STAGE)).into());
    };
    let reads = RiserArchive {
        shafts: &shafts,
        routes: &routes,
        stage,
    };
    Ok(no_rows(&riser_id(n)?, riser(n, &frames, &reads, &floor)?)?)
}

/// The list's build: every riser by compound.
pub fn build_risers(inputs: &BuildInputs, compounds: &[u32]) -> BuildResult<Vec<RiserBox>> {
    let mut out = Vec::with_capacity(compounds.len());
    for &n in compounds {
        out.push(inputs.node::<ElementOut<RiserBox>>(&riser_id(n)?)?.facts);
    }
    Ok(no_rows(&risers_id()?, out)?)
}

/// `production.riser.<n>`: the compound's floor, the frames' constants, then the archive objects it reads (the shafts,
/// the buried cable routes, the stage).
pub fn riser_node(ctx: &NodeCtx, n: u32, archive: &[SourceId]) -> Result<Node> {
    let inputs = Inputs::new(Layer::Interface)
        .node(&compound_floor_id(n)?)?
        .sources(&frame_sources()?)
        .sources(archive);
    let list = archive.to_vec();
    element_node(ctx, RISER, &ids::number_key(n), inputs, move |i| {
        build_riser(i, n, &list)
    })
}

/// `production.risers.all`: every compound's riser, in order.
pub fn risers_node(ctx: &NodeCtx, compounds: &[u32]) -> Result<Node> {
    let ids = compounds.iter().map(|&n| riser_id(n)).collect::<Result<Vec<_>>>()?;
    let inputs = Inputs::new(Layer::Interface).nodes(&ids)?;
    let list = compounds.to_vec();
    element_node(ctx, RISERS, ALL, inputs, move |i| build_risers(i, &list))
}
