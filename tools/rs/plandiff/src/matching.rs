//! Matching one element's parts in A with its parts in B. Parts match only inside their (shape, finish) group and only
//! when their size keys agree within [`SIZE_TOL`](crate::SIZE_TOL). Four stages, each on what the ones before left:
//!
//! 1. **Exact:** parts with the same signature (size key and characteristic points on the lattice) pair up, in index
//!    order, as multisets. A part present unchanged on both sides is never reported.
//! 2. **Near:** the greedy pass (below) over pairs whose centres lie within [`MOVE_TOL`].
//! 3. **Shift:** a whole element (or a piece of one) moved rigidly. From up to [`SHIFT_ANCHORS`] unmatched parts in A,
//!    each of its [`SHIFT_CANDIDATES`] nearest compatible parts in B proposes a translation; the translation that carries
//!    the most unmatched parts of A onto a compatible unmatched part of B (within [`SHIFT_TOL`]) is applied when it
//!    carries at least [`SHIFT_MIN_PARTS`]. This keeps a shifted grid of like parts from pairing with its neighbours.
//! 4. **Far:** the greedy pass over pairs whose centres lie within [`NEAR_RADIUS`], then within each part's own match
//!    radius ([`MATCH_RADIUS`], or half its longest extent when that is more).
//!
//! **The greedy pass** takes every compatible pair whose centres lie within the stage's radius in ascending cost, the
//! solid's shift between the two (the Hausdorff distance of their characteristic points, which for parts of one
//! orientation is at most their centres' distance), ties by centre distance, then A's index, then B's; it keeps a pair
//! when both parts are still free. The cost is the solid's shift, not the centre's, so two like parts crossing at one
//! centre (a brace's two members) each keep their own orientation's partner. Each stage's result is greedy-stable over
//! its pairs: no pair left apart costs less than either part's own pair (an unmatched part counting as infinitely
//! dear). It minimises no total; the guarantee is that one, plus stage 1's.
//!
//! A spatial grid ([`spatial::Grid3`], cells [`MATCH_RADIUS`] on a side) over B's unmatched
//! centres answers every query, so a stage costs about its unmatched parts times their neighbours.

use geom::{Aabb3, Vec3};
use spatial::Grid3;

use crate::error::Result;
use crate::placed::{Placed, Signature};
use crate::{EPS, MATCH_RADIUS, MOVE_TOL};

/// Studs: the far stage's first radius, before each part's own.
pub const NEAR_RADIUS: f64 = 1.0;
/// Studs: how near a shifted part's centre must land to a part of B.
pub const SHIFT_TOL: f64 = 0.01;
/// The fewest parts a shift must carry to be applied.
pub const SHIFT_MIN_PARTS: usize = 3;
/// The unmatched parts of A tried in turn as a shift's anchor before the stage gives up.
pub const SHIFT_ANCHORS: usize = 4;
/// The nearest compatible parts of B each anchor proposes a shift to.
pub const SHIFT_CANDIDATES: usize = 8;

/// One element's matching: pairs (A's and B's indices in their placed lists), and the unmatched of each side.
#[derive(Debug, Default)]
pub(crate) struct Matching {
    pub pairs: Vec<(usize, usize)>,
    pub removed: Vec<usize>,
    pub added: Vec<usize>,
}

/// The state of one element's matching: indices are local (into `ia` and `ib`).
struct Matcher<'p> {
    a: &'p [Placed],
    b: &'p [Placed],
    ia: &'p [usize],
    ib: &'p [usize],
    taken_a: Vec<bool>,
    taken_b: Vec<bool>,
    pairs: Vec<(usize, usize)>,
    grid: Option<Grid3<usize>>,
}

/// Matches one element: `ia` and `ib` are its parts' indices in `a` and `b`, ascending.
pub(crate) fn match_element(a: &[Placed], ia: &[usize], b: &[Placed], ib: &[usize]) -> Result<Matching> {
    let mut m = Matcher {
        a,
        b,
        ia,
        ib,
        taken_a: vec![false; ia.len()],
        taken_b: vec![false; ib.len()],
        pairs: Vec::new(),
        grid: None,
    };
    m.exact()?;
    if m.taken_a.iter().any(|t| !t) && m.taken_b.iter().any(|t| !t) {
        m.build_grid()?;
        m.greedy(Some(MOVE_TOL))?;
        m.shift()?;
        m.greedy(Some(NEAR_RADIUS))?;
        m.greedy(None)?;
    }
    let removed = (0..ia.len()).filter(|&l| !m.taken_a[l]).map(|l| ia[l]).collect();
    let added = (0..ib.len()).filter(|&l| !m.taken_b[l]).map(|l| ib[l]).collect();
    let mut pairs = m.pairs;
    pairs.sort_unstable();
    Ok(Matching { pairs, removed, added })
}

impl Matcher<'_> {
    fn pa(&self, la: usize) -> &Placed {
        &self.a[self.ia[la]]
    }

    fn pb(&self, lb: usize) -> &Placed {
        &self.b[self.ib[lb]]
    }

    fn take(&mut self, la: usize, lb: usize) {
        self.taken_a[la] = true;
        self.taken_b[lb] = true;
        self.pairs.push((self.ia[la], self.ib[lb]));
    }

    /// Stage 1: equal (group, signature) pairs, walked in sorted order.
    fn exact(&mut self) -> Result<()> {
        let keyed = |placed: &[Placed], idx: &[usize]| -> Result<Vec<(usize, Signature, usize)>> {
            let mut out = Vec::with_capacity(idx.len());
            for (l, &i) in idx.iter().enumerate() {
                out.push((placed[i].group, placed[i].signature()?, l));
            }
            out.sort_unstable();
            Ok(out)
        };
        let ka = keyed(self.a, self.ia)?;
        let kb = keyed(self.b, self.ib)?;
        let (mut x, mut y) = (0, 0);
        while let (Some(p), Some(q)) = (ka.get(x), kb.get(y)) {
            match (p.0, &p.1).cmp(&(q.0, &q.1)) {
                std::cmp::Ordering::Less => x += 1,
                std::cmp::Ordering::Greater => y += 1,
                std::cmp::Ordering::Equal => {
                    self.take(p.2, q.2);
                    x += 1;
                    y += 1;
                }
            }
        }
        Ok(())
    }

    /// The grid over B's unmatched centres.
    fn build_grid(&mut self) -> Result<()> {
        let mut grid = Grid3::new(MATCH_RADIUS)?;
        for lb in (0..self.ib.len()).filter(|&l| !self.taken_b[l]) {
            let c = self.pb(lb).centre;
            grid.insert(lb, Aabb3::new(c, c)?)?;
        }
        self.grid = Some(grid);
        Ok(())
    }

    /// B's free compatible parts within `r` of `at`, each with its distance, compatible with A's part `la`.
    fn near(&self, la: usize, at: Vec3, r: f64) -> Result<Vec<(f64, usize)>> {
        let Some(grid) = &self.grid else { return Ok(Vec::new()) };
        let reach = Vec3::new(r, r, r);
        let pa = self.pa(la);
        let mut out = Vec::new();
        for lb in grid.query(&Aabb3::new(at - reach, at + reach)?)? {
            if self.taken_b[lb] || !pa.compatible(self.pb(lb)) {
                continue;
            }
            let d = self.pb(lb).centre.distance(at);
            if d <= r + EPS {
                out.push((d, lb));
            }
        }
        Ok(out)
    }

    /// A greedy stage: radius `limit` capped by each part's own, or each part's own when `None`.
    fn greedy(&mut self, limit: Option<f64>) -> Result<()> {
        let mut edges: Vec<(f64, f64, usize, usize)> = Vec::new();
        for la in (0..self.ia.len()).filter(|&l| !self.taken_a[l]) {
            let pa = self.pa(la);
            let r = limit.map_or(pa.radius, |l| l.min(pa.radius));
            for (d, lb) in self.near(la, pa.centre, r)? {
                edges.push((pa.shape_shift(self.pb(lb)), d, la, lb));
            }
        }
        edges.sort_by(|x, y| {
            x.0.total_cmp(&y.0)
                .then(x.1.total_cmp(&y.1))
                .then(x.2.cmp(&y.2))
                .then(x.3.cmp(&y.3))
        });
        for (_, _, la, lb) in edges {
            if !self.taken_a[la] && !self.taken_b[lb] {
                self.take(la, lb);
            }
        }
        Ok(())
    }

    /// Stage 3 (module doc).
    fn shift(&mut self) -> Result<()> {
        let free = |taken: &[bool]| taken.iter().filter(|t| !**t).count();
        let anchors: Vec<usize> = (0..self.ia.len()).filter(|&l| !self.taken_a[l]).collect();
        let mut tried = 0;
        for la in anchors {
            if free(&self.taken_a) < SHIFT_MIN_PARTS || free(&self.taken_b) < SHIFT_MIN_PARTS {
                break;
            }
            if self.taken_a[la] {
                continue;
            }
            if tried >= SHIFT_ANCHORS {
                break;
            }
            tried += 1;
            let pa = self.pa(la);
            let mut candidates = self.near(la, pa.centre, pa.radius)?;
            candidates.sort_by(|x, y| x.0.total_cmp(&y.0).then(x.1.cmp(&y.1)));
            let mut best: Option<(usize, f64, Vec3)> = None;
            for &(d, lb) in candidates.iter().take(SHIFT_CANDIDATES) {
                let t = self.pb(lb).centre - pa.centre;
                let count = self.carried(t)?;
                if best.is_none_or(|(n, bd, _)| count > n || (count == n && d < bd)) {
                    best = Some((count, d, t));
                }
            }
            if let Some((count, _, t)) = best
                && count >= SHIFT_MIN_PARTS
            {
                self.apply(t)?;
                tried = 0;
            }
        }
        Ok(())
    }

    /// The free parts of A that translation `t` carries onto a free compatible part of B.
    fn carried(&self, t: Vec3) -> Result<usize> {
        let mut n = 0;
        for la in (0..self.ia.len()).filter(|&l| !self.taken_a[l]) {
            if !self.near(la, self.pa(la).centre + t, SHIFT_TOL)?.is_empty() {
                n += 1;
            }
        }
        Ok(n)
    }

    /// Pairs each free part of A, in order, with the free compatible part of B where `t` carries it whose solid it
    /// lands nearest (the shifted solid's shift, then the centre's distance, then B's index).
    fn apply(&mut self, t: Vec3) -> Result<()> {
        for la in 0..self.ia.len() {
            if self.taken_a[la] {
                continue;
            }
            let pa = self.pa(la);
            let hits = self.near(la, pa.centre + t, SHIFT_TOL)?;
            let cost = |&(d, lb): &(f64, usize)| (pa.shape_shift_by(self.pb(lb), t), d, lb);
            let best = hits
                .iter()
                .map(cost)
                .min_by(|x, y| x.0.total_cmp(&y.0).then(x.1.total_cmp(&y.1)).then(x.2.cmp(&y.2)));
            if let Some((_, _, lb)) = best {
                self.take(la, lb);
            }
        }
        Ok(())
    }
}
