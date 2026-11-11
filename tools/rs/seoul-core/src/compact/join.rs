//! The join step (`seoul_rows_compact` step 4, `_Joiner`): boxes of one group (same finish, flags, model and angles)
//! that meet face to face along one of their own axes (gap or overlap at most JOIN_GAP) with the same size and
//! position, within the quantum, on the other two, joined into one at the earlier row's position, repeated until
//! nothing joins.

use std::collections::BTreeMap;

use crate::compact::EPS;
use crate::compact::hidden::{CRow, dot};
use crate::rows::geometry::AXIS_SIZE;
use crate::tolerance::JOIN_GAP;

/// The rounding quantum, studs (`10 ** -DIGITS`, the lattice's step).
pub const QUANTUM: f64 = 0.001;

/// A box being joined (`_Piece`): its base row (the earliest of its pieces), centre, sizes on the local axes and
/// every row it spans.
#[derive(Clone, Debug)]
pub struct Piece {
    /// The base row's position in the row list.
    pub base: usize,
    /// The base row's index.
    pub base_index: usize,
    /// The centre (plan).
    pub centre: [f64; 3],
    /// The sizes along local X, Y, Z (sx, sz, sy).
    pub size: [f64; 3],
    /// The rows' indices, sorted.
    pub members: Vec<usize>,
}

/// One join group's pieces and its shared axes (`_Joiner`).
pub struct Joiner {
    /// The pieces.
    pub pieces: Vec<Piece>,
    /// The axes.
    pub axes: [[f64; 3]; 3],
}

impl Joiner {
    /// The joiner of rows at positions `at` of `rows` (the first one's frame gives the axes).
    #[must_use]
    pub fn new(rows: &[CRow], at: &[usize]) -> Self {
        let axes = at.first().map_or([[0.0; 3]; 3], |&i| rows[i].frame().1);
        let pieces = at
            .iter()
            .map(|&i| {
                let r = &rows[i];
                let s = r.part.size_f64();
                Piece {
                    base: i,
                    base_index: r.index,
                    centre: r.part.centre_f64(),
                    size: AXIS_SIZE.map(|c| s[c]),
                    members: vec![r.index],
                }
            })
            .collect();
        Self { pieces, axes }
    }

    /// The piece's position along axis `a`.
    #[must_use]
    pub fn u(&self, p: &Piece, a: usize) -> f64 {
        dot(p.centre, self.axes[a])
    }

    /// Joins until nothing joins; returns the pieces.
    pub fn run(mut self) -> Vec<Piece> {
        let mut changed = true;
        while changed {
            changed = false;
            for k in 0..3 {
                changed |= self.pass(k);
            }
        }
        self.pieces
    }

    /// One pass along axis k.
    fn pass(&mut self, k: usize) -> bool {
        let others: Vec<usize> = (0..3).filter(|a| *a != k).collect();
        let (j, l) = (others[0], others[1]);
        let mut by_size: BTreeMap<(u64, u64), Vec<usize>> = BTreeMap::new();
        for (i, p) in self.pieces.iter().enumerate() {
            by_size
                .entry((p.size[j].to_bits(), p.size[l].to_bits()))
                .or_default()
                .push(i);
        }
        let mut gone = vec![false; self.pieces.len()];
        let mut any = false;
        for same in by_size.values() {
            for across in self.clusters(same, j) {
                for line in self.clusters(&across, l) {
                    any |= self.walk(&line, k, j, l, &mut gone);
                }
            }
        }
        if any {
            let mut i = 0;
            self.pieces.retain(|_| {
                i += 1;
                !gone[i - 1]
            });
        }
        any
    }

    /// The pieces split where their positions on axis a step by more than the quantum.
    fn clusters(&self, pieces: &[usize], a: usize) -> Vec<Vec<usize>> {
        let mut ordered = pieces.to_vec();
        ordered.sort_by(|x, y| self.order(*x, *y, a));
        let mut out: Vec<Vec<usize>> = Vec::new();
        let mut last: Option<f64> = None;
        for p in ordered {
            let v = self.u(&self.pieces[p], a);
            match (last, out.last_mut()) {
                (Some(prev), Some(cur)) if v - prev <= QUANTUM + EPS => cur.push(p),
                _ => out.push(vec![p]),
            }
            last = Some(v);
        }
        out
    }

    /// Pieces ordered by position on axis a, then base index.
    fn order(&self, x: usize, y: usize, a: usize) -> std::cmp::Ordering {
        let (px, py) = (&self.pieces[x], &self.pieces[y]);
        self.u(px, a)
            .total_cmp(&self.u(py, a))
            .then(px.base_index.cmp(&py.base_index))
    }

    /// Joins consecutive touching pieces of a line along k.
    fn walk(&mut self, line: &[usize], k: usize, j: usize, l: usize, gone: &mut [bool]) -> bool {
        if line.len() < 2 {
            return false;
        }
        let mut line = line.to_vec();
        line.sort_by(|x, y| self.order(*x, *y, k));
        let mut cur = line[0];
        let mut any = false;
        for &nxt in &line[1..] {
            if self.touch(cur, nxt, k, j, l) {
                self.merge(cur, nxt, k);
                gone[nxt] = true;
                any = true;
            } else {
                cur = nxt;
            }
        }
        any
    }

    fn touch(&self, a: usize, b: usize, k: usize, j: usize, l: usize) -> bool {
        let (pa, pb) = (&self.pieces[a], &self.pieces[b]);
        let gap = (self.u(pb, k) - pb.size[k] / 2.0) - (self.u(pa, k) + pa.size[k] / 2.0);
        if gap.abs() > JOIN_GAP + EPS {
            return false;
        }
        [j, l]
            .iter()
            .all(|&x| (self.u(pa, x) - self.u(pb, x)).abs() <= QUANTUM + EPS)
    }

    /// b joined into a's slot: the earlier base's centre moved along k to the union's.
    fn merge(&mut self, a: usize, b: usize, k: usize) {
        let (pa, pb) = (&self.pieces[a], &self.pieces[b]);
        let lo = (self.u(pa, k) - pa.size[k] / 2.0).min(self.u(pb, k) - pb.size[k] / 2.0);
        let hi = (self.u(pa, k) + pa.size[k] / 2.0).max(self.u(pb, k) + pb.size[k] / 2.0);
        let first = if pa.base_index < pb.base_index { pa } else { pb };
        let shift = (lo + hi) / 2.0 - self.u(first, k);
        let axis = self.axes[k];
        let centre = [0, 1, 2].map(|c| first.centre[c] + axis[c] * shift);
        let (base, base_index) = (first.base, first.base_index);
        let mut members = pa.members.clone();
        members.extend(&pb.members);
        members.sort_unstable();
        let p = &mut self.pieces[a];
        p.centre = centre;
        p.size[k] = hi - lo;
        p.base = base;
        p.base_index = base_index;
        p.members = members;
    }
}
