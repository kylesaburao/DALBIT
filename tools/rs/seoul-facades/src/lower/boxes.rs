//! Boxes (`boxW`, `fbox`): a unit cube under a three.js matrix becomes one part at the matrix's translation, its sizes
//! the column norms, its frame the normalized columns (a sheared matrix is an error). Boxes of one material whose
//! matrices agree within [`COINCIDENT`] are one part (NEEDLE's two piers per course vertex, one drawn from each face).

use crate::lower::error::{LowerError, Result};
use crate::lower::limits::{COINCIDENT, SHEAR};
use crate::lower::place::Placement;
use crate::lower::solid::{Solid, cuboid};
use crate::names::Mat;
use crate::study::{PieceTag, Tower};

/// The matrix's translation (three.js column-major `elements`).
const TRANSLATION: usize = 12;
/// The elements of one column.
const COLUMN: usize = 4;

/// One study box with its material and source.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct StudyBox {
    /// The material.
    pub mat: Mat,
    /// The matrix, column-major.
    pub m: [f64; 16],
    /// Its source.
    pub tag: PieceTag,
}

/// Coincident boxes made one: the box kept (the first drawn) and the ones it stands for.
#[derive(Clone, Debug, PartialEq, serde::Serialize)]
pub struct Merged {
    /// The box lowered.
    pub kept: PieceTag,
    /// The boxes it stands for, dropped.
    pub dropped: Vec<PieceTag>,
}

/// The tower's boxes in draw order by material (the sink's order).
pub fn study_boxes(t: &Tower) -> Vec<StudyBox> {
    t.boxes
        .iter()
        .flat_map(|(mat, values)| {
            values.iter().map(move |v| StudyBox {
                mat,
                m: v.piece,
                tag: v.tag,
            })
        })
        .collect()
}

/// Splits boxes into those lowered (in order) and the merges: a box whose material and matrix (within
/// [`COINCIDENT`] per element) match an earlier one's is dropped into that one's merge.
pub fn merge(boxes: &[StudyBox]) -> (Vec<StudyBox>, Vec<Merged>) {
    let mut order: Vec<usize> = (0..boxes.len()).collect();
    order.sort_by(|&a, &b| {
        boxes[a].m[TRANSLATION]
            .total_cmp(&boxes[b].m[TRANSLATION])
            .then(a.cmp(&b))
    });
    // root[i]: the earliest drawn box of i's coincident set (a union-find over the matches).
    let mut root: Vec<usize> = (0..boxes.len()).collect();
    fn find(root: &mut [usize], mut i: usize) -> usize {
        while root[i] != i {
            root[i] = root[root[i]];
            i = root[i];
        }
        i
    }
    for (k, &i) in order.iter().enumerate() {
        for &j in &order[k + 1..] {
            if boxes[j].m[TRANSLATION] - boxes[i].m[TRANSLATION] > COINCIDENT {
                break;
            }
            let same = boxes[i].mat == boxes[j].mat
                && boxes[i]
                    .m
                    .iter()
                    .zip(&boxes[j].m)
                    .all(|(a, b)| (a - b).abs() <= COINCIDENT);
            if same {
                let (ri, rj) = (find(&mut root, i), find(&mut root, j));
                root[ri.max(rj)] = ri.min(rj);
            }
        }
    }
    let mut kept = Vec::new();
    let mut merges: Vec<Merged> = Vec::new();
    for (i, b) in boxes.iter().enumerate() {
        match find(&mut root, i) {
            k if k == i => kept.push(*b),
            k => match merges.iter_mut().find(|m| m.kept == boxes[k].tag) {
                Some(m) => m.dropped.push(b.tag),
                None => merges.push(Merged {
                    kept: boxes[k].tag,
                    dropped: vec![b.tag],
                }),
            },
        }
    }
    (kept, merges)
}

/// The box's part in plan space.
pub fn solid(b: &StudyBox, place: &Placement) -> Result<Solid> {
    let col = |c: usize| place.vector([b.m[c * COLUMN], b.m[c * COLUMN + 1], b.m[c * COLUMN + 2]]);
    let (cx, cy, cz) = (col(0), col(1), col(2));
    let degenerate = LowerError::Degenerate {
        tag: b.tag,
        what: "a box column",
    };
    let (ux, uy, uz) = (
        cx.normalise().map_err(|_| degenerate.clone())?,
        cy.normalise().map_err(|_| degenerate.clone())?,
        cz.normalise().map_err(|_| degenerate)?,
    );
    let cosine = ux.dot(uy).abs().max(uy.dot(uz).abs()).max(uz.dot(ux).abs());
    if cosine > SHEAR {
        return Err(LowerError::Shear { tag: b.tag, cosine });
    }
    let centre = place.point([b.m[TRANSLATION], b.m[TRANSLATION + 1], b.m[TRANSLATION + 2]]);
    // The study's frame is Roblox's: its x, y, z are the part's X, Y, Z, so u = x, w = y and v = -z (size sx, sy,
    // sz = |x|, |z|, |y|). A mirrored matrix turns u about, which leaves a box the same.
    let v = -uz;
    let u = if ux.cross(v).dot(uy) < 0.0 { -ux } else { ux };
    Ok(cuboid(centre, u, v, [cx.length(), cz.length(), cy.length()]))
}
