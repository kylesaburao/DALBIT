//! A kit tower's placed form (`seoul_towerkit_form.py`'s `Shape`, `Block` and `Form`, with the placement that
//! `place_on_pad` gives): stacked or side-by-side frustum blocks in plan coordinates. Data only; `seoul-towerkit`
//! answers the form's queries (`blocks_at`, `shape_at`, `top`).
//!
//! Units: plan studs, z above the street; outlines counter-clockwise. Every number is a raw `f64`, as the Python keeps
//! them mid-geometry (none is on the output lattice).

use geom::Vec2;
use serde::{Deserialize, Serialize};

/// A plan outline: counter-clockwise, its first point not repeated.
pub type Outline = Vec<Vec2>;

/// An outline edge's kind (`seoul_towerkit_form.FACE_KINDS`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum FaceKind {
    /// `FACE_MAIN`: a main face, split by the rhythm.
    Main,
    /// `FACE_CHAMFER`: a chamfer's cut edge.
    Chamfer,
}

/// An outline with each edge's kind: `kinds[i]` is the edge from `points[i]` to `points[i + 1]` (wrapping).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Shape {
    /// The outline (f64 plan studs).
    pub points: Outline,
    /// Each edge's kind, one per point.
    pub kinds: Vec<FaceKind>,
}

/// A frustum between two shapes with the same vertex count and kinds; it covers `z0 <= z < z1`.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Block {
    /// The shape at `z0`.
    pub bottom: Shape,
    /// The shape at `z1`.
    pub top: Shape,
    /// The foot (f64 studs).
    pub z0: f64,
    /// The top (f64 studs).
    pub z1: f64,
}

/// A tower's form placed on its pad (the node `seoul.towers.form.<Tower>`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct PlacedForm {
    /// The plan centre `place_on_pad` gives (f64 plan studs).
    pub centre: Vec2,
    /// The pad's bearing about the stage's root (f64 plan degrees).
    pub bearing_deg: f64,
    /// The blocks, in the tower module's order (the face query's owner order).
    pub blocks: Vec<Block>,
    /// The collar's heights `(z0, z1)` (f64 studs).
    pub collar: (f64, f64),
    /// The collar's outlines that meet the drum (`meeting_outlines(form, MEETS_COLLAR)`: one per block at `GRADE_Z`,
    /// each offset `COLLAR_PROUD`; SKY GATE's legs give two).
    pub collar_outline: Vec<Outline>,
}
