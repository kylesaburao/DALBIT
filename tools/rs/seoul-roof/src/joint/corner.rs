//! The gate's corner between two bars (`seoul_roof_ribs_corner.corner`, mirroring `Kit.Joint.audit`'s "corner"): two
//! members meeting at an angle, M's end at the crossing P of their centre lines (the middle of their closest points).
//! Across M toward N's body runs `i_m`, across N toward M's runs `i_n`; each member's half reach along that direction
//! is its box's support. The outer corner O is where the outer faces meet, the inner corner I where the inner faces
//! meet. The gap is open where an end stops short of I's line across it (probed half way along the shortfall), or
//! where O or I lies more than the tolerance from both members; a probe point inside a filling solid is met.
//!
//! A turn whose reach square to the run in the pair's plane, times its sine, is within the tolerance times
//! `1 + cos` is no corner ([`snaps`]): the gate reads the two as one straight run.

use geom::Vec3;

use crate::joint::bar::{Bar, Fill};
use crate::joint::{Result, across, div, py_max, py_min};

/// One end at the corner: its end point, its outward run, and how far it stops short of I's line across it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct End {
    /// The end point (on the centre line).
    pub point: Vec3,
    /// Its outward run.
    pub run: Vec3,
    /// How far it stops short of I's line.
    pub short: f64,
}

/// The gate's corner from M's end at the crossing.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Corner {
    /// The bar whose end is measured (Python `M`).
    pub m: Bar,
    /// The other bar (Python `N`).
    pub n: Bar,
    /// The gate's tolerance.
    pub tol: f64,
    /// The crossing (Python `P`).
    pub p: Vec3,
    /// The outer corner (Python `O`).
    pub o: Vec3,
    /// The inner corner (Python `I`).
    pub i: Vec3,
    /// M's end, then N's.
    pub ends: [End; 2],
    /// M's run into the turn.
    pub u: Vec3,
    /// Across M toward N's body.
    pub i_m: Vec3,
    /// M's half reach along `i_m`.
    pub hw_m: f64,
    /// The pair's normal.
    pub normal: Vec3,
}

impl Corner {
    /// Every probe point: O, I, then each end's half-shortfall probe where it stops short past the tolerance.
    #[must_use]
    pub fn points(&self) -> Vec<Vec3> {
        let mut out = vec![self.o, self.i];
        for e in &self.ends {
            if e.short > self.tol {
                out.push(e.point + e.run * (e.short / 2.0));
            }
        }
        out
    }

    /// The gate's open gap: each end's shortfall and O's and I's distance, less what `fills` fill.
    pub fn gap(&self, fills: &[Fill]) -> Result<f64> {
        let filled = |p: Vec3| -> Result<bool> {
            for s in fills {
                if s.fills(p, self.tol)? {
                    return Ok(true);
                }
            }
            Ok(false)
        };
        let mut g = 0.0;
        for e in &self.ends {
            if e.short > self.tol && !filled(e.point + e.run * (e.short / 2.0))? {
                g = py_max(g, e.short);
            }
        }
        for x in [self.o, self.i] {
            let d = py_min(self.m.dist_to(x, false)?, self.n.dist_to(x, false)?);
            if d > self.tol && !filled(x)? {
                g = py_max(g, d);
            }
        }
        Ok(g)
    }
}

/// Whether the gate reads `m` and `n` as one straight run (its snap): neither box's reach square to its run in the
/// pair's plane turns past `tol` over the turn. It reads the boxes' axes and sections alone, never where their ends
/// lie.
#[must_use]
pub fn snaps(m: &Bar, n: &Bar, tol: f64) -> bool {
    let (a, b) = (m.run().0, n.run().0);
    let x = a.cross(b);
    let (sn, c) = (x.length(), a.dot(b).abs());
    if sn == 0.0 {
        return true;
    }
    let normal = x * (1.0 / sn);
    py_max(m.half_along(normal.cross(a)), n.half_along(normal.cross(b))) * sn <= tol * (1.0 + c)
}

/// The closest points of the two centre lines: each line's parameter from its centre, and the points.
fn closest(m: &Bar, a: Vec3, n: &Bar, b: Vec3) -> Result<(f64, f64, Vec3, Vec3)> {
    let w0 = m.c - n.c;
    let (bb, dm, en) = (a.dot(b), a.dot(w0), b.dot(w0));
    let den = 1.0 - bb * bb;
    let t = div(bb * en - dm, den, "corner (closest, M)")?;
    let r = div(en - bb * dm, den, "corner (closest, N)")?;
    Ok((t, r, m.c + a * t, n.c + b * r))
}

/// The gate's corner from whichever end of `m` lies at the crossing; `None` when they run straight on (the gate's
/// snap), or differ in depth there by more than `section` of the deeper (one dies into the other).
pub fn corner(m: &Bar, n: &Bar, tol: f64, section: f64) -> Result<Option<Corner>> {
    let (a, hl_m) = m.run();
    let (b, hl_n) = n.run();
    let x = a.cross(b);
    let sn = x.length();
    if sn == 0.0 || snaps(m, n, tol) {
        return Ok(None);
    }
    let normal = x * (1.0 / sn);
    let (dm, dn) = (2.0 * m.half_along(normal), 2.0 * n.half_along(normal));
    if (dm - dn).abs() > section * py_max(dm, dn) {
        return Ok(None);
    }
    let (t, r, pm, pn) = closest(m, a, n, b)?;
    let s = if t > 0.0 { 1.0 } else { -1.0 };
    let u = a * s;
    let e_m = m.c + u * hl_m;
    let p = (pm + pn) * 0.5;
    let d_m = hl_m - s * t;
    let u_n = b * if r >= 0.0 { 1.0 } else { -1.0 };
    let e_n = n.c + u_n * hl_n;
    let d_n = hl_n - r.abs();
    let i_m = across(u_n * -1.0, u, "corner (across M)")?;
    let i_n = across(u * -1.0, u_n, "corner (across N)")?;
    let (hw_m, hw_n) = (m.half_along(i_m), n.half_along(i_n));
    let (k, mm) = (u.dot(i_n), i_m.dot(i_n));
    let o = p + (u * div(mm * hw_m - hw_n, k, "corner (O)")? + i_m * -hw_m);
    let i = p + (u * div(hw_n - mm * hw_m, k, "corner (I)")? + i_m * hw_m);
    let end = |point: Vec3, run: Vec3, dd: f64| End {
        point,
        run,
        short: (i - p).dot(run) - dd,
    };
    Ok(Some(Corner {
        m: *m,
        n: *n,
        tol,
        p,
        o,
        i,
        ends: [end(e_m, u, d_m), end(e_n, u_n, d_n)],
        u,
        i_m,
        hw_m,
        normal,
    }))
}

/// The gate's poke at corner `g` (its plane reading): how far M's end corners stand past N's outer face, and N's past
/// M's (each the larger of an end's two corners across the turn), and the turn's sine, the rate at which an end's
/// poke falls as it draws back.
pub fn pokes(g: &Corner) -> Result<(f64, f64, f64)> {
    let e_m = g.ends[0].point;
    let End {
        point: e_n, run: u_n, ..
    } = g.ends[1];
    let i_n = across(g.u * -1.0, u_n, "pokes (across N)")?;
    let hw_n = g.n.half_along(i_n);
    let poke_m = |sg: f64| -((e_m + g.i_m * (sg * g.hw_m)) - g.p).dot(i_n) - hw_n;
    let poke_n = |sg: f64| -((e_n + i_n * (sg * hw_n)) - g.p).dot(g.i_m) - g.hw_m;
    let p_m = py_max(poke_m(-1.0), poke_m(1.0));
    let p_n = py_max(poke_n(-1.0), poke_n(1.0));
    Ok((p_m, p_n, -g.u.dot(i_n)))
}

/// How far M's end and N's end at their turn draw back so that neither pokes past the other's outer face under the
/// gate ([`pokes`]): 0 where an end pokes no more than `tol`, else its whole poke over the turn's sine.
pub fn caps(m: &Bar, n: &Bar, tol: f64, section: f64) -> Result<(f64, f64)> {
    let Some(g) = corner(m, n, tol, section)? else {
        return Ok((0.0, 0.0));
    };
    let (p_m, p_n, sine) = pokes(&g)?;
    if sine <= 0.0 {
        return Ok((0.0, 0.0));
    }
    let cut = |p: f64| if p <= tol { 0.0 } else { p / sine };
    Ok((cut(p_m), cut(p_n)))
}
