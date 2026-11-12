//! What the lattice's part nodes read (package P14): Kit.Detail's values as source items and the rules they make
//! ([`kit_sources`], [`rules_from`]), the keep-outs placed before a node as one registry ([`registry`]: its tiles'
//! entries and the keep-outs of the element outputs it reads; [`Both`], two sources as one), and a keep-out's solid as
//! the planes a rib end stops at ([`planes_of`], [`near_planes`]).

use geom::{Aabb3, GeomError, Solid, Vec3};
use graph::{BuildError, BuildInputs, NodeId, SourceId};
use keepout::{Entry, Hit, KeepOut, KeepOutClass, KeepOutSource, Registry, TileKeepOuts, merge_tiles, number};
use seoul_core::consts::RoofDims;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_ASPECT_PATH, JOINT_SECTION_PATH, JOINT_TOL_PATH};
use seoul_core::sources::{kit_number_from, kit_path};
use seoul_core::tolerance::COPLANAR_TOL_PATH;

use crate::error::RoofError;
use crate::joint::{JointRules, PAD_REACH};
use crate::names::ids;
use crate::names::kinds::Layer;
use crate::ribs::face::{Plane, PlaneSolid};
use crate::ribs::rib::RibRules;

/// The registry's grid cell: the lattice's rib pitch (`RIB_PITCH`), so a part's query reads a few cells.
pub const REGISTRY_CELL: f64 = RoofDims::RIB_PITCH;

/// The Kit.Detail values the part nodes read.
pub const KIT_PATHS: [&[&str]; 5] = [
    &JOINT_TOL_PATH,
    &COPLANAR_SET_PATH,
    &COPLANAR_TOL_PATH,
    &JOINT_SECTION_PATH,
    &JOINT_ASPECT_PATH,
];

/// The Kit.Detail values the part nodes read, as source items.
pub fn kit_sources() -> Result<Vec<SourceId>, RoofError> {
    KIT_PATHS.iter().map(|p| Ok(kit_path(p)?)).collect()
}

/// The rib's rules and the joints' (the lattice's pad, `COPLANAR_SET` a side, and [`PAD_REACH`]) from Kit.Detail's
/// `JOINT_TOL`, `COPLANAR_SET`, `COPLANAR_TOL`, `JOINT_SECTION` and `JOINT_ASPECT`.
#[must_use]
pub fn rules_of(
    joint_tol: f64,
    coplanar_set: f64,
    coplanar_tol: f64,
    section: f64,
    aspect: f64,
) -> (RibRules, JointRules) {
    (
        RibRules::new(joint_tol, coplanar_set, coplanar_tol),
        JointRules {
            tol: joint_tol,
            section,
            coplanar_set,
            joint_aspect: aspect,
            pad_size: coplanar_set,
            pad_reach: PAD_REACH,
        },
    )
}

/// [`rules_of`] from a node's Kit inputs ([`kit_sources`]).
pub fn rules_from(inputs: &BuildInputs) -> Result<(RibRules, JointRules), BuildError> {
    Ok(rules_of(
        kit_number_from(inputs, &JOINT_TOL_PATH)?,
        kit_number_from(inputs, &COPLANAR_SET_PATH)?,
        kit_number_from(inputs, &COPLANAR_TOL_PATH)?,
        kit_number_from(inputs, &JOINT_SECTION_PATH)?,
        kit_number_from(inputs, &JOINT_ASPECT_PATH)?,
    ))
}

/// A node input of the fill layer, decoded.
pub fn read<T: serde::de::DeserializeOwned>(inputs: &BuildInputs, id: &NodeId) -> Result<T, BuildError> {
    inputs.get(&ids::link(Layer::Fill, id)?)
}

/// The keep-outs placed before a node: its `tiles`' entries, then each of `lists` (element outputs' keep-outs) whose
/// owner no tile already holds, in one registry.
pub fn registry(inputs: &BuildInputs, tiles: &[NodeId], lists: &[&[KeepOut]]) -> Result<Registry, BuildError> {
    let mut held = Vec::with_capacity(tiles.len());
    for t in tiles {
        held.push(read::<TileKeepOuts>(inputs, t)?);
    }
    Ok(registry_of(&held, lists)?)
}

/// [`registry`] from tiles and lists already read.
pub fn registry_of(tiles: &[TileKeepOuts], lists: &[&[KeepOut]]) -> Result<Registry, RoofError> {
    let mut entries: Vec<Entry> = merge_tiles(tiles)?;
    let owners: Vec<NodeId> = entries.iter().map(|e| e.key().0.clone()).collect();
    let extra: Vec<&[KeepOut]> = lists
        .iter()
        .copied()
        .filter(|l| l.first().is_none_or(|k| !owners.contains(k.owner())))
        .collect();
    entries.extend(number(&extra)?);
    Ok(Registry::from_entries(entries, REGISTRY_CELL)?)
}

/// A geometry kernel error as the crate's (seoul-core's `Geom`, as `peers::rows` maps it).
pub fn geom_err(e: GeomError) -> RoofError {
    RoofError::Core(seoul_core::SeoulError::Geom(e))
}

/// A keep-out's solid as the planes of its polyhedron (each a corner of its face and its outward normal).
pub fn planes_of(solid: &Solid) -> Result<PlaneSolid, RoofError> {
    let poly = solid.bounding_polyhedron().map_err(geom_err)?;
    let v = poly.vertices();
    poly.faces()
        .iter()
        .map(|f| {
            let q = f
                .vertices
                .first()
                .and_then(|&i| v.get(i))
                .ok_or(RoofError::Rib("a keep-out face with no corner"))?;
            Ok(Plane { q: *q, m: f.normal })
        })
        .collect()
}

/// The planes of each keep-out of `classes` in `source` whose box meets the cube `radius` about the point `x`.
pub fn near_planes<S: KeepOutSource + ?Sized>(
    source: &S,
    classes: &[KeepOutClass],
    x: Vec3,
    radius: f64,
) -> Result<Vec<PlaneSolid>, RoofError> {
    let r = Vec3::new(radius, radius, radius);
    let region = Aabb3::new(x - r, x + r).map_err(geom_err)?;
    source
        .near(&region, classes)?
        .iter()
        .map(|h| planes_of(h.keep_out.solid()))
        .collect()
}

/// Two keep-out sources as one, their hits in key order.
pub struct Both<'a, A: ?Sized, B: ?Sized>(pub &'a A, pub &'a B);

impl<A: KeepOutSource + ?Sized, B: KeepOutSource + ?Sized> KeepOutSource for Both<'_, A, B> {
    fn near(&self, region: &Aabb3, classes: &[KeepOutClass]) -> keepout::Result<Vec<Hit<'_>>> {
        let mut out = self.0.near(region, classes)?;
        out.extend(self.1.near(region, classes)?);
        out.sort_by(|a, b| (a.keep_out.owner(), a.index).cmp(&(b.keep_out.owner(), b.index)));
        Ok(out)
    }
}
