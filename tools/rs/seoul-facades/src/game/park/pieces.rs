//! The park's study boxes as the package reads them, and its rows: every park box (`buildPark` draws them all with
//! `boxW`, square to the study's axes) as its extent in the study's frame, and a box of the study's frame, square to its
//! axes or turned about the vertical, as a placed row.

use geom::Vec3;

use crate::lower::boxes::study_boxes;
use crate::lower::row::PartRow;
use crate::lower::solid::cuboid;
use seoul_core::finishes::FinishKey;

use crate::lower::Placement;
use crate::names::{Builder, Helper, Mat};
use crate::study::{PieceTag, Tower};

/// A three.js matrix's column (`elements`, column-major).
const COLUMN: usize = 4;
/// The matrix's translation.
const TRANSLATION: usize = 12;
/// The study's axes: x, y (up) and z.
const AXES: usize = 3;
/// The study's up (its y).
const UP: usize = 1;

/// One of the park's study boxes: its site (`study::park::site`), material, source and extent in the study's frame.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct ParkBox {
    /// The material.
    pub mat: Mat,
    /// Its source; `tag.site` is its drawing call's html line.
    pub tag: PieceTag,
    /// The low corner (study x, y, z; y up).
    pub lo: [f64; 3],
    /// The high corner.
    pub hi: [f64; 3],
}

impl ParkBox {
    /// Its drawing call's html line.
    pub fn site(&self) -> u32 {
        self.tag.site
    }

    /// Its top (study y).
    pub fn top(&self) -> f64 {
        self.hi[UP]
    }

    /// Its centre.
    pub fn centre(&self) -> [f64; 3] {
        std::array::from_fn(|k| (self.lo[k] + self.hi[k]) / 2.0)
    }
}

/// Every box the park draws in `t` (its builder [`Builder::Park`]), in the sink's order.
pub fn park_boxes(t: &Tower) -> Vec<ParkBox> {
    study_boxes(t)
        .into_iter()
        .filter(|b| b.tag.builder == Builder::Park)
        .map(|b| {
            let half: [f64; AXES] =
                std::array::from_fn(|k| (0..AXES).map(|c| b.m[c * COLUMN + k].abs()).sum::<f64>() / 2.0);
            let mid: [f64; AXES] = std::array::from_fn(|k| b.m[TRANSLATION + k]);
            ParkBox {
                mat: b.mat,
                tag: b.tag,
                lo: std::array::from_fn(|k| mid[k] - half[k]),
                hi: std::array::from_fn(|k| mid[k] + half[k]),
            }
        })
        .collect()
}

/// The source of the `call`th row the package adds at a park site.
pub fn tag(site: u32, call: usize) -> PieceTag {
    PieceTag {
        builder: Builder::Park,
        helper: Helper::Inline,
        site,
        call: u32::try_from(call).unwrap_or(u32::MAX),
    }
}

/// The row of the study box from `lo` to `hi` (square to the study's axes), placed.
pub fn box_row(place: &Placement, lo: [f64; 3], hi: [f64; 3], finish: FinishKey, tag: PieceTag) -> PartRow {
    // As the lowering's boxes: u along study x, v along -z, w = u x v up (`lower::boxes::solid`).
    let centre: [f64; 3] = std::array::from_fn(|k| (lo[k] + hi[k]) / 2.0);
    let size = [hi[0] - lo[0], hi[2] - lo[2], hi[UP] - lo[UP]];
    let u = place.vector([1.0, 0.0, 0.0]);
    let v = place.vector([0.0, 0.0, -1.0]);
    row(place.point(centre), u, v, size, finish, tag)
}

/// The row of a box centred on the study point `centre`, its `v` along the horizontal study direction `facing`, `u`
/// square to it with `u x v` up, and its sizes along `u`, `v` and up, placed.
pub fn facing_row(
    place: &Placement,
    centre: [f64; 3],
    facing: [f64; 3],
    size: [f64; 3],
    finish: FinishKey,
    tag: PieceTag,
) -> PartRow {
    let v = place.vector(facing);
    let u = v.cross(Vec3::Z);
    row(place.point(centre), u, v, size, finish, tag)
}

/// A box part from its plan centre, axes (`u x v` up) and sizes.
pub(super) fn row(centre: Vec3, u: Vec3, v: Vec3, size: [f64; 3], finish: FinishKey, tag: PieceTag) -> PartRow {
    let solid = cuboid(centre, u, v, size);
    PartRow {
        shape: solid.shape,
        centre: solid.centre,
        size: Vec3::new(size[0], size[1], size[2]),
        angles: solid.angles(),
        finish,
        tag,
    }
}
