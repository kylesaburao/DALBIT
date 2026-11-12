//! `site.frame.main` (layer 2): the Site's frame (`seoul_landscape_base.Site`, `seoul_landscape_base.py:196`), in the
//! Python's order: the bounds with the north promenade's line ([`north`]), the ground's run east ([`east`]), the
//! boulevard's rects, the forecourt and the roads ([`roads`]; the last leg's band ended short of a head), the exits'
//! landings, and each head's eaves and door ([`doors::fit_head`]); reserves `district` (the boulevard's rects, the
//! roads, the slot) grown by `JOINT` over the plate's band. Inputs: the district's facts, the District block, the
//! archive's facts, Below's openings, the footprints, the columns, the heads.

pub mod doors;
pub mod east;
pub mod north;
pub mod roads;

use geom::Vec2;
use graph::{BuildInputs, Node, NodeId};
use keepout::KeepOut;
use poly::convex::clip_half;
use seoul_core::facts::tower_key::TowerKey;

use crate::consts::base::D_PLAZA_R;
use crate::error::SiteError;
use crate::facts::{
    ArchiveFacts, District, DistrictBlock, Footprint, Head, HeadFit, PlanRect, PlateOpening, SiteFrame,
};
use crate::names::ids::{self, OPENINGS, RAMP};
use crate::names::keepout::DISTRICT;
use crate::names::kinds::{FRAME, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::frame::doors::FACE_DEFAULT;
use crate::primaries::head::solids;
use crate::primaries::view::keep::{element, joint_clearance, prism_keep_outs};
use crate::primaries::view::{fact, owners, rect_centre, rect_poly};

/// `seoul.site.frame.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(FRAME)
}

/// What the frame reads.
#[derive(Clone, Copy, Debug)]
pub struct FrameInputs<'a> {
    /// The district's facts.
    pub district: &'a District,
    /// The District block.
    pub block: &'a DistrictBlock,
    /// The archive's facts.
    pub archive: &'a ArchiveFacts,
    /// Below's openings, in the page's order.
    pub openings: &'a [PlateOpening],
    /// The footprints, in `TOWER_NAMES` order.
    pub footprints: &'a [Footprint],
    /// The portal columns, CCW.
    pub columns: &'a [Vec<Vec2>],
    /// The built heads, in `HEADS` order.
    pub heads: &'a [Head],
}

/// The least `t >= 0` at which the strip `origin + u t`, `half` wide either side, meets the convex polygon, or `None`
/// (`strip_reach`, `seoul_landscape_geom.py:511`).
fn strip_reach(poly: &[Vec2], origin: Vec2, u: Vec2, half: f64) -> Option<f64> {
    let n = Vec2::new(-u.y, u.x);
    let c = n.dot(origin);
    let part = clip_half(&clip_half(poly, n, c + half), Vec2::new(-n.x, -n.y), half - c);
    part.iter()
        .map(|p| (p.x - origin.x) * u.x + (p.y - origin.y) * u.y)
        .filter(|t| *t >= 0.0)
        .reduce(f64::min)
}

/// The exits whose route lands on a tower's face inside the plaza (`Site.exit_lands`): each with the tower whose
/// convex part its route's width meets first and that radius (the first tower of equal radii, in `TOWER_NAMES` order).
#[must_use]
pub fn exit_lands(archive: &ArchiveFacts, footprints: &[Footprint]) -> Vec<(String, TowerKey, f64)> {
    let mut out = Vec::new();
    for e in &archive.exits {
        let u = Vec2::new(e.angle.cos(), e.angle.sin());
        let mut best: Option<(f64, TowerKey)> = None;
        for f in footprints {
            for p in &f.parts {
                if let Some(r) = strip_reach(p, archive.root, u, e.width / 2.0)
                    && r < D_PLAZA_R
                    && best.is_none_or(|(b, _)| r < b)
                {
                    best = Some((r, f.tower));
                }
            }
        }
        if let Some((r, t)) = best {
            out.push((e.route_id.clone(), t, r));
        }
    }
    out
}

/// The frame (module doc) and its district boxes.
pub fn frame(i: &FrameInputs) -> Result<(SiteFrame, Vec<PlanRect>), SiteError> {
    let (d, block, root) = (i.district, i.block, i.archive.root);
    let reach = roads::reach(block);
    let south = roads::south(block);
    let sides = north::sides(i.footprints, root)?;
    let of = |t: TowerKey| {
        i.footprints
            .iter()
            .find(|f| f.tower == t)
            .ok_or_else(|| SiteError::Name(format!("no footprint of {}", t.key())))
    };
    let sky = &of(sides.north)?.points;
    let east_x = of(sides.east)?.centroid()?.x;
    let (north_link_x, north_run) = north::north_line(sky, east_x);
    let south_walk = roads::lowest_leg(block) + reach;
    let (north_walk, extra) = north::north_walk(sky, north_run, d.setback, root.y, south_walk);
    let edge = d.bounds[2];
    let bounds = [edge, south, edge + d.reach, 2.0 * root.y - south + extra];
    let boulevard = roads::boulevard(d, block, bounds[0]);
    let legs = &block.service_road.legs;
    let mut road_rects = roads::roads(legs, reach);
    let head_boxes: Vec<PlanRect> = i.heads.iter().map(|h| h.rect).collect();
    if let (Some(last), [.., a, b]) = (road_rects.pop(), legs.as_slice()) {
        let half = block.service_road.half;
        road_rects.extend(roads::dead_end_bands(&last, [*a, *b], half, &head_boxes, d.joint));
    }
    let slot = roads::slot(d, i.archive);
    let mut boxes = boulevard.to_vec();
    boxes.extend(road_rects.iter().copied());
    boxes.push(slot);
    let heads = fit_heads(i, &boxes)?;
    let frame = SiteFrame {
        bounds,
        east: east::site_east(d, i.footprints, south, bounds[3]),
        reach,
        roads: road_rects,
        boulevard,
        forecourt: roads::forecourt(d, block),
        slot,
        walk_w: roads::walk_w(d, block),
        north_walk,
        north_link_x,
        north_run,
        exit_lands: exit_lands(i.archive, i.footprints),
        heads,
    };
    Ok((frame, boxes))
}

/// Each built head's eaves and door against the owners with the district boxes `boxes` (after `dead_end_bands`).
fn fit_heads(i: &FrameInputs, boxes: &[PlanRect]) -> Result<Vec<HeadFit>, SiteError> {
    let mut shafts = Vec::new();
    let mut ramp = None;
    for o in OPENINGS {
        let got = super::opening::opening(o, i.openings, i.archive, i.district, i.block, i.footprints)?;
        match got {
            Some(p) if o == RAMP => ramp = Some(p.rect),
            Some(p) => shafts.push((p.rect, o.name)),
            None => {}
        }
    }
    let ramp = ramp.ok_or_else(|| SiteError::Name(format!("no {}", RAMP.name)))?;
    let parts: Vec<Vec<Vec<Vec2>>> = i.footprints.iter().map(|f| f.parts.clone()).collect();
    let all = owners(i.columns, &parts, boxes, &ramp, &shafts);
    let solid = solids(i.footprints, i.columns);
    let toward = rect_centre(&i.block.yard);
    Ok(i.heads
        .iter()
        .map(|h| {
            let src = i.openings.iter().find(|o| o.key == h.key);
            let given = src.and_then(|o| o.door).unwrap_or(FACE_DEFAULT);
            let span = src.and_then(|o| o.span);
            doors::fit_head(h, given, span, &all, &solid, toward, i.district.joint)
        })
        .collect())
}

/// The district boxes' keep-outs, grown by `JOINT`.
pub fn keep_outs(owner: &NodeId, boxes: &[PlanRect], d: &District) -> Result<Vec<KeepOut>, SiteError> {
    let polys: Vec<_> = boxes.iter().map(rect_poly).collect();
    prism_keep_outs(owner, DISTRICT, &polys, d, &joint_clearance(d)?)
}

/// The build over the footprints `fps` and the heads `heads`.
pub fn build(fps: &[NodeId], heads: &[NodeId], inputs: &BuildInputs) -> BuildResult<SiteFrame> {
    let at = Layer::Primary;
    let district: District = fact(inputs, at, &crate::inputs::district::id()?)?;
    let block: DistrictBlock = fact(inputs, at, &crate::inputs::district_block::id()?)?;
    let archive: ArchiveFacts = fact(inputs, at, &crate::inputs::archive::id()?)?;
    let openings: Vec<PlateOpening> = fact(inputs, at, &crate::inputs::openings::id()?)?;
    let footprints = fps
        .iter()
        .map(|f| fact(inputs, at, f))
        .collect::<Result<Vec<Footprint>, _>>()?;
    let columns: Vec<Vec<Vec2>> = fact(inputs, at, &super::columns::id()?)?;
    let mut built = Vec::new();
    for h in heads {
        let got: Option<Head> = fact(inputs, at, h)?;
        built.extend(got);
    }
    let i = FrameInputs {
        district: &district,
        block: &block,
        archive: &archive,
        openings: &openings,
        footprints: &footprints,
        columns: &columns,
        heads: &built,
    };
    let (frame, boxes) = frame(&i)?;
    let keep = keep_outs(&id()?, &boxes, &district)?;
    Ok(element(FRAME, ids::MAIN, keep, frame)?)
}

/// `seoul.site.frame.main`: the inputs, the footprints, the columns, then the heads.
pub fn node(ctx: &NodeCtx, footprints: &[NodeId], heads: &[NodeId]) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&crate::inputs::district::id()?)?
        .node(&crate::inputs::district_block::id()?)?
        .node(&crate::inputs::archive::id()?)?
        .node(&crate::inputs::openings::id()?)?
        .nodes(footprints)?
        .node(&super::columns::id()?)?
        .nodes(heads)?;
    let (fps, hs) = (footprints.to_vec(), heads.to_vec());
    element_node(ctx, FRAME, ids::MAIN, inputs, move |i| build(&fps, &hs, i))
}
