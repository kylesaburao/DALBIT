//! The face query (`seoul_towerkit_face.face_section(spec, z, cuts=False)`): the outermost built stone of a tower at
//! z, the union of the form's outlines at z, each band's eave at z, every proud solid holding z and each collar's eave
//! at z, as closed outlines (vertices only where the line turns) and their edges, loop by loop.
//!
//! Edges: on a form's main face, pier stretches `Stone` depth 0 and slots `Recess` depth `GLASS_SET` (the rhythm); on
//! a chamfer face `Stone`; on a band's eave `Band`; on a proud solid or a collar's eave its kind; depth 0 but a slot's.
//! The designed stone only: the spec's cuts aren't in it (the Python's `cuts=False`).

use geom::Vec2;
use geom::pymath::dist;
use seoul_core::facts::form::FaceKind;
use seoul_core::facts::stone::{ProudKind, TowerStoneSpec};

use crate::eaves::{band_eaves, collar_eave};
use crate::error::{Result, TowerKitError};
use crate::form::{blocks_at, outline_at, shape_at, top};
use crate::law::{edge_kind, outlines};
use crate::plan::{EPS, along, edge_normal, edges, signed_area};
use crate::rhythm::recesses;
use crate::union::{EdgeKind, Piece, corners, union};

/// An edge `a -> b` of a section, its outward unit normal, its kind and depth (`FaceEdge`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct FaceEdge {
    /// Its start.
    pub a: Vec2,
    /// Its end.
    pub b: Vec2,
    /// Its outward unit normal.
    pub normal: Vec2,
    /// Its kind.
    pub kind: EdgeKind,
    /// Its depth (`GLASS_SET` for a slot's recess, 0 for every other kind).
    pub depth: f64,
}

/// A section's closed outlines and their edges, loop by loop (`FaceSection`).
#[derive(Clone, Debug, PartialEq)]
pub struct FaceSection {
    /// The closed outlines (counter-clockwise; a hole, if a union makes one, clockwise).
    pub outlines: Vec<Vec<Vec2>>,
    /// Every loop's edges in order, the loops in outline order.
    pub edges: Vec<FaceEdge>,
}

/// Which proud solids a section includes.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Solids {
    /// Every proud solid (`face_section`).
    All,
    /// Every proud solid but the fins (`edge_stone_at`'s spec: no `EDGE_FIN` solid).
    NoFins,
}

/// `_block_pieces(spec, block_index, z, {})`: a block's outline at z as pieces, main faces split into pier and slot
/// stretches, chamfers whole.
fn block_pieces(spec: &TowerStoneSpec, bi: usize, z: f64) -> Result<Vec<Piece>> {
    let shape = shape_at(&spec.form.blocks[bi], z);
    let stone = |a: Vec2, b: Vec2| Piece {
        a,
        b,
        kind: EdgeKind::Stone,
        depth: 0.0,
    };
    let mut out = Vec::new();
    for (fi, ((a, b), kind)) in edges(&shape.points).zip(&shape.kinds).enumerate() {
        if *kind != FaceKind::Main {
            out.push(stone(a, b));
            continue;
        }
        let length = dist(a, b);
        let mut at = 0.0;
        for (s0, s1, depth) in recesses(spec, bi, fi, z)? {
            if s0 - at > EPS {
                out.push(stone(along(a, b, at / length), along(a, b, s0 / length)));
            }
            out.push(Piece {
                a: along(a, b, s0 / length),
                b: along(a, b, s1 / length),
                kind: EdgeKind::Recess,
                depth,
            });
            at = s1;
        }
        if length - at > EPS {
            out.push(stone(along(a, b, at / length), b));
        }
    }
    Ok(out)
}

/// Every solid's polygon, and each one's edges as pieces (index for index).
type Solid = (Vec<Vec<Vec2>>, Vec<Vec<Piece>>);

/// `_solids(spec, z, False)`: every solid at z, its polygon and its edges as pieces: the blocks, the bands' eaves, the
/// proud solids in spec order (a collar's eave right after its own outlines).
fn solids(spec: &TowerStoneSpec, z: f64, which: Solids) -> Result<Solid> {
    let blocks = blocks_at(&spec.form, z);
    if blocks.is_empty() {
        return Err(TowerKitError::OutsideForm { key: spec.key.key(), z });
    }
    let mut polys: Vec<Vec<Vec2>> = blocks.iter().map(|&bi| outline_at(&spec.form.blocks[bi], z)).collect();
    let mut owned = blocks
        .iter()
        .map(|&bi| block_pieces(spec, bi, z))
        .collect::<Result<Vec<_>>>()?;
    let mut proud: Vec<(EdgeKind, Vec<Vec2>)> = band_eaves(spec, z)?.into_iter().map(|o| (EdgeKind::Band, o)).collect();
    for solid in &spec.proud {
        if which == Solids::NoFins && solid.kind == ProudKind::Fin {
            continue;
        }
        let kind = edge_kind(solid.kind);
        if solid.holds(z) {
            proud.extend(outlines(solid, z)?.into_iter().map(|o| (kind, o)));
        }
        if solid.kind == ProudKind::Collar {
            proud.extend(collar_eave(solid, &spec.kit, z)?.into_iter().map(|o| (kind, o)));
        }
    }
    for (kind, outline) in proud {
        if signed_area(&outline) <= 0.0 {
            return Err(TowerKitError::NotCounterClockwise { kind: kind.name(), z });
        }
        owned.push(edges(&outline).map(|(a, b)| Piece { a, b, kind, depth: 0.0 }).collect());
        polys.push(outline);
    }
    Ok((polys, owned))
}

/// `face_section(spec, z, cuts=False)` with the chosen solids: the designed stone at `z`. Valid for
/// `0 <= z <= top`.
pub fn face_section_of(spec: &TowerStoneSpec, z: f64, which: Solids) -> Result<FaceSection> {
    let outside = TowerKitError::OutsideForm { key: spec.key.key(), z };
    let Some(top) = top(&spec.form) else {
        return Err(outside);
    };
    if !(0.0 <= z && z <= top) {
        return Err(outside);
    }
    let (polys, owned) = solids(spec, z, which)?;
    let loops = union(&polys, &owned)?;
    let outlines = loops.iter().map(|lp| corners(lp)).collect::<Result<Vec<_>>>()?;
    let mut edges = Vec::new();
    for p in loops.iter().flatten() {
        edges.push(FaceEdge {
            a: p.a,
            b: p.b,
            normal: edge_normal(p.a, p.b)?,
            kind: p.kind,
            depth: p.depth,
        });
    }
    Ok(FaceSection { outlines, edges })
}

/// `face_section(spec, z, cuts=False)`: the designed stone of the tower at `z`, every proud solid in it.
pub fn face_section(spec: &TowerStoneSpec, z: f64) -> Result<FaceSection> {
    face_section_of(spec, z, Solids::All)
}
