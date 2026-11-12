//! The Rig table's portal rows as `seoul_production` reads them from the archive (`_box`, `_beam`: every value rounded
//! to [`PRECISION`] places with Python's `round`), a column's built top (`seoul_production_rig.column_top`, the Rig
//! table rounding it again) and the top it is built to (`_built_top`).

use geom::Vec3;
use seoul_core::archive::Object;
use seoul_core::frames::Frames;
use seoul_core::pyround;

use crate::detail::{FLANGE_T, HEAD_TOL, PRECISION, SIZE_YX_ROLES};
use crate::error::Result;

/// A box row `{Id, C, S, Yaw}`: centre, size in its own axes (x along Yaw), plan yaw; plan studs, rounded.
#[derive(Clone, Debug, PartialEq)]
pub struct PortalBox {
    /// The archive id.
    pub id: String,
    /// The centre.
    pub c: Vec3,
    /// The size.
    pub s: Vec3,
    /// The plan yaw, degrees.
    pub yaw: f64,
}

/// A beam row `{Id, A, B, W, H}`: its ends, section width and height; plan studs, rounded.
#[derive(Clone, Debug, PartialEq)]
pub struct PortalBeam {
    /// The archive id.
    pub id: String,
    /// The start.
    pub a: Vec3,
    /// The end.
    pub b: Vec3,
    /// The section's width.
    pub w: f64,
    /// The section's height.
    pub h: f64,
}

/// `_r`: a stud value rounded as the table keeps it.
#[must_use]
pub fn r(v: f64) -> f64 {
    pyround(v, PRECISION)
}

/// `_v`: a point rounded per coordinate.
#[must_use]
pub fn v(p: Vec3) -> Vec3 {
    Vec3::new(r(p.x), r(p.y), r(p.z))
}

/// `_box`: an archive box as its row.
pub fn portal_box(frames: &Frames, obj: &Object) -> Result<PortalBox> {
    let b = frames.plan_box(obj)?;
    let s = if SIZE_YX_ROLES.contains(&obj.role.as_str()) {
        Vec3::new(b.size.y, b.size.x, b.size.z)
    } else {
        b.size
    };
    Ok(PortalBox {
        id: obj.id.clone(),
        c: v(b.centre),
        s: v(s),
        yaw: r(b.yaw),
    })
}

/// `_beam`: an archive beam as its row.
pub fn portal_beam(frames: &Frames, obj: &Object) -> Result<PortalBeam> {
    let b = frames.beam(obj)?;
    Ok(PortalBeam {
        id: obj.id.clone(),
        a: v(b.start),
        b: v(b.end),
        w: r(b.width),
        h: r(b.height),
    })
}

/// Whether a beam end stands on the column: its plan point at the column's centre within [`HEAD_TOL`].
fn end_on(column: &PortalBox, end: Vec3) -> bool {
    (end.x - column.c.x).hypot(end.y - column.c.y) <= HEAD_TOL
}

/// Whether either end of `beam` stands on `column` (so it is one of `column_top`'s beams for it).
#[must_use]
pub fn stands_on(column: &PortalBox, beam: &PortalBeam) -> bool {
    end_on(column, beam.a) || end_on(column, beam.b)
}

/// `column_top`: the column's shaft top, or the top flange's top of a beam whose end stands on it, the higher.
#[must_use]
pub fn column_top(column: &PortalBox, beams: &[PortalBeam]) -> f64 {
    let mut top = column.c.z + column.s.z / 2.0;
    for beam in beams {
        for end in [beam.a, beam.b] {
            if end_on(column, end) {
                top = top.max(end.z + beam.h / 2.0 + FLANGE_T / 2.0);
            }
        }
    }
    top
}

/// `_built_top`: the row's `top`, or the shaft's top when `top` is within [`HEAD_TOL`] of it (the row's value is
/// rounded).
#[must_use]
pub fn built_top(column: &PortalBox, top: f64) -> f64 {
    let shaft_top = column.c.z + column.s.z / 2.0;
    if top - shaft_top > HEAD_TOL { top } else { shaft_top }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn column(z: f64, sz: f64) -> PortalBox {
        PortalBox {
            id: "c".into(),
            c: Vec3::new(10.0, 20.0, z),
            s: Vec3::new(3.0, 3.0, sz),
            yaw: 0.0,
        }
    }

    fn beam(end: Vec3) -> PortalBeam {
        PortalBeam {
            id: "b".into(),
            a: Vec3::new(-50.0, 0.0, end.z),
            b: end,
            w: 2.0,
            h: 4.0,
        }
    }

    #[test]
    fn a_beam_on_the_column_raises_its_top() {
        let c = column(50.0, 100.0);
        let on = beam(Vec3::new(10.0005, 20.0, 110.0));
        assert!(stands_on(&c, &on));
        assert_eq!(column_top(&c, &[on]), 110.0 + 4.0 / 2.0 + FLANGE_T / 2.0);
        let off = beam(Vec3::new(10.01, 20.0, 110.0));
        assert!(!stands_on(&c, &off));
        assert_eq!(column_top(&c, &[off]), 100.0);
        let below = beam(Vec3::new(10.0, 20.0, 50.0));
        assert_eq!(column_top(&c, &[below]), 100.0);
    }

    #[test]
    fn the_built_top_ignores_a_head_within_the_tolerance() {
        let c = column(50.0, 100.0);
        assert_eq!(built_top(&c, 100.0005), 100.0);
        assert_eq!(built_top(&c, 112.25), 112.25);
        assert_eq!(r(1.0005), 1.0);
        assert_eq!(v(Vec3::new(0.0625, -0.0625, 2.675)), Vec3::new(0.062, -0.062, 2.675));
    }
}
