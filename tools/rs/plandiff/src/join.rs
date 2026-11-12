//! Joining touching blocks inside an element, as `studio/context/seoul_rows_compact.py`'s step 4 joins rows: two
//! blocks with the same finish, flags and rotation that meet face to face along one of their own axes (gap or overlap
//! at most [`JOIN_GAP`]) with the same size and the same position, within the lattice's quantum, on the other two
//! become one block spanning both, at the earlier block's position moved along that axis to the union's middle,
//! repeated until nothing joins (the Python `_Joiner`, ported pass for pass).
//!
//! What differs from the Python: the join stays inside an element, where the Python's stays inside a chunk model and a
//! `Spec.ranges` entry, which a [`Part`] doesn't carry; and no part is protected (the Python leaves rows other keys name,
//! seats and moving models alone), since the diff only counts. Rows with the same angles have the same rotation, so
//! the rotation (to a billionth) stands in for the Python's equal angles.

use std::collections::BTreeMap;

use geom::lattice::MILLI;
use geom::{Milli, Vec3};

use crate::EPS;
use crate::part::{Part, Shape};

/// Studs: the most two joined pieces' faces stand apart, or overlap (`JOIN_GAP`, `seoul_rows_compact.py`).
pub const JOIN_GAP: f64 = 0.01;
/// The rotation key's resolution: a rotation's entries times this, rounded (entries are at most 1, so it fits).
const ROTATION_KEY_SCALE: f64 = 1e9;

/// A joined block: its geometry and the parts it spans.
#[derive(Clone, Debug)]
pub(crate) struct Joined {
    /// The block (the earliest piece's part with the joined centre and size).
    pub part: Part,
    /// The earliest piece's index in the plan's parts.
    pub base: usize,
    /// The pieces' indices in the plan's parts, ascending.
    pub pieces: Vec<usize>,
}

/// One block being joined (the Python `_Piece`).
struct Piece {
    /// The earliest part among its pieces.
    base: usize,
    /// Its centre.
    centre: Vec3,
    /// Its size along `u`, `v` and `w`.
    size: [f64; 3],
    /// Every part it spans.
    members: Vec<usize>,
    /// Whether it is still a piece (false once joined into another).
    alive: bool,
}

/// One join group's pieces and their shared axes (the Python `_Joiner`).
struct Joiner {
    pieces: Vec<Piece>,
    axes: [Vec3; 3],
    quantum: f64,
}

/// The two other axes of each axis, in the Python's order (`[a for a in range(3) if a != k]`).
const OTHER_AXES: [(usize, usize); 3] = [(1, 2), (0, 2), (0, 1)];

/// The join key of a block: finish, flags and rotation (to [`ROTATION_KEY_SCALE`]).
type JoinKey<'p> = (&'p str, &'p str, [i64; 9]);

/// `parts` (one element's, by their indices in the plan) with their touching blocks joined; every other part as it is.
/// Output order: by base index.
pub(crate) fn join(parts: &[Part], indices: &[usize]) -> Vec<Joined> {
    let mut groups: BTreeMap<JoinKey<'_>, Vec<usize>> = BTreeMap::new();
    let mut out: Vec<Joined> = Vec::with_capacity(indices.len());
    for &i in indices {
        let Some(p) = parts.get(i) else { continue };
        if p.shape == Shape::Block {
            groups.entry(join_key(p)).or_default().push(i);
        } else {
            out.push(Joined {
                part: p.clone(),
                base: i,
                pieces: vec![i],
            });
        }
    }
    for members in groups.into_values() {
        out.extend(Joiner::new(parts, &members).run(parts));
    }
    out.sort_by_key(|j| j.base);
    out
}

/// A block's join key.
fn join_key(p: &Part) -> JoinKey<'_> {
    let mut rot = [0i64; 9];
    for (k, slot) in rot.iter_mut().enumerate() {
        let value = p.frame.rotation.rows[k / 3][k % 3];
        // A rotation entry is within [-1, 1], so the scaled value is far inside i64's range.
        #[allow(clippy::cast_possible_truncation)]
        let scaled = (value * ROTATION_KEY_SCALE).round() as i64;
        *slot = scaled;
    }
    (p.finish.as_str(), p.flags.as_str(), rot)
}

impl Joiner {
    /// The group's pieces, its axes the first member's.
    fn new(parts: &[Part], members: &[usize]) -> Self {
        let pieces = members
            .iter()
            .filter_map(|&i| parts.get(i).map(|p| (i, p)))
            .map(|(i, p)| Piece {
                base: i,
                centre: p.frame.position,
                size: p.size.to_array(),
                members: vec![i],
                alive: true,
            })
            .collect();
        let axes = members
            .first()
            .and_then(|&i| parts.get(i))
            .map_or([Vec3::X, Vec3::Y, Vec3::Z], |p| p.frame.axes());
        #[allow(clippy::cast_precision_loss)]
        let quantum = 1.0 / MILLI as f64;
        Self { pieces, axes, quantum }
    }

    /// A piece's position along axis `a`.
    fn u(&self, piece: usize, a: usize) -> f64 {
        self.pieces[piece].centre.dot(self.axes[a])
    }

    /// Joins until nothing joins; returns the joined blocks and the untouched ones.
    fn run(mut self, parts: &[Part]) -> Vec<Joined> {
        let mut changed = true;
        while changed {
            changed = false;
            for k in 0..3 {
                changed |= self.pass(k);
            }
        }
        self.pieces
            .into_iter()
            .filter(|p| p.alive)
            .filter_map(|p| {
                let mut part = parts.get(p.base)?.clone();
                part.frame.position = p.centre;
                part.size = Vec3::new(p.size[0], p.size[1], p.size[2]);
                Some(Joined {
                    part,
                    base: p.base,
                    pieces: p.members,
                })
            })
            .collect()
    }

    /// One pass along axis `k`; whether anything joined.
    fn pass(&mut self, k: usize) -> bool {
        let (j, l) = OTHER_AXES[k];
        let mut by_size: BTreeMap<(i64, i64), Vec<usize>> = BTreeMap::new();
        for (i, p) in self.pieces.iter().enumerate().filter(|(_, p)| p.alive) {
            by_size
                .entry((lattice(p.size[j]), lattice(p.size[l])))
                .or_default()
                .push(i);
        }
        let mut joined = false;
        for same in by_size.into_values() {
            for across in self.clusters(same, j) {
                for line in self.clusters(across, l) {
                    joined |= self.walk(line, k, j, l);
                }
            }
        }
        joined
    }

    /// The pieces split where their positions on axis `a` step by more than the quantum (single linkage).
    fn clusters(&self, mut pieces: Vec<usize>, a: usize) -> Vec<Vec<usize>> {
        pieces.sort_by(|&x, &y| {
            self.u(x, a)
                .total_cmp(&self.u(y, a))
                .then(self.pieces[x].base.cmp(&self.pieces[y].base))
        });
        let mut out: Vec<Vec<usize>> = Vec::new();
        let mut last: Option<f64> = None;
        for p in pieces {
            let v = self.u(p, a);
            match (last, out.last_mut()) {
                (Some(prev), Some(cur)) if v - prev <= self.quantum + EPS => cur.push(p),
                _ => out.push(vec![p]),
            }
            last = Some(v);
        }
        out
    }

    /// Joins along one line of pieces, in order along axis `k`; whether anything joined.
    fn walk(&mut self, mut line: Vec<usize>, k: usize, j: usize, l: usize) -> bool {
        if line.len() < 2 {
            return false;
        }
        line.sort_by(|&x, &y| {
            self.u(x, k)
                .total_cmp(&self.u(y, k))
                .then(self.pieces[x].base.cmp(&self.pieces[y].base))
        });
        let mut joined = false;
        let mut cur = line[0];
        for &next in &line[1..] {
            if self.touch(cur, next, k, j, l) {
                self.merge(cur, next, k);
                joined = true;
            } else {
                cur = next;
            }
        }
        joined
    }

    /// Whether `a` and `b` meet face to face along `k`, aligned on `j` and `l`.
    fn touch(&self, a: usize, b: usize, k: usize, j: usize, l: usize) -> bool {
        let gap = (self.u(b, k) - self.pieces[b].size[k] / 2.0) - (self.u(a, k) + self.pieces[a].size[k] / 2.0);
        if gap.abs() > JOIN_GAP + EPS {
            return false;
        }
        [j, l]
            .iter()
            .all(|&x| (self.u(a, x) - self.u(b, x)).abs() <= self.quantum + EPS)
    }

    /// `b` joined into `a` (kept in `a`'s slot): the earlier base's centre moved along `k` to the union's middle.
    fn merge(&mut self, a: usize, b: usize, k: usize) {
        let lo = (self.u(a, k) - self.pieces[a].size[k] / 2.0).min(self.u(b, k) - self.pieces[b].size[k] / 2.0);
        let hi = (self.u(a, k) + self.pieces[a].size[k] / 2.0).max(self.u(b, k) + self.pieces[b].size[k] / 2.0);
        let first = if self.pieces[a].base < self.pieces[b].base {
            a
        } else {
            b
        };
        let shift = (lo + hi) / 2.0 - self.u(first, k);
        let centre = self.pieces[first].centre + self.axes[k] * shift;
        let base = self.pieces[first].base;
        let taken = std::mem::take(&mut self.pieces[b].members);
        self.pieces[b].alive = false;
        let piece = &mut self.pieces[a];
        piece.centre = centre;
        piece.size[k] = hi - lo;
        piece.base = base;
        piece.members.extend(taken);
        piece.members.sort_unstable();
    }
}

/// A size on the lattice, for grouping equal sizes (a size off the lattice's range groups alone).
fn lattice(v: f64) -> i64 {
    Milli::from_f64(v).map_or(i64::MIN, |m| m.0)
}
