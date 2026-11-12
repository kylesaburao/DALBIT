//! Stage 1's primitive records, the structural output the lowering reads: each primitive call whole, in draw order,
//! beside the triangles it emits. [`Tower::prism`](super::Tower::prism) records one [`Prim::Prism`] per call,
//! [`Tower::ring`](super::Tower::ring) one [`Prim::RingSegment`] per segment (an edge's sample rows `j` and `j + 1`),
//! and a direct [`quad`](super::quad::quad) call one [`Prim::Quad`]; the quads `prism` and `ring` draw through aren't
//! recorded again. The triangles stay the oracle's (the parity tests read them); the lowering reads boxes, blobs and
//! [`Tower::prims`](super::Tower::prims), never the triangle buffers.

use super::PieceTag;
use super::poly::Pt;
use super::quad::P3;
use super::ring::PROFILE_POINTS;
use super::rooms::faces::{GlassFace, GlassTex};
use crate::names::Mat;

/// Triangles per quad.
const QUAD_TRIS: usize = 2;
/// A prism's caps: top and bottom.
const CAPS: usize = 2;
/// The points a cap's fan doesn't start a triangle from: its first and its last (`prism`'s `i = 1 .. n - 2`).
const FAN_SKIP: usize = 2;
/// A ring segment's corners: its profile's points at row `j`, then at row `j + 1`.
pub const SEGMENT_CORNERS: usize = 2 * PROFILE_POINTS;

/// One glass side face's draws and run (`prism` on `glass`, html lines 289 to 296): what the lit-room mapping
/// ([`GlassFace`]) takes besides the face's corners.
#[derive(Clone, Copy, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct GlassSide {
    /// Its texture (the first draw), whose key its triangles are under.
    pub tex: GlassTex,
    /// The u offset (the second draw).
    pub uo: f64,
    /// The u per stud along the edge (the third draw).
    pub us: f64,
    /// The v offset, a whole number of cells (the fourth draw).
    pub vo: f64,
    /// The run at the face's first point: the prism's bottom edge lengths before it, in studs.
    pub run: f64,
}

/// A glass prism's side faces, one per bottom edge from point 0.
#[derive(Clone, Debug, Default, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct GlassFaces {
    /// The sides, in the prism's order.
    pub sides: Vec<GlassSide>,
}

/// One primitive call, whole.
#[derive(Clone, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
pub enum Prim {
    /// `prism(mat, pb, pt, y0, y1, opt)`: the sides from `pb` at `y0` to `pt` at `y1`, and the caps when drawn.
    Prism {
        /// The prism's material (`glass` for a glass prism, whose sides go under `glass0` to `glass2`).
        mat: Mat,
        /// Its first piece's tag.
        tag: PieceTag,
        /// The bottom polygon's points.
        pb: Vec<Pt>,
        /// The top polygon's points.
        pt: Vec<Pt>,
        /// The bottom.
        y0: f64,
        /// The top.
        y1: f64,
        /// Whether the caps are drawn (no texture coordinates and `opt.caps !== false`).
        caps: bool,
        /// A glass prism's side faces.
        glass: Option<GlassFaces>,
    },
    /// One segment of `ring(mat, poly, y, prof, liftLen)`: the profile swept from one sample row to the next.
    RingSegment {
        /// Its material.
        mat: Mat,
        /// Its first piece's tag.
        tag: PieceTag,
        /// The profile's points at row `j`, then at row `j + 1` (the study's `ring` order).
        corners: [P3; SEGMENT_CORNERS],
        /// Whether the corner lift is above 0 at either row (the profile raised toward a chamfer).
        lifted: bool,
    },
    /// A direct `quad(b, p0, p1, p2, p3)` call.
    Quad {
        /// Its key.
        mat: Mat,
        /// Its first piece's tag.
        tag: PieceTag,
        /// The corners p0 to p3.
        p: [P3; 4],
    },
}

impl Prim {
    /// Its first piece's tag.
    pub fn tag(&self) -> PieceTag {
        match self {
            Self::Prism { tag, .. } | Self::RingSegment { tag, .. } | Self::Quad { tag, .. } => *tag,
        }
    }

    /// Its material.
    pub fn mat(&self) -> Mat {
        match self {
            Self::Prism { mat, .. } | Self::RingSegment { mat, .. } | Self::Quad { mat, .. } => *mat,
        }
    }

    /// The triangles it emitted: a prism two per side and, with caps, two per fan triangle top and bottom; a ring
    /// segment two per profile edge; a quad two.
    pub fn tri_count(&self) -> usize {
        match self {
            Self::Prism { pb, caps, .. } => {
                let fans = if *caps {
                    CAPS * pb.len().saturating_sub(FAN_SKIP)
                } else {
                    0
                };
                (pb.len() + fans) * QUAD_TRIS
            }
            Self::RingSegment { .. } => PROFILE_POINTS * QUAD_TRIS,
            Self::Quad { .. } => QUAD_TRIS,
        }
    }

    /// A glass prism's side faces as the lit-room mapping takes them: side `i` from `pb[i]` to `pb[i + 1]` between
    /// `y0` and `y1` (the study's glass prisms pass the same polygon as `pb` and `pt`). Empty for any other record.
    pub fn glass_faces(&self) -> Vec<GlassFace> {
        let Self::Prism {
            pb,
            y0,
            y1,
            glass: Some(glass),
            ..
        } = self
        else {
            return Vec::new();
        };
        glass
            .sides
            .iter()
            .enumerate()
            .map(|(i, side)| GlassFace {
                a: pb[i],
                b: pb[(i + 1) % pb.len()],
                y0: *y0,
                y1: *y1,
                tex: side.tex,
                uo: side.uo,
                us: side.us,
                vo: side.vo,
                run: side.run,
            })
            .collect()
    }
}
