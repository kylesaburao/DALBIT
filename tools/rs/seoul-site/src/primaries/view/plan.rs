//! The plan helpers the Site's owners share (`seoul_landscape_geom.py`'s `box_poly`, `grow_box`, `poly_center`, and
//! `Site.owners`, `Site.on_site`, `Site.closed`, `seoul_landscape_base.py:373-419`).

use geom::Vec2;
use poly::convex::overlap;
use poly::locate::in_poly;

use crate::consts::base::D_WALL;
use crate::facts::{ArchiveFacts, PlanRect};

/// A plan rect's corners, CCW from (x0, y0) (`box_poly`).
#[must_use]
pub fn rect_poly(r: &PlanRect) -> Vec<Vec2> {
    let [x0, y0, x1, y1] = *r;
    vec![
        Vec2::new(x0, y0),
        Vec2::new(x1, y0),
        Vec2::new(x1, y1),
        Vec2::new(x0, y1),
    ]
}

/// A plan rect grown by `g` each way (`grow_box`).
#[must_use]
pub fn grow_rect(r: &PlanRect, g: f64) -> PlanRect {
    [r[0] - g, r[1] - g, r[2] + g, r[3] + g]
}

/// A rect's middle.
#[must_use]
pub fn rect_centre(r: &PlanRect) -> Vec2 {
    Vec2::new((r[0] + r[2]) / 2.0, (r[1] + r[3]) / 2.0)
}

/// The vertex mean, divided by the count as Python's `poly_center` divides.
#[must_use]
pub fn poly_center(poly: &[Vec2]) -> Vec2 {
    #[allow(clippy::cast_precision_loss)]
    let n = poly.len().max(1) as f64;
    Vec2::new(
        poly.iter().map(|p| p.x).sum::<f64>() / n,
        poly.iter().map(|p| p.y).sum::<f64>() / n,
    )
}

/// Which owner an outline is (`Site.owners`' names, numbered from 1 as the Python's messages are).
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum OwnerKind {
    /// `portal column <n>`.
    Column(usize),
    /// `foundation <n>`: the tower's number (each of its convex parts).
    Foundation(usize),
    /// `district <n>`: a district box.
    District(usize),
    /// Below's ramp trench.
    Ramp,
    /// One of Below's shafts on the site, by its Python name.
    Shaft(&'static str),
}

/// One owner's outline at grade, convex.
#[derive(Clone, Debug, PartialEq)]
pub struct Owner {
    /// Which owner.
    pub kind: OwnerKind,
    /// Its convex outline.
    pub poly: Vec<Vec2>,
}

/// Every other owner's outline at grade (`Site.owners`), in its order: the columns, each foundation's convex parts, the
/// district boxes, the ramp, the shafts.
#[must_use]
pub fn owners(
    columns: &[Vec<Vec2>],
    foundation_parts: &[Vec<Vec<Vec2>>],
    district_boxes: &[PlanRect],
    ramp: &PlanRect,
    shafts: &[(PlanRect, &'static str)],
) -> Vec<Owner> {
    let mut out: Vec<Owner> = Vec::new();
    let own = |kind, poly| Owner { kind, poly };
    out.extend(
        columns
            .iter()
            .enumerate()
            .map(|(i, p)| own(OwnerKind::Column(i + 1), p.clone())),
    );
    for (i, parts) in foundation_parts.iter().enumerate() {
        out.extend(parts.iter().map(|p| own(OwnerKind::Foundation(i + 1), p.clone())));
    }
    out.extend(
        district_boxes
            .iter()
            .enumerate()
            .map(|(i, b)| own(OwnerKind::District(i + 1), rect_poly(b))),
    );
    out.push(own(OwnerKind::Ramp, rect_poly(ramp)));
    out.extend(shafts.iter().map(|(b, n)| own(OwnerKind::Shaft(n), rect_poly(b))));
    out
}

/// Whether plan point `p` lies on the site (`Site.on_site`): outside the drum's disc and every footprint, column and
/// district box (the boxes as the caller has them).
#[must_use]
pub fn on_site(p: Vec2, archive: &ArchiveFacts, foundations: &[Vec<Vec2>], district_boxes: &[PlanRect]) -> bool {
    if (p - archive.root).length() < archive.drum_r {
        return false;
    }
    let boxes: Vec<Vec<Vec2>> = district_boxes.iter().map(rect_poly).collect();
    !foundations
        .iter()
        .chain(&archive.columns)
        .chain(&boxes)
        .any(|q| in_poly(p, q))
}

/// Whether a footprint part or column closes `side` (0 west, 1 south, 2 east, 3 north) of the box within a wall's
/// thickness (`Site.closed`).
#[must_use]
pub fn closed(b: &PlanRect, side: u8, solids: &[Vec<Vec2>], joint: f64) -> bool {
    let [x0, y0, x1, y1] = *b;
    let t = D_WALL + joint;
    let strip = match side {
        0 => [x0 - t, y0, x0, y1],
        1 => [x0, y0 - t, x1, y0],
        2 => [x1, y0, x1 + t, y1],
        _ => [x0, y1, x1, y1 + t],
    };
    let s = rect_poly(&strip);
    solids.iter().any(|p| overlap(&s, p, -joint))
}
