//! A turn's closers (`seoul_roof_ribs_corner.thick`, `wedge`, `pad`, `closers`): the mitre wedge on the end standing
//! further back, and pads holding the gate's O or I where they lie off both pieces and the wedge.
//!
//! - The mitre wedge fills the notch between M's end plane and N's in the gate's own frame: its right angle on M's end
//!   plane at the outer side, one leg across the end to I, the other along M's outer line to N's end plane
//!   (`seoul_rows`' wedge: local +Y leg, local -Z leg, local +X its thickness along the pair's normal). Its thickness
//!   ([`thick`]) and reach across keep it inside the rib's depth. No wedge longer than either piece is laid.
//! - A pad stands on the nearest piece's or cap's face under the point, its full face's top edge through the point,
//!   `pad_size` across, along one of the face's [`PAD_WAYS`] ways ([`pad_ways`], their fixed order) and at most
//!   `pad_reach` of the piece's thinner side tall. The caller's chooser picks the first way that meets nothing
//!   ([`crate::joint::clear::PadClear`], by `keepout::first_clear`).

use geom::{Solid, Vec3};
use serde::{Deserialize, Serialize};

use crate::joint::bar::{Bar, Fill};
use crate::joint::corner::{Corner, corner};
use crate::joint::{JointError, JointRules, PAD_WAYS, Result, div, py_max, py_min};

/// The senses a pad runs along each of its face's axes: way `w` runs along axis `w / WAY_SENSES`, forward when
/// `w` is a multiple of it.
const WAY_SENSES: usize = 2;

/// A closer as a part lays it (`Shape` in the corner module): its centre, local +X and +Y, and its size along X, Z and
/// Y (`seoul_rows`' `sx`, `sy`, `sz`). The lattice lays closers as wedges and caps as boxes.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Shape {
    /// The centre.
    pub c: Vec3,
    /// Local +X.
    pub ex: Vec3,
    /// Local +Y.
    pub ey: Vec3,
    /// `(sx, sy, sz)`: along X, Z and Y.
    pub size: [f64; 3],
}

impl Shape {
    /// The box it lies in, as the gate reads it.
    #[must_use]
    pub fn bar(&self) -> Bar {
        Bar::part(self.c, self.ex, self.ey, self.size[0], self.size[1], self.size[2])
    }

    /// The wedge as a kernel solid.
    pub fn wedge_solid(&self) -> Result<Solid> {
        self.bar().wedge()
    }

    /// The box as a kernel solid.
    pub fn block_solid(&self) -> Result<Solid> {
        self.bar().block()
    }
}

/// A piece's section as two slabs: each cross axis and its half size (`_slabs`).
fn slabs(b: &Bar) -> [(Vec3, f64); 2] {
    [(b.axes[1], b.size[1] / 2.0), (b.axes[2], b.size[2] / 2.0)]
}

/// M's mitre wedge's thickness at corner `g`: the most that keeps its full reach across (`hw_m` either side of the
/// centre line) inside the slab of M's section standing nearest square to the pair's normal, and at least half M's
/// chord along the normal, so a turn about neither axis still takes a wedge.
pub fn thick(g: &Corner) -> Result<f64> {
    let [first, second] = slabs(&g.m);
    let (a, half) = if g.normal.dot(second.0).abs() > g.normal.dot(first.0).abs() {
        second
    } else {
        first
    };
    let mut chord: Option<f64> = None;
    for (ax, h) in slabs(&g.m) {
        let dot = g.normal.dot(ax);
        if dot != 0.0 {
            let c = h / dot.abs();
            chord = Some(chord.map_or(c, |least| py_min(least, c)));
        }
    }
    let chord = chord.ok_or(JointError::Empty("thick (chord)"))?;
    let full = div(
        2.0 * (half - g.hw_m * g.i_m.dot(a).abs()),
        g.normal.dot(a).abs(),
        "thick",
    )?;
    Ok(py_max(full, chord))
}

/// How far M's end stands back from the crossing.
#[must_use]
pub fn back(g: &Corner) -> f64 {
    (g.p - g.ends[0].point).dot(g.u)
}

/// How far the wedge may reach across M along `i_m` either side and keep its edges inside M's section.
fn within(g: &Corner, thickness: f64) -> f64 {
    let mut least = f64::INFINITY;
    let mut any = false;
    for (a, h) in slabs(&g.m) {
        let across = g.i_m.dot(a);
        if across != 0.0 {
            let lim = (h - thickness / 2.0 * g.normal.dot(a).abs()) / across.abs();
            least = if any { py_min(least, lim) } else { lim };
            any = true;
        }
    }
    least
}

/// The turn's mitre wedge on M's end at corner `g` (module doc); `None` when its reach across or its run to N's end
/// plane is the tolerance or less. An error where M's outer line runs parallel to N's end plane (a right angle).
pub fn wedge(g: &Corner, thickness: f64) -> Result<Option<Shape>> {
    let lim = within(g, thickness);
    let (lo, hi) = (py_max(-g.hw_m, -lim), py_min(g.hw_m, lim));
    if hi - lo <= g.tol {
        return Ok(None);
    }
    let corner_a = g.i + g.i_m * (lo - g.hw_m);
    let (e_n, u_n) = (g.ends[1].point, g.ends[1].run);
    let fill = div((e_n - corner_a).dot(u_n), g.u.dot(u_n), "wedge (fill)")?;
    if fill <= g.tol {
        return Ok(None);
    }
    Ok(Some(Shape {
        c: corner_a + (g.i_m * ((hi - lo) / 2.0) + g.u * (fill / 2.0)),
        ex: g.i_m.cross(g.u * -1.0),
        ey: g.i_m,
        size: [thickness, fill, hi - lo],
    }))
}

/// The pad holding point `p` off bar `b`'s nearest face (module doc), its full face running from `p` along `way`
/// (below [`PAD_WAYS`]: the face's first axis, then its second, each way); `None` when `p` lies within `tol` of `b`.
/// An error for a way of [`PAD_WAYS`] or more.
pub fn pad(b: &Bar, p: Vec3, size: f64, tol: f64, way: usize) -> Result<Option<Shape>> {
    if way >= PAD_WAYS {
        return Err(JointError::BadWay(way));
    }
    if b.dist_to(p, false)? <= tol {
        return Ok(None);
    }
    let q = p - b.c;
    let out: [f64; 3] = std::array::from_fn(|i| q.dot(b.axes[i]).abs() - b.size[i] / 2.0);
    let mut k = 0;
    for i in 1..out.len() {
        if out[i] > out[k] {
            k = i;
        }
    }
    let up = b.axes[k] * if q.dot(b.axes[k]) > 0.0 { 1.0 } else { -1.0 };
    let mut along = (0..b.axes.len()).filter(|&i| i != k).map(|i| b.axes[i]);
    let face_axis = along.nth(way / WAY_SENSES).ok_or(JointError::BadWay(way))?;
    let run = face_axis * if way.is_multiple_of(WAY_SENSES) { 1.0 } else { -1.0 };
    Ok(Some(Shape {
        c: p + (up * (-out[k] / 2.0) + run * (size / 2.0)),
        ex: run.cross(up),
        ey: up,
        size: [size, size, out[k]],
    }))
}

/// The pad's candidate ways holding `p` off `b`, in their fixed order (way 0 to [`PAD_WAYS`] - 1); empty when `p` lies
/// within `tol` of `b`.
pub fn pad_ways(b: &Bar, p: Vec3, size: f64, tol: f64) -> Result<Vec<Shape>> {
    let mut ways = Vec::with_capacity(PAD_WAYS);
    for way in 0..PAD_WAYS {
        if let Some(s) = pad(b, p, size, tol, way)? {
            ways.push(s);
        }
    }
    Ok(ways)
}

/// The first of `items` with the least `key`, as Python's `min(items, key=...)` picks it.
fn first_least<T: Copy>(items: &[T], key: impl Fn(&T) -> Result<f64>) -> Result<Option<T>> {
    let mut best: Option<(T, f64)> = None;
    for item in items {
        let k = key(item)?;
        if best.is_none_or(|(_, least)| k < least) {
            best = Some((*item, k));
        }
    }
    Ok(best.map(|(item, _)| item))
}

/// The gate's corners between `m` and `n`, from each one's end.
fn corners(m: &Bar, n: &Bar, rules: &JointRules) -> Result<Vec<Corner>> {
    let mut got = Vec::new();
    for (a, b) in [(m, n), (n, m)] {
        if let Some(g) = corner(a, b, rules.tol, rules.section)? {
            got.push(g);
        }
    }
    Ok(got)
}

/// The wedges closing the turn between bars `m` and `n` under the gate's corner measure (module doc): the mitre wedge,
/// shaped on `m` and `n` at their full ends, then the pads for O or I where the gate finds them off both pieces as
/// `written` (as the plan holds them; `m` and `n` when `None`) with the turn's caps (`held`) and the closers laid so
/// far as solids. `choose(candidates, laid)` returns the index of the first candidate pad (in way order, each within
/// the reach) that meets none of the turn's parts, or `None`; none when the gate reads no corner there.
pub fn closers<F>(
    m: &Bar,
    n: &Bar,
    rules: &JointRules,
    written: Option<(&Bar, &Bar)>,
    held: &[Bar],
    mut choose: F,
) -> Result<Vec<Shape>>
where
    F: FnMut(&[Shape], &[Shape]) -> Result<Option<usize>>,
{
    let got = corners(m, n, rules)?;
    if got.is_empty() {
        return Ok(Vec::new());
    }
    let mut thickness = thick(&got[0])?;
    for g in &got[1..] {
        thickness = py_min(thickness, thick(g)?);
    }
    if thickness <= rules.tol {
        return Ok(Vec::new());
    }
    let mut furthest = got[0];
    for g in &got[1..] {
        if back(g) > back(&furthest) {
            furthest = *g;
        }
    }
    let mut out: Vec<Shape> = wedge(&furthest, thickness)?
        .filter(|w| w.size[1] <= py_min(m.size[0], n.size[0]))
        .into_iter()
        .collect();
    let mut solids: Vec<Fill> = held.iter().map(|b| Fill::block(*b)).collect();
    solids.extend(out.iter().map(|w| Fill::wedge(w.bar())));
    let (mw, nw) = written.unwrap_or((m, n));
    let thinner = py_min(mw.size[1], mw.size[2]) * rules.pad_reach;
    for g in corners(mw, nw, rules)? {
        for point in [g.o, g.i] {
            if g.gap(&solids)? <= rules.tol {
                break;
            }
            if py_min(mw.dist_to(point, false)?, nw.dist_to(point, false)?) <= rules.tol
                || filled(&solids, point, rules.tol)?
            {
                continue;
            }
            let near: Vec<Bar> = [*mw, *nw].into_iter().chain(held.iter().copied()).collect();
            let Some(near) = first_least(&near, |b| b.dist_to(point, false))? else {
                continue;
            };
            let fit: Vec<Shape> = pad_ways(&near, point, rules.pad_size, rules.tol)?
                .into_iter()
                .filter(|x| x.size[2] <= thinner)
                .collect();
            if let Some(pick) = choose(&fit, &out)? {
                let laid = *fit.get(pick).ok_or(JointError::Empty("closers (the chooser's pick)"))?;
                out.push(laid);
                solids.push(Fill::wedge(laid.bar()));
            }
        }
    }
    Ok(out)
}

/// Whether any of `solids` fills `p` within `tol`.
fn filled(solids: &[Fill], p: Vec3, tol: f64) -> Result<bool> {
    for s in solids {
        if s.fills(p, tol)? {
            return Ok(true);
        }
    }
    Ok(false)
}

/// A chooser that takes the first candidate (the Python's `closers` with no clear test).
pub fn first_way(candidates: &[Shape], _laid: &[Shape]) -> Result<Option<usize>> {
    Ok((!candidates.is_empty()).then_some(0))
}
