//! The study's boxes as built, for the items that dress them: a box's centre, axes and sizes from its matrix
//! ([`StudyBox`]), a frame to place new boxes in ([`Basis`]), and the boxes one helper or one site drew.
//!
//! An `fbox` with no turn has its first axis along its face, its second up and its third out of the face
//! (`study::fbox`); a turned one (a blade) keeps its matrix's axes.

use geom::Vec3;

use crate::game::elements::{ElementMap, Slot};
use crate::lower::limits::EPS;
use crate::lower::place::Placement;
use crate::lower::solid::{Solid, cuboid};
use crate::names::{Builder, Helper, Mat};
use crate::study::{PieceTag, Tower};

/// A matrix's columns' length: three axes of three, then the translation, each in a column of four (three.js's
/// column-major `elements`).
const COLUMN: usize = 4;
/// The translation's column.
const TRANSLATION: usize = 3;
/// The study's up.
pub const UP: [f64; 3] = [0.0, 1.0, 0.0];
/// Half: a middle, a half size.
pub const HALF: f64 = 2.0;

/// One box the study drew, in the study's frame.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct StudyBox {
    /// Its tag.
    pub tag: PieceTag,
    /// Its material.
    pub mat: Mat,
    /// Its centre.
    pub centre: [f64; 3],
    /// Its unit axes.
    pub axes: [[f64; 3]; 3],
    /// Its sizes along them.
    pub size: [f64; 3],
}

/// The dot product of two study vectors.
pub fn dot(a: [f64; 3], b: [f64; 3]) -> f64 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

/// `a - b`.
pub fn sub(a: [f64; 3], b: [f64; 3]) -> [f64; 3] {
    [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
}

impl StudyBox {
    /// The box under matrix `m`; `None` for one with no size along an axis.
    pub fn of(tag: PieceTag, mat: Mat, m: &[f64; 16]) -> Option<Self> {
        let column = |i: usize| [m[i * COLUMN], m[i * COLUMN + 1], m[i * COLUMN + 2]];
        let mut axes = [[0.0; 3]; 3];
        let mut size = [0.0; 3];
        for i in 0..axes.len() {
            let c = column(i);
            let len = dot(c, c).sqrt();
            if len <= EPS {
                return None;
            }
            axes[i] = c.map(|x| x / len);
            size[i] = len;
        }
        Some(Self {
            tag,
            mat,
            centre: column(TRANSLATION),
            axes,
            size,
        })
    }

    /// `p` in the box's own frame: along its axes from its centre.
    pub fn local(&self, p: [f64; 3]) -> [f64; 3] {
        let d = sub(p, self.centre);
        self.axes.map(|a| dot(d, a))
    }

    /// Whether its second axis is the study's up (an `fbox` with no turn).
    pub fn upright(&self) -> bool {
        (dot(self.axes[1], UP) - 1.0).abs() <= EPS
    }

    /// The frame at its centre along its axes, placed by `place`.
    pub fn basis(&self, place: &Placement) -> Basis {
        Basis {
            origin: place.point(self.centre),
            along: place.vector(self.axes[0]),
            up: place.vector(self.axes[1]),
            out: place.vector(self.axes[2]),
        }
    }

    /// Its element's slot in `map`.
    pub fn slot(&self, map: &ElementMap) -> Option<Slot> {
        map.placed(&self.tag).map(|p| p.slot)
    }
}

/// A frame in plan space new boxes are placed in: an origin and three unit axes, square to each other.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Basis {
    /// The origin.
    pub origin: Vec3,
    /// Along the face.
    pub along: Vec3,
    /// Up.
    pub up: Vec3,
    /// Out of the face.
    pub out: Vec3,
}

impl Basis {
    /// A box centred at `c` (along, up, out from the origin) and sized `s` (along, up, deep).
    pub fn boxed(&self, c: [f64; 3], s: [f64; 3]) -> Solid {
        let centre = self.origin + self.along * c[0] + self.up * c[1] + self.out * c[2];
        // `cuboid`'s third axis is `along x up`, the frame's `out` or its opposite: the box is the same.
        cuboid(centre, self.along, self.up, s)
    }
}

/// The boxes of `t` that `keep` takes by tag, in each site's call order (sites in line order).
pub fn boxes(t: &Tower, keep: impl Fn(&PieceTag) -> bool) -> Vec<StudyBox> {
    let mut out: Vec<StudyBox> = t
        .boxes
        .iter()
        .flat_map(|(mat, values)| values.iter().map(move |v| (mat, v)))
        .filter(|(_, v)| keep(&v.tag))
        .filter_map(|(mat, v)| StudyBox::of(v.tag, mat, &v.piece))
        .collect();
    out.sort_by_key(|b| (b.tag.site, b.tag.call));
    out
}

/// The boxes of `t` drawn through `helper`.
pub fn by_helper(t: &Tower, helper: Helper) -> Vec<StudyBox> {
    boxes(t, |tag| tag.helper == helper)
}

/// The boxes of `t` that `builder` drew at html line `site`.
pub fn by_site(t: &Tower, (builder, site): (Builder, u32)) -> Vec<StudyBox> {
    boxes(t, |tag| tag.builder == builder && tag.site == site)
}

/// Whether `b` is the piece its site drew next after `a`.
pub fn follows(a: &StudyBox, b: &StudyBox) -> bool {
    a.tag.site == b.tag.site && a.tag.call + 1 == b.tag.call
}
