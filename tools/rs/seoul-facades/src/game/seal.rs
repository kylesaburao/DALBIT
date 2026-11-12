//! L6: each tower's seal carries its name in seal Hangul on the study's seal block (the plan's section 6 item 3;
//! brief 60 item 10 and its "The seals read left to right" answer).
//!
//! The study's `seal(T, f, u, y, d, s)` (eeda0bd9d's html lines 506 to 510) draws a frame in the tower's signature
//! metal, a red block `s` square and a white grid standing in for the strokes. The frame and the block lower as the
//! study draws them (`lower`); the white grid is replaced ([`crate::lower::GameObject::Seal`], [`stands_in`]) by the strokes made here:
//!
//! - [`SealBlock`]: the study's red block, read from its piece (the `seal` box drawn through [`Helper::Seal`]): its
//!   centre, its face's axes, its size `s` (GUST and NEEDLE 80, SKY GATE 44) and its depth.
//! - [`face_strokes`]: the Python seal's strokes (`studio/context/seoul_towerkit_seal.py`) on a block of any size:
//!   [`glyphs::strokes`] scaled so the glyph's grid fills the block's face less [`MARGIN_MODULES`] each side, a module
//!   (a stroke's width) being `s / (modules + 2 * MARGIN_MODULES)`.
//! - [`seal`]: the strokes as game rows, each a white bar ([`STROKE_FINISH`]) set into the red face and standing
//!   [`SEAL_RELIEF`] proud of it (`2 * SEAL_RELIEF` deep, centred on the face's plane), as the Python seal sets them.
//!
//! The face reads from in front, left to right: a glyph's x runs along the block's first axis (the study's edge
//! direction `f.e`, which is the right hand of a viewer facing the face), its y up, so the name's first syllable is
//! on the viewer's left. The strokes are decor: no collision, no shadow (the study's `NOCAST` lists `white`).

pub mod art;
pub mod glyphs;

use geom::Vec3;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;

use crate::Result;
use crate::game::{GameOut, GameRow, RowFlags};
use crate::lower::error::LowerError;
use crate::lower::solid::cuboid;
use crate::lower::{PartRow, Placement};
use crate::names::{ElementId, Helper, Mat};
use crate::study::{PieceTag, Tower};

/// The strokes' finish: the study's `white`, the seal's strokes (the plan's section 12; brief 60 item 10).
pub const STROKE_FINISH: &str = "K:SeoulTowers.TowerSealStroke";

/// How far the strokes stand proud of the red face, and sink into it: `Kit.SeoulTowerKit.SEAL_RELIEF`
/// (`studio/build/Kit.luau`), which the Python seal reads as `V.SEAL_RELIEF`. The crate reads no Kit, so this is its
/// one copy; the glyph test pins it to the Python's value.
pub const SEAL_RELIEF: f64 = 0.5;

/// The margin inside the block's face, in glyph modules (`seoul_towerkit_seal.MARGIN_MODULES`: one stroke, the house's
/// padding of one base step).
pub const MARGIN_MODULES: usize = 1;

/// The elements of one column of a three.js matrix.
const COLUMN: usize = 4;
/// The first element of a three.js matrix's translation.
const TRANSLATION: usize = 12;

/// The study's red seal block, in the study's frame.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SealBlock {
    /// The block's centre.
    pub centre: Vec3,
    /// The face's first axis, unit: the study's edge direction, a viewer's right as they face the seal.
    pub right: Vec3,
    /// Up, unit.
    pub up: Vec3,
    /// The face's outward normal, unit.
    pub normal: Vec3,
    /// The block's side, `s`.
    pub size: f64,
    /// The block's depth along its normal.
    pub depth: f64,
    /// The study piece: the red block's box.
    pub tag: PieceTag,
    /// The element the block's piece lowers into, which the strokes join.
    pub element: ElementId,
}

/// One stroke on a block's face: its centre `u` to the viewer's right and `z` up from the face's centre, its `width`
/// across and `height` up.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct FaceStroke {
    /// Right of the face's centre.
    pub u: f64,
    /// Up from the face's centre.
    pub z: f64,
    /// Its size across.
    pub width: f64,
    /// Its size up.
    pub height: f64,
}

/// A column of a three.js matrix as a vector.
fn column(m: &[f64; 16], c: usize) -> Vec3 {
    Vec3::new(m[c * COLUMN], m[c * COLUMN + 1], m[c * COLUMN + 2])
}

impl SealBlock {
    /// The block a `seal` box draws (a unit cube under the study's matrix `m`, column-major): its columns are the
    /// face's axis scaled by `s`, up scaled by `s` and the normal scaled by the depth. A zero column, or axes that turn
    /// the face about (so the name would read mirrored), are errors.
    pub fn of(m: &[f64; 16], tag: PieceTag, element: ElementId) -> Result<Self> {
        let degenerate = |what| LowerError::Degenerate { tag, what };
        let (across, height, out) = (column(m, 0), column(m, 1), column(m, 2));
        let right = across.normalise().map_err(|_| degenerate("the seal block's face"))?;
        let up = height.normalise().map_err(|_| degenerate("the seal block's height"))?;
        let normal = out.normalise().map_err(|_| degenerate("the seal block's depth"))?;
        if right.cross(up).dot(normal) <= 0.0 {
            return Err(degenerate("a seal block facing in (its face turned about)").into());
        }
        Ok(Self {
            centre: Vec3::new(m[TRANSLATION], m[TRANSLATION + 1], m[TRANSLATION + 2]),
            right,
            up,
            normal,
            size: across.length(),
            depth: out.length(),
            tag,
            element,
        })
    }

    /// Every seal block the tower draws (its [`Mat::Seal`] boxes drawn through [`Helper::Seal`]), in draw order, each
    /// in the element `element_of` gives its piece.
    pub fn in_tower(t: &Tower, element_of: &dyn Fn(&PieceTag) -> ElementId) -> Result<Vec<Self>> {
        t.boxes
            .get(Mat::Seal)
            .unwrap_or_default()
            .iter()
            .filter(|b| b.tag.helper == Helper::Seal)
            .map(|b| Self::of(&b.piece, b.tag, element_of(&b.tag)))
            .collect()
    }
}

/// Whether a study piece is the seal's white grid, which the strokes replace ([`crate::lower::GameObject::Seal`]).
pub fn stands_in(mat: Mat, tag: &PieceTag) -> bool {
    mat == Mat::White && tag.helper == Helper::Seal
}

/// A stroke's width on a `size` block for the tower's name (`seoul_towerkit_seal.module`).
pub fn module(tower: TowerKey, size: f64) -> f64 {
    size / (glyphs::modules(tower) + 2 * MARGIN_MODULES) as f64
}

/// The tower's strokes on a block `size` square, in [`glyphs::strokes`]' order: the Python seal's placement
/// (`seoul_towerkit_seal.seal`, its stroke loop) with the block's size for `SEAL_SIZE`.
pub fn face_strokes(tower: TowerKey, size: f64) -> Vec<FaceStroke> {
    let span = glyphs::modules(tower) as f64 * module(tower, size);
    glyphs::strokes(tower)
        .iter()
        .map(|&[x0, y0, x1, y1]| FaceStroke {
            u: -span / 2.0 + span * (x0 + x1) / 2.0,
            z: -span / 2.0 + span * (y0 + y1) / 2.0,
            width: span * (x1 - x0),
            height: span * (y1 - y0),
        })
        .collect()
}

/// The tower's seal strokes on `block`, placed by `place`: one row per stroke in [`face_strokes`]' order, in the
/// block's element.
pub fn seal(tower: TowerKey, block: &SealBlock, place: &Placement) -> Result<GameOut> {
    let finish = FinishKey::parse(STROKE_FINISH).map_err(|_| LowerError::Unmapped {
        tag: block.tag,
        why: "the seal strokes' finish key is not a finish key",
    })?;
    let face = block.centre + block.normal * (block.depth / 2.0);
    let (u_axis, v_axis) = (place.vector(block.right.to_array()), place.vector(block.up.to_array()));
    let rows = face_strokes(tower, block.size)
        .iter()
        .map(|s| {
            let at = face + block.right * s.u + block.up * s.z;
            let size = [s.width, s.height, 2.0 * SEAL_RELIEF];
            let solid = cuboid(place.point(at.to_array()), u_axis, v_axis, size);
            Ok(GameRow {
                part: PartRow::of(&solid, &finish, block.tag)?,
                flags: RowFlags::default(),
                name: None,
            })
        })
        .collect::<Result<Vec<_>>>()?;
    let mut out = GameOut::default();
    out.rows.insert(block.element, rows);
    Ok(out)
}
