//! Cutting a planar piece against keep-outs by construction: [`cut_panel`] keeps the parts of a panel (a deck board, a
//! skin panel, a slab) outside every keep-out, in its own plane, the way `geom::cut::cut_linear` keeps a member's.
//!
//! A [`Panel`] is a convex polygon in a frame's plane-local `(u, v)` coordinates, `thickness` thick along the frame's
//! local `w`, centred on the plane (`-thickness / 2 <= w <= thickness / 2`), as a row's part is centred on its frame.
//!
//! **A keep-out's footprint** is the keep-out's section through the panel's slab, projected onto the plane: the set of
//! `(u, v)` over which some point of the slab lies in the keep-out. The slab is shrunk by `tol` on each face (its half
//! thickness `thickness / 2 - tol`, at least 0, as `cut_linear` shrinks a member's cross-section), so a keep-out lying
//! flush against a panel's face, or meeting it within `tol` across the thickness, cuts nothing. For a convex
//! polyhedron `K` the footprint is the convex polygon `proj(K ∩ slab)`, exact: the corners of `K ∩ slab` are `K`'s
//! corners inside the slab and the points where `K`'s edges cross the slab's two faces, so the footprint is the hull of
//! those points' `(u, v)` (with no thickness left, the one plane `w = 0`). A block, wedge, prism or hull keep-out is
//! exact; a cylinder is cut by its circumscribed prism, a ball by its bounding cube and a capsule by its bounding box
//! (`Solid::bounding_polyhedron`), each holding the solid, so their cuts are conservative (never smaller).
//!
//! **The kept pieces** are the panel polygon less every footprint, as disjoint convex pieces
//! (`poly::difference::subtract_all`: each footprint peeled off by its sides in order, so a footprint of `k` sides can
//! leave up to `k` pieces). A piece of area under `min_area` is dropped and returned in [`PanelCut::dropped`], never lost
//! silently; the footprints that cut are returned too, with their keep-outs' indices. The pieces' corners lie exactly on
//! the footprints in f64; once a piece is put on the output lattice a corner can move by half a thousandth of a stud
//! (`geom::lattice`), so a check of the shipped pieces needs a tolerance at least that.

use geom::solid::{ConvexHull, Polyhedron};
use geom::{Aabb3, Frame, GeomError, Solid, Vec2, Vec3};
use poly::convex::{convex_ccw, convex_hull};
use poly::difference::subtract_all;
use poly::eps::{AREA_EPS, MIN_POLYGON_SIDES};
use poly::polygon::area;

use crate::error::{PlanarError, Result, non_negative};

/// A convex planar piece: a polygon in its frame's plane, `thickness` thick (module doc).
#[derive(Clone, Debug, PartialEq)]
pub struct Panel {
    frame: Frame,
    polygon: Vec<Vec2>,
    thickness: f64,
}

/// One kept or dropped piece: its convex polygon in the panel's plane-local `(u, v)`, counter-clockwise, and its area.
#[derive(Clone, Debug, PartialEq)]
pub struct PanelPiece {
    /// The polygon, plane-local, counter-clockwise.
    pub polygon: Vec<Vec2>,
    /// Its area.
    pub area: f64,
}

/// A keep-out's footprint on the panel: the keep-out's index in the list given, and the convex polygon it removes,
/// plane-local, counter-clockwise.
#[derive(Clone, Debug, PartialEq)]
pub struct Footprint {
    /// The keep-out's index.
    pub keepout: usize,
    /// The polygon it removes.
    pub polygon: Vec<Vec2>,
}

/// What [`cut_panel`] gives: the pieces kept, those dropped as smaller than `min_area`, and the footprints that cut,
/// each in order.
#[derive(Clone, Debug, PartialEq)]
pub struct PanelCut {
    /// The pieces kept.
    pub kept: Vec<PanelPiece>,
    /// The pieces dropped as smaller than `min_area`.
    pub dropped: Vec<PanelPiece>,
    /// The footprints of the keep-outs that reach the panel's slab with some area, in keep-out order.
    pub footprints: Vec<Footprint>,
}

impl Panel {
    /// The panel on this frame: the convex polygon (either winding; stored counter-clockwise, repeated corners
    /// dropped), `thickness` thick. An error when the frame or a value isn't finite, the thickness isn't positive, or
    /// the polygon isn't convex with some area (`poly::convex::convex_ccw`).
    pub fn new(frame: Frame, polygon: &[Vec2], thickness: f64) -> Result<Self> {
        const WHAT: &str = "Panel::new";
        if !(frame.position.is_finite() && frame.axes().iter().all(|a| a.is_finite())) {
            return Err(PlanarError::Geom(GeomError::NonFinite { what: WHAT }));
        }
        if !(thickness.is_finite() && thickness > 0.0) {
            return Err(PlanarError::InvalidValue {
                what: WHAT,
                value: thickness,
            });
        }
        Ok(Self {
            frame,
            polygon: convex_ccw(polygon)?,
            thickness,
        })
    }

    /// The frame.
    #[must_use]
    pub fn frame(&self) -> &Frame {
        &self.frame
    }

    /// The polygon, plane-local, counter-clockwise.
    #[must_use]
    pub fn polygon(&self) -> &[Vec2] {
        &self.polygon
    }

    /// The thickness.
    #[must_use]
    pub fn thickness(&self) -> f64 {
        self.thickness
    }

    /// A plane-local polygon's corners in plan space: the `-w` face's ring, then the `+w` face's.
    #[must_use]
    pub fn corners_of(&self, polygon: &[Vec2]) -> Vec<Vec3> {
        let h = 0.5 * self.thickness;
        [-h, h]
            .iter()
            .flat_map(|&w| {
                polygon
                    .iter()
                    .map(move |p| self.frame.point_to_world(Vec3::new(p.x, p.y, w)))
            })
            .collect()
    }

    /// A plane-local convex polygon (a kept piece) as a solid of the panel's thickness: the hull of its corners.
    pub fn piece_solid(&self, polygon: &[Vec2]) -> Result<Solid> {
        Ok(Solid::Hull(ConvexHull::from_points(&self.corners_of(polygon))?))
    }

    /// The bounding box.
    pub fn aabb(&self) -> Result<Aabb3> {
        Ok(Aabb3::from_points(&self.corners_of(&self.polygon))?)
    }
}

/// The plane-local points whose hull is the polyhedron's footprint on the slab `|w| <= h`: corners inside, and edge
/// crossings of `w = -h` and `w = h` (just `w = 0` when `h` is 0).
fn section_points(panel: &Panel, k: &Polyhedron, h: f64) -> Vec<Vec2> {
    let local: Vec<Vec3> = k.vertices().iter().map(|v| panel.frame.point_to_local(*v)).collect();
    // The polyhedron must extend strictly past both facing boundaries. At zero
    // remaining thickness it must straddle the plane.
    if local.iter().all(|p| p.z >= h) || local.iter().all(|p| p.z <= -h) {
        return Vec::new();
    }
    let mut pts: Vec<Vec2> = local.iter().filter(|p| p.z.abs() <= h).map(|p| p.plan()).collect();
    let planes: &[f64] = if h > 0.0 { &[-h, h] } else { &[0.0] };
    for (a, b) in k.edges() {
        let (Some(p), Some(q)) = (local.get(a), local.get(b)) else {
            continue;
        };
        for &z in planes {
            if (p.z - z) * (q.z - z) < 0.0 {
                pts.push(p.lerp(*q, (z - p.z) / (q.z - p.z)).plan());
            }
        }
    }
    pts
}

/// The keep-out's footprint on the panel's slab shrunk by `tol` (module doc), counter-clockwise; `None` when the
/// keep-out misses the slab or meets it with no area. An error when `tol` is negative or not finite, or the keep-out's
/// polyhedron can't be built.
pub fn footprint(panel: &Panel, keepout: &Solid, tol: f64) -> Result<Option<Vec<Vec2>>> {
    let tol = non_negative("footprint", tol)?;
    let h = (0.5 * panel.thickness - tol).max(0.0);
    let hull = convex_hull(&section_points(panel, &keepout.bounding_polyhedron()?, h))?;
    Ok((hull.len() >= MIN_POLYGON_SIDES && area(&hull) > AREA_EPS).then_some(hull))
}

/// The panel cut against the keep-outs (module doc). An error when `min_area` or `tol` is negative or not finite, or a
/// keep-out's polyhedron can't be built.
pub fn cut_panel(panel: &Panel, keepouts: &[Solid], min_area: f64, tol: f64) -> Result<PanelCut> {
    let min_area = non_negative("cut_panel", min_area)?;
    let tol = non_negative("cut_panel", tol)?;
    let reach = panel.aabb()?;
    let mut footprints = Vec::new();
    for (index, k) in keepouts.iter().enumerate() {
        if !k.aabb()?.intersects(&reach) {
            continue;
        }
        if let Some(polygon) = footprint(panel, k, tol)? {
            footprints.push(Footprint {
                keepout: index,
                polygon,
            });
        }
    }
    let cutters: Vec<&[Vec2]> = footprints.iter().map(|f| f.polygon.as_slice()).collect();
    let mut cut = PanelCut {
        kept: Vec::new(),
        dropped: Vec::new(),
        footprints: Vec::new(),
    };
    for polygon in subtract_all(&panel.polygon, &cutters) {
        let piece = PanelPiece {
            area: area(&polygon),
            polygon,
        };
        if piece.area < min_area {
            cut.dropped.push(piece);
        } else {
            cut.kept.push(piece);
        }
    }
    cut.footprints = footprints;
    Ok(cut)
}
