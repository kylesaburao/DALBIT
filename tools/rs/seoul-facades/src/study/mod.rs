//! Stage 1, the port (the plan's sections 2 and 3): the study's code ported as written, emitting its pieces in its own
//! frame (studs; right-handed, +y up; the tower's axis at x = z = 0, street at y = 0) and its own order, from one
//! random sequence. Stage 1 knows nothing of Roblox, the plan or the place; its oracle is the study's export
//! (`tests/fixtures/<tower>.json`).
//!
//! This module holds the pieces ([`StudyPiece`], [`PieceTag`]) and the sink they go to ([`Tower`], keyed by material
//! in first-use order through [`MatTable`]), with the primitive calls whole ([`Prim`], for the lowering). The submodules
//! port the study's functions (the plan's section 14).

pub mod ceiling;
pub mod fbox;
pub mod gate;
pub mod gust;
pub mod jsmath;
pub mod mat4;
pub mod needle;
pub mod park;
pub mod pieces;
pub mod poly;
pub mod prim;
pub mod prism;
pub mod quad;
pub mod ring;
pub mod rng;
pub mod rooms;
pub mod site;
pub mod tower;

use std::collections::BTreeMap;

use crate::names::{Builder, Helper, Mat};
pub use prim::{GlassFaces, GlassSide, Prim};

/// One piece the study draws, in the study's frame.
#[derive(Clone, Copy, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
pub enum StudyPiece {
    /// A unit cube centred on the origin under a three.js r128 `Matrix4` (`Tower.push`, through `boxW` and `fbox`).
    Box {
        /// Its material.
        mat: Mat,
        /// The matrix, column-major (three.js's `elements`).
        m: [f64; 16],
    },
    /// One triangle (`quad`, `prism`, `ring`).
    Tri {
        /// Its material.
        mat: Mat,
        /// The corners, in the study's winding.
        p: [[f64; 3]; 3],
        /// The face normal (the study writes it once per corner).
        n: [f64; 3],
        /// The lit-room texture coordinates (u, v per corner), on the glass keys only.
        uv: Option<[f64; 6]>,
    },
    /// A unit icosahedron scaled about its centre (`Tower.blob`, `Tower.tree`).
    Blob {
        /// Its material.
        mat: Mat,
        /// The centre.
        c: [f64; 3],
        /// The scale along x, y and z.
        s: [f64; 3],
    },
}

/// Where a piece comes from in the study: the node harness's attribution (`oracle/recorder.js`) plus its call index.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, serde::Serialize, serde::Deserialize)]
pub struct PieceTag {
    /// The builder whose code drew it.
    pub builder: Builder,
    /// The outermost shared helper it was drawn through, or [`Helper::Inline`].
    pub helper: Helper,
    /// The html line (in the spec) of the builder's call that drew it.
    pub site: u32,
    /// The piece's index among the pieces its site drew in this tower, from 0.
    pub call: u32,
}

/// A value with its source.
#[derive(Clone, Copy, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct Tagged<T> {
    /// The value.
    pub piece: T,
    /// Where it comes from.
    pub tag: PieceTag,
}

/// One triangle as the sink stores it under its material (the study's `tb(mat)` buffers: `pos`, `nor`, `uv`).
#[derive(Clone, Copy, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct Tri {
    /// The corners.
    pub p: [[f64; 3]; 3],
    /// The face normal.
    pub n: [f64; 3],
    /// The lit-room texture coordinates, on the glass keys only.
    pub uv: Option<[f64; 6]>,
}

/// Values grouped by material, the materials in first-use order (the study's `{}` objects keyed by material, which
/// keep insertion order).
#[derive(Clone, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct MatTable<T> {
    entries: Vec<(Mat, Vec<T>)>,
}

impl<T> Default for MatTable<T> {
    fn default() -> Self {
        Self { entries: Vec::new() }
    }
}

impl<T> MatTable<T> {
    /// `mat`'s values, opening its entry (at the end) on first use.
    pub fn entry(&mut self, mat: Mat) -> &mut Vec<T> {
        let at = match self.entries.iter().position(|(key, _)| *key == mat) {
            Some(at) => at,
            None => {
                self.entries.push((mat, Vec::new()));
                self.entries.len() - 1
            }
        };
        &mut self.entries[at].1
    }

    /// `mat`'s values, or `None` when it hasn't been used.
    pub fn get(&self, mat: Mat) -> Option<&[T]> {
        self.entries
            .iter()
            .find(|(key, _)| *key == mat)
            .map(|(_, values)| values.as_slice())
    }

    /// Each material with its values, in first-use order.
    pub fn iter(&self) -> impl Iterator<Item = (Mat, &[T])> {
        self.entries.iter().map(|(mat, values)| (*mat, values.as_slice()))
    }

    /// The materials in first-use order.
    pub fn mats(&self) -> impl Iterator<Item = Mat> + '_ {
        self.entries.iter().map(|(mat, _)| *mat)
    }

    /// The number of values over every material.
    pub fn total(&self) -> usize {
        self.entries.iter().map(|(_, values)| values.len()).sum()
    }
}

/// The sink one tower's build draws into (the study's `Tower`, html line 273): boxes, triangles and blobs by material
/// in first-use order, and `count`, which the study raises for every box and blob. Its pushes are ported in
/// [`tower`], [`quad`], [`prism`] and [`ring`].
#[derive(Clone, Debug, Default, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct Tower {
    /// The boxes' matrices (column-major).
    pub boxes: MatTable<Tagged<[f64; 16]>>,
    /// The triangles.
    pub tris: MatTable<Tagged<Tri>>,
    /// The blobs: centre x, y, z, then scale x, y, z.
    pub blobs: MatTable<Tagged<[f64; 6]>>,
    /// The study's `count`: boxes and blobs drawn.
    pub count: usize,
    /// Where the next piece comes from: the attribution every push tags its piece with.
    pub cursor: TagCursor,
    /// The primitive calls whole, in draw order ([`prim`]): what the lowering reads besides the boxes and blobs.
    pub prims: Vec<Prim>,
    /// The junction seat, passage and doors the build drew last (the study's `T.collarSeat`), once drawn.
    #[serde(default)]
    pub collar_seat: Option<pieces::seat::CollarSeat>,
}

/// The attribution state a build draws under, matching the node harness's (`oracle/recorder.js`): the builder, the html
/// line of the builder's current drawing call, the outermost shared helper it is inside (an inner helper leaves it),
/// and each site's next call index. Its methods are ported with the pushes (`study/tower.rs`).
#[derive(Clone, Debug, Default, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct TagCursor {
    /// The builder drawing, once one has started.
    pub builder: Option<Builder>,
    /// The html line of the builder's current drawing call.
    pub site: u32,
    /// The outermost shared helper the current call is inside, or `None` for a piece drawn inline.
    pub helper: Option<Helper>,
    /// Each site's next call index, by site line.
    pub calls: BTreeMap<u32, u32>,
}

impl Tower {
    /// An empty sink.
    pub fn new() -> Self {
        Self::default()
    }

    /// Every piece with its tag: boxes, then triangles, then blobs, each by material in first-use order.
    pub fn pieces(&self) -> impl Iterator<Item = Tagged<StudyPiece>> + '_ {
        let boxes = self.boxes.iter().flat_map(|(mat, values)| {
            values.iter().map(move |v| Tagged {
                piece: StudyPiece::Box { mat, m: v.piece },
                tag: v.tag,
            })
        });
        let tris = self.tris.iter().flat_map(|(mat, values)| {
            values.iter().map(move |v| Tagged {
                piece: StudyPiece::Tri {
                    mat,
                    p: v.piece.p,
                    n: v.piece.n,
                    uv: v.piece.uv,
                },
                tag: v.tag,
            })
        });
        let blobs = self.blobs.iter().flat_map(|(mat, values)| {
            values.iter().map(move |v| {
                let [cx, cy, cz, sx, sy, sz] = v.piece;
                Tagged {
                    piece: StudyPiece::Blob {
                        mat,
                        c: [cx, cy, cz],
                        s: [sx, sy, sz],
                    },
                    tag: v.tag,
                }
            })
        });
        boxes.chain(tris).chain(blobs)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_mat_table_keeps_first_use_order() {
        let mut table = MatTable::default();
        table.entry(Mat::Stone).push(1);
        table.entry(Mat::Oak).push(2);
        table.entry(Mat::Stone).push(3);
        assert_eq!(table.mats().collect::<Vec<_>>(), [Mat::Stone, Mat::Oak]);
        assert_eq!(table.get(Mat::Stone), Some(&[1, 3][..]));
        assert_eq!(table.get(Mat::Giwa), None);
        assert_eq!(table.total(), 3);
    }
}
