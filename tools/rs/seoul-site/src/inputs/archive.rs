//! `site.archive.main` (layer 1, package S1): the archive's outlines the Site reads (`seoul_landscape_base.Site`'s
//! archive reads, `seoul_landscape_base.py:196`): the root and the drum's radius, the portal columns and footings, the
//! exits, the ground objects' outline points, the grand entrance's landmark and the Bamboo Prism's slot.
//!
//! Its sources ([`sources`]) are the frames' datum items, scene.json's `stadium_outer_radius` and every archive object
//! that isn't a tower's (`ctx.ground_objects`). The build captures that list, since a build can't enumerate its
//! inputs, and reads the objects back in id order (`ctx.role`'s order). The Prism's slot is context_plan's TOWERS
//! row, which is code (the datum crate).

use std::collections::BTreeMap;
use std::path::Path;

use datum::Datum;
use geom::Vec2;
use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::SeoulError;
use seoul_core::archive::{Archive, Geometry, Object};
use seoul_core::consts::plan::{ENTRANCE_ID, is_tower_role};
use seoul_core::frames::Frames;
use seoul_core::sources::{
    ARCHIVE_SOURCE, SourceItem, frames_from, frames_sources, object_from, object_source, scene_constant_source,
    scene_number_from,
};

use crate::consts::site::{BAMBOO_PRISM, FOOTING_ROLE, STADIUM_RADIUS};
use crate::error::SiteError;
use crate::facts::{ArchiveFacts, Exit, PlanRect};
use crate::inputs::read::facts_out;
use crate::names::ids;
use crate::names::kinds::{ARCHIVE, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};

/// The portal columns' role (`seoul_landscape_base.py:202`).
pub const COLUMN_ROLE: &str = "portal_column";
/// The exits' thresholds' role (`seoul_landscape_base.py:218`).
pub const THRESHOLD_ROLE: &str = "exit_threshold";
/// The exits' routes' role (`seoul_landscape_base.py:218`).
pub const ROUTE_ROLE: &str = "exit_route";
/// A box's height is halved to its top from its centre.
const HALF: f64 = 2.0;

/// `seoul.site.archive.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(ARCHIVE)
}

/// The node's source items: the frames' datum items, the drum's radius and every archive object but the towers'.
pub fn sources(archive: &Archive, datum: &Datum) -> Result<Vec<SourceItem>, SiteError> {
    let mut out = frames_sources(datum)?;
    out.push(scene_constant_source(archive.constant(STADIUM_RADIUS)?)?);
    for o in archive.objects().iter().filter(|o| !is_tower_role(&o.role)) {
        out.push(object_source(o)?);
    }
    Ok(out)
}

/// An archive error with `reason`.
fn archive_error(reason: impl std::fmt::Display) -> SiteError {
    SeoulError::Archive {
        reason: reason.to_string(),
    }
    .into()
}

/// The Bamboo Prism's slot (context_plan's `rect` of its TOWERS row).
fn prism_slot() -> Result<PlanRect, SiteError> {
    let t = datum::tower(BAMBOO_PRISM).map_err(archive_error)?;
    Ok(datum::rect(t).as_array())
}

/// The build: the archive objects among `sources` (`archive.<id>`), read back from `inputs` and classed by role
/// ([`facts`]).
pub fn build(inputs: &BuildInputs, sources: &[SourceId]) -> BuildResult<ArchiveFacts> {
    let frames = frames_from(inputs)?;
    let drum_r = frames.studs(scene_number_from(inputs, STADIUM_RADIUS)?);
    let prefix = format!("{ARCHIVE_SOURCE}.");
    let mut objects = BTreeMap::new();
    for s in sources {
        if let Some(id) = s.as_str().strip_prefix(&prefix) {
            objects.insert(id.to_owned(), object_from(inputs, id)?);
        }
    }
    let objects: Vec<Object> = objects.into_values().collect();
    facts_out(ARCHIVE, facts(&frames, &objects, drum_r, prism_slot()?)?)
}

/// The facts from the repo's archive and datum, as the build gives them from the same sources ([`facts`]).
pub fn from_repo(repo: &Path) -> Result<ArchiveFacts, SiteError> {
    let archive = Archive::load(repo)?;
    let frames = Frames::load(repo)?;
    let objects: Vec<Object> = archive
        .objects()
        .iter()
        .filter(|o| !is_tower_role(&o.role))
        .cloned()
        .collect();
    let drum_r = frames.studs(archive.number(STADIUM_RADIUS)?);
    facts(&frames, &objects, drum_r, prism_slot()?)
}

/// The objects of `role`, in their order.
fn by_role<'a>(objects: &'a [Object], role: &'a str) -> impl Iterator<Item = &'a Object> {
    objects.iter().filter(move |o| o.role == role)
}

/// The facts from the objects (in id order, the towers' left out), the drum's radius and the Prism's slot.
pub fn facts(
    frames: &Frames,
    objects: &[Object],
    drum_r: f64,
    prism_slot: PlanRect,
) -> Result<ArchiveFacts, SiteError> {
    let root = Vec2::new(frames.root.x, frames.root.y);
    let columns = by_role(objects, COLUMN_ROLE)
        .map(|o| poly::polygon::ccw(&frames.outline(o)))
        .collect();
    let footings = by_role(objects, FOOTING_ROLE).map(|o| frames.outline(o)).collect();
    let mut footing_top: Option<f64> = None;
    for o in by_role(objects, FOOTING_ROLE) {
        let b = frames.plan_box(o)?;
        let top = b.centre.z + b.size.z / HALF;
        footing_top = Some(footing_top.map_or(top, |t| t.max(top)));
    }
    let footing_top = footing_top.ok_or_else(|| archive_error(format!("no {FOOTING_ROLE}")))?;
    let exits = by_role(objects, THRESHOLD_ROLE)
        .zip(by_role(objects, ROUTE_ROLE))
        .map(|(thr, route)| exit(frames, root, thr, route))
        .collect::<Result<Vec<_>, _>>()?;
    let entrance = objects
        .iter()
        .find(|o| o.id == ENTRANCE_ID)
        .ok_or_else(|| archive_error(format!("no {ENTRANCE_ID}")))?;
    let Geometry::Box { center, .. } = &entrance.geometry else {
        return Err(archive_error(format!("{ENTRANCE_ID} isn't a box")));
    };
    Ok(ArchiveFacts {
        root,
        drum_r,
        columns,
        footings,
        footing_top,
        exits,
        ground: objects.iter().flat_map(|o| frames.outline(o)).collect(),
        entrance: frames.xy(center[0], center[1]),
        prism_slot,
    })
}

/// One exit: its route's id and group, its threshold's first outline point's angle about the root
/// (`Site.exit_angle`) and its route's width in studs.
fn exit(frames: &Frames, root: Vec2, thr: &Object, route: &Object) -> Result<Exit, SiteError> {
    let p = frames
        .outline(thr)
        .first()
        .copied()
        .ok_or_else(|| archive_error(format!("{} has no outline point", thr.id)))?;
    let Geometry::Polyline { width_m, .. } = &route.geometry else {
        return Err(archive_error(format!("{} isn't a polyline with a width", route.id)));
    };
    Ok(Exit {
        route_id: route.id.clone(),
        group: route.parent_group.clone(),
        angle: (p.y - root.y).atan2(p.x - root.x),
        width: frames.studs(*width_m),
    })
}

/// `seoul.site.archive.main`: the frames' datum items, the drum's radius and the archive objects it reads, as
/// `sources` ([`sources`]' ids).
pub fn node(ctx: &NodeCtx, sources: &[SourceId]) -> Result<Node, SiteError> {
    let captured = sources.to_vec();
    element_node(
        ctx,
        ARCHIVE,
        ids::MAIN,
        Inputs::new(Layer::Interface).sources(sources),
        move |i| build(i, &captured),
    )
}
