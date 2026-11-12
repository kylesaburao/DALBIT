//! Boxes (`boxW`, `fbox`): a unit cube under a three.js matrix becomes one part at the matrix's translation, its sizes
//! the column norms, its frame the normalized columns (a sheared matrix is an error). Boxes of one material whose
//! matrices agree within [`COINCIDENT`] are one part (NEEDLE's two piers per course vertex, one drawn from each face).
//! A box cut into samples ([`parts`], a chamfer line that plays with the show) is that part cut across its upright axis
//! into equal parts no longer than the sample, bottom up (`seoul_towerkit_show.py`'s `chamfer_nodes`): the parts abut
//! on the cuts, end face to end face, so no two share a face plane facing one way over any area.

use geom::Vec3;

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
/// A length in samples is rounded up past this float noise only (`seoul_towerkit_show.py`'s `SAMPLE_EPS`), so a line
/// of exactly two samples' length is two.
pub const SAMPLE_EPS: f64 = 1e-9;
/// A half.
const HALF: f64 = 0.5;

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

/// The unit cube's eight corners under a box's matrix `m` (three.js column-major), in the study's frame (the study's
/// boxes are unit cubes under their matrix).
pub fn corners(m: &[f64; 16]) -> [[f64; 3]; 8] {
    let mut out = [[0.0; 3]; 8];
    for (k, c) in out.iter_mut().enumerate() {
        let s = [(k >> 2) & 1, (k >> 1) & 1, k & 1].map(|b| if b == 0 { -HALF } else { HALF });
        *c =
            std::array::from_fn(|r| m[r] * s[0] + m[COLUMN + r] * s[1] + m[2 * COLUMN + r] * s[2] + m[TRANSLATION + r]);
    }
    out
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

/// The parts a line `length` long is cut into at `sample` per part: `ceil(length / sample)`, past [`SAMPLE_EPS`], and at
/// least one.
pub fn samples(length: f64, sample: f64) -> usize {
    let n = (length / sample - SAMPLE_EPS).ceil();
    // A finite positive count; the cast saturates, and a line has far fewer samples than usize holds.
    if n.is_finite() && n > 1.0 { n as usize } else { 1 }
}

/// The part's upright axis: the index of its axis nearest the vertical, and that axis turned to point up.
pub fn upright(s: &Solid) -> (usize, Vec3) {
    let k = (0..s.axes.len())
        .max_by(|&a, &b| s.axes[a].z.abs().total_cmp(&s.axes[b].z.abs()))
        .unwrap_or(0);
    let axis = s.axes[k];
    (k, if axis.z < 0.0 { -axis } else { axis })
}

/// The box's parts: its part ([`solid`]), or with `sample` that part cut across its upright axis ([`upright`]) into
/// [`samples`] equal parts, bottom up (the module doc). A `sample` that isn't a positive length is an error.
pub fn parts(b: &StudyBox, place: &Placement, sample: Option<f64>) -> Result<Vec<Solid>> {
    let whole = solid(b, place)?;
    let Some(sample) = sample else {
        return Ok(vec![whole]);
    };
    if !(sample.is_finite() && sample > 0.0) {
        return Err(LowerError::Degenerate {
            tag: b.tag,
            what: "a show sample length",
        });
    }
    let (k, up) = upright(&whole);
    let length = whole.size[k];
    let n = samples(length, sample);
    if n == 1 {
        return Ok(vec![whole]);
    }
    let step = length / n as f64;
    let mut size = whole.size;
    size[k] = step;
    Ok((0..n)
        .map(|i| Solid {
            centre: whole.centre + up * ((i as f64 + HALF) * step - length * HALF),
            size,
            ..whole
        })
        .collect())
}
