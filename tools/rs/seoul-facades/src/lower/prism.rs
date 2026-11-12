//! Prisms (`Tower.prototype.prism`) and loose quads (`quad`).
//!
//! - **Glass:** one panel per side face, [`PANEL_DEPTH`] deep behind the face (no caps; the lit rooms are the game
//!   layer's), each face in its own `glass0` to `glass2`; a face a doorway crosses is the panels round the doorway
//!   ([`opening::cut`]).
//! - **Solid upright:** the outline cut ([`crate::lower::section`]) and extruded from `y0` to `y1`: a rectangle one box,
//!   a chamfered rectangle seven parts, the legs' clipped outline four.
//! - **Tapered, four corners:** when two opposite side faces are one face moved square to itself (NEEDLE's fin
//!   courses), that face is cut and extruded: a box and a wedge.
//! - **Tapered, top the bottom scaled (the pavilion roof):** a shell: each side face a panel behind it, the base a
//!   panel under it, and one box under the top for the small top cap (its overshoot reported).
//! - **Loose quad:** a panel behind it (a right trapezoid is a box and a wedge); a quad off its plane two triangle
//!   panels; a quad with no area nothing. A glass quad a doorway crosses is the panels round the doorway
//!   ([`opening::cut`]).

use geom::{Vec2, Vec3};

use crate::lower::error::{LowerError, Result};
use crate::lower::limits::{EPS, PANEL_DEPTH};
use crate::lower::opening::{self, Opening, glass_side};
use crate::lower::place::Placement;
use crate::lower::report::{Family, Gap, Lowering};
use crate::lower::section::{area, cut, hull, is_convex, outside};
use crate::lower::solid::{Plane, Solid, cuboid, extrude};
use crate::names::Mat;
use crate::study::{GlassFaces, PieceTag};

/// A prism call's values.
#[derive(Clone, Copy, Debug)]
pub struct PrismCall<'a> {
    /// The material.
    pub mat: Mat,
    /// The outline at `y0`.
    pub pb: &'a [[f64; 2]],
    /// The outline at `y1`.
    pub pt: &'a [[f64; 2]],
    /// The bottom.
    pub y0: f64,
    /// The top.
    pub y1: f64,
    /// The glass draws, on a glass prism.
    pub glass: Option<&'a GlassFaces>,
    /// The doorways cut through glass ([`crate::lower::opening`]): a glass face on one's plane loses its rectangle.
    pub openings: &'a [Opening],
    /// Its source.
    pub tag: PieceTag,
}

/// A planar outline's panel, [`PANEL_DEPTH`] deep behind its front (the side its winding faces); `None` when the
/// points leave their plane or bound no area.
fn panel(points: &[Vec3]) -> Option<(Vec<Solid>, Gap)> {
    let plane = Plane::through(points)?;
    if points.iter().any(|p| plane.height(*p).abs() > EPS) {
        return None;
    }
    let c = cut(&points.iter().map(|p| plane.local(*p)).collect::<Vec<_>>());
    let gap = Gap {
        section: c.gap,
        overshoot: 0.0,
    };
    Some((extrude(&plane, &c, [-PANEL_DEPTH, 0.0]), gap))
}

/// Joins gaps (the larger of each).
fn worse(a: Gap, b: Gap) -> Gap {
    Gap {
        section: a.section.max(b.section),
        overshoot: a.overshoot.max(b.overshoot),
    }
}

/// Lowers a loose quad (its corners in the study's frame and winding); a glass quad less the `openings` on its plane,
/// each piece its own panel (`tag` names the quad in a cut's error).
pub fn quad(mat: Mat, p: &[[f64; 3]; 4], place: &Placement, openings: &[Opening], tag: PieceTag) -> Result<Lowering> {
    if let Some(q) = opening::glass_quad(mat, p, place) {
        let pieces = opening::cut(q, openings, tag)?;
        if pieces != [q] {
            let mut lowering = Lowering {
                family: Family::Quad,
                parts: Vec::new(),
                gap: Gap::default(),
            };
            for piece in pieces {
                if let Some((solids, gap)) = panel(&piece) {
                    lowering.parts.extend(solids.into_iter().map(|s| (mat, s)));
                    lowering.gap = worse(lowering.gap, gap);
                }
            }
            return Ok(lowering);
        }
    }
    Ok(whole_quad(mat, p, place))
}

/// Lowers a loose quad whole ([`quad`]).
fn whole_quad(mat: Mat, p: &[[f64; 3]; 4], place: &Placement) -> Lowering {
    let pts: Vec<Vec3> = p.iter().map(|c| place.point(*c)).collect();
    let flat_area = Plane::through(&pts).map_or(0.0, |pl| area(&pts.iter().map(|q| pl.local(*q)).collect::<Vec<_>>()));
    if flat_area <= EPS {
        return Lowering {
            family: Family::ZeroArea,
            parts: Vec::new(),
            gap: Gap::default(),
        };
    }
    let (solids, gap) = panel(&pts).unwrap_or_else(|| {
        // Off its plane: the study's two triangles, each its own panel.
        [[pts[0], pts[1], pts[2]], [pts[0], pts[2], pts[3]]]
            .iter()
            .filter_map(|t| panel(t))
            .fold((Vec::new(), Gap::default()), |(mut all, g), (s, h)| {
                all.extend(s);
                (all, worse(g, h))
            })
    });
    Lowering {
        family: Family::Quad,
        parts: solids.into_iter().map(|s| (mat, s)).collect(),
        gap,
    }
}

/// Lowers a prism hollow ([`Family::Hollow`]): a panel behind each side face, in the prism's material, no caps and no
/// solid filling it.
pub fn hollow(call: &PrismCall<'_>, place: &Placement) -> Result<Lowering> {
    let tag = call.tag;
    let n = call.pb.len();
    let unmapped = |why| LowerError::Unmapped { tag, why };
    if call.pt.len() != n || n < 3 {
        return Err(unmapped(
            "a prism's outlines differ in corner count or have fewer than three",
        ));
    }
    let bottom: Vec<Vec3> = call.pb.iter().map(|p| place.point([p[0], call.y0, p[1]])).collect();
    let top: Vec<Vec3> = call.pt.iter().map(|p| place.point([p[0], call.y1, p[1]])).collect();
    let mut lowering = Lowering {
        family: Family::Hollow,
        parts: Vec::new(),
        gap: Gap::default(),
    };
    for i in 0..n {
        let face = [bottom[i], bottom[(i + 1) % n], top[(i + 1) % n], top[i]];
        let (solids, gap) = panel(&face).ok_or_else(|| unmapped("a hollow prism's face leaves its plane"))?;
        lowering.parts.extend(solids.into_iter().map(|s| (call.mat, s)));
        lowering.gap = worse(lowering.gap, gap);
    }
    Ok(lowering)
}

/// Lowers a prism.
pub fn prism(call: &PrismCall<'_>, place: &Placement) -> Result<Lowering> {
    let tag = call.tag;
    let n = call.pb.len();
    let unmapped = |why| LowerError::Unmapped { tag, why };
    if call.pt.len() != n || n < 3 {
        return Err(unmapped(
            "a prism's outlines differ in corner count or have fewer than three",
        ));
    }
    let bottom: Vec<Vec3> = call.pb.iter().map(|p| place.point([p[0], call.y0, p[1]])).collect();
    let top: Vec<Vec3> = call.pt.iter().map(|p| place.point([p[0], call.y1, p[1]])).collect();
    let side = |i: usize| vec![bottom[i], bottom[(i + 1) % n], top[(i + 1) % n], top[i]];
    if let Some(glass) = call.glass {
        if glass.sides.len() != n {
            return Err(unmapped("a glass prism's draws don't match its faces"));
        }
        let mut lowering = Lowering {
            family: Family::Glass,
            parts: Vec::new(),
            gap: Gap::default(),
        };
        for (i, face) in glass.sides.iter().enumerate() {
            let mat = face.tex.mat();
            for piece in opening::cut(
                glass_side(call.pb, call.pt, [call.y0, call.y1], i, place),
                call.openings,
                tag,
            )? {
                let (solids, gap) = panel(&piece).ok_or_else(|| unmapped("a glass face leaves its plane"))?;
                lowering.parts.extend(solids.into_iter().map(|s| (mat, s)));
                lowering.gap = worse(lowering.gap, gap);
            }
        }
        return Ok(lowering);
    }
    let upright = call
        .pb
        .iter()
        .zip(call.pt)
        .all(|(b, t)| (b[0] - t[0]).hypot(b[1] - t[1]) <= EPS);
    let (family, solids, gap) = if upright {
        let plane = Plane::horizontal(bottom[0]);
        let outline: Vec<Vec2> = bottom.iter().map(|p| plane.local(*p)).collect();
        if !is_convex(&outline) {
            let mut solids = Vec::new();
            let mut gap = Gap::default();
            for run in fan_runs(&outline).ok_or(LowerError::NotConvex { tag })? {
                let c = cut(&run);
                gap.section = gap.section.max(c.gap);
                solids.extend(extrude(&plane, &c, [0.0, call.y1 - call.y0]));
            }
            if solids.is_empty() {
                return Err(LowerError::Degenerate { tag, what: "the prism" });
            }
            return Ok(Lowering {
                family: Family::SolidFan,
                parts: solids.into_iter().map(|s| (call.mat, s)).collect(),
                gap,
            });
        }
        let c = cut(&outline);
        let family = match n {
            4 => Family::Solid4,
            6 => Family::Solid6,
            8 => Family::Solid8,
            _ => Family::SolidOther,
        };
        let gap = Gap {
            section: c.gap,
            overshoot: 0.0,
        };
        (family, extrude(&plane, &c, [0.0, call.y1 - call.y0]), gap)
    } else if let Some((solids, gap)) = tapered(&bottom, &top) {
        (Family::Tapered, solids, gap)
    } else if let Some((solids, gap)) = pyramid(call, &bottom, &top, &side) {
        (Family::Pyramid, solids, gap)
    } else {
        return Err(unmapped(
            "a tapered prism that is neither a sideways extrusion nor a scaled top",
        ));
    };
    if solids.is_empty() {
        return Err(LowerError::Degenerate { tag, what: "the prism" });
    }
    Ok(Lowering {
        family,
        parts: solids.into_iter().map(|s| (call.mat, s)).collect(),
        gap,
    })
}

/// A non-convex outline's cap as the study draws it, the fan of triangles from point 0, gathered into convex runs: each
/// run is point 0 and the next corners for as long as they stay convex. `None` when a fan triangle turns against the
/// outline's winding (the fan from point 0 doesn't cover the outline).
fn fan_runs(outline: &[Vec2]) -> Option<Vec<Vec<Vec2>>> {
    let wind = (1..outline.len() - 1)
        .map(|i| (outline[i] - outline[0]).cross(outline[i + 1] - outline[0]))
        .sum::<f64>()
        .signum();
    let mut runs: Vec<Vec<Vec2>> = Vec::new();
    let mut run = vec![outline[0], outline[1]];
    for i in 1..outline.len() - 1 {
        let next = outline[i + 1];
        if (outline[i] - outline[0]).cross(next - outline[0]) * wind < -EPS {
            return None;
        }
        let mut grown = run.clone();
        grown.push(next);
        if grown.len() > 3 && !is_convex(&grown) {
            runs.push(run);
            run = vec![outline[0], outline[i], next];
        } else {
            run = grown;
        }
    }
    runs.push(run);
    Some(runs)
}

/// A four-corner prism whose side faces k and k + 2 are one face moved square to itself: that face extruded.
fn tapered(b: &[Vec3], t: &[Vec3]) -> Option<(Vec<Solid>, Gap)> {
    if b.len() != 4 {
        return None;
    }
    let at = |i: usize| i % 4;
    for k in 0..2 {
        let shift = b[at(k + 3)] - b[k];
        let moved = [
            (b[at(k + 2)], b[at(k + 1)]),
            (t[at(k + 3)], t[k]),
            (t[at(k + 2)], t[at(k + 1)]),
        ];
        if moved.iter().any(|(far, near)| ((*far - *near) - shift).length() > EPS) {
            continue;
        }
        let face = [b[k], b[at(k + 1)], t[at(k + 1)], t[k]];
        let plane = Plane::through(&face)?;
        let h = plane.height(b[k] + shift);
        if (h.abs() - shift.length()).abs() > EPS {
            continue;
        }
        let outline: Vec<Vec2> = face.iter().map(|p| plane.local(*p)).collect();
        if !is_convex(&outline) {
            return None;
        }
        let c = cut(&outline);
        let span = if h > 0.0 { [0.0, h] } else { [h, 0.0] };
        let gap = Gap {
            section: c.gap,
            overshoot: 0.0,
        };
        return Some((extrude(&plane, &c, span), gap));
    }
    None
}

/// A prism whose top outline is its bottom scaled down about a point: the shell.
fn pyramid(
    call: &PrismCall<'_>,
    bottom: &[Vec3],
    top: &[Vec3],
    side: &dyn Fn(usize) -> Vec<Vec3>,
) -> Option<(Vec<Solid>, Gap)> {
    let (pb, pt) = (call.pb, call.pt);
    let d = |p: &[[f64; 2]], i: usize| Vec2::new(p[i][0] - p[0][0], p[i][1] - p[0][1]);
    let base = d(pb, 1);
    let k = d(pt, 1).dot(base) / base.dot(base);
    let scaled = (0..pb.len()).all(|i| (d(pt, i) - d(pb, i) * k).length() <= EPS);
    if !(scaled && k > 0.0 && k < 1.0) {
        return None;
    }
    let mut solids = Vec::new();
    let mut gap = Gap::default();
    for i in 0..bottom.len() {
        let (s, g) = panel(&side(i))?;
        solids.extend(s);
        gap = worse(gap, g);
    }
    // The base: a panel under the bottom outline (the solid narrows above it, so the panel goes below).
    let floor = Plane::horizontal(bottom[0]);
    let c = cut(&bottom.iter().map(|p| floor.local(*p)).collect::<Vec<_>>());
    solids.extend(extrude(&floor, &c, [-PANEL_DEPTH, 0.0]));
    // The top cap: one box under the top outline's box along its first side.
    let roof = Plane::horizontal(top[0]);
    let outline: Vec<Vec2> = top.iter().map(|p| roof.local(*p)).collect();
    let dir = (outline[1] - outline[0]).normalise().ok()?;
    let (a, b): (Vec<f64>, Vec<f64>) = outline.iter().map(|p| (p.dot(dir), p.dot(dir.perp()))).unzip();
    let range = |v: &[f64]| {
        let lo = v.iter().copied().fold(f64::INFINITY, f64::min);
        (lo, v.iter().copied().fold(f64::NEG_INFINITY, f64::max) - lo)
    };
    let ((a0, la), (b0, lb)) = (range(&a), range(&b));
    let centre2 = dir * (a0 + la / 2.0) + dir.perp() * (b0 + lb / 2.0);
    let centre = roof.at(centre2) - Vec3::Z * (PANEL_DEPTH / 2.0);
    solids.push(cuboid(
        centre,
        roof.dir(dir),
        roof.dir(dir.perp()),
        [la, lb, PANEL_DEPTH],
    ));
    // How far the box's corners stand outside the top outline.
    let poke = [(0.0, 0.0), (la, 0.0), (la, lb), (0.0, lb)]
        .iter()
        .map(|(x, y)| dir * (a0 + x) + dir.perp() * (b0 + y))
        .map(|corner| outside(&hull(&outline), corner))
        .fold(0.0, f64::max);
    gap.overshoot = gap.overshoot.max(poke);
    Some((solids, gap))
}
