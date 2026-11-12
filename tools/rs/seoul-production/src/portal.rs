//! The Rig table's portal rows as `seoul_production` reads them from the archive (`_box`, `_beam`: every value rounded
//! to [`PRECISION`] places with Python's `round`), a column's built top (`seoul_production_rig.column_top`, the Rig
//! table rounding it again) and the top it is built to (`_built_top`), and the lowered portal
//! (`seoul_production_rigtable.py:203-254`, the user, "Lower the rig columns"): [`portal_top`] gives the ceiling every
//! column's cap plate and the collecting beam's top flange stay under (`rig_top`) and the return column's top
//! (`return_top`); [`lowered_beam`] and [`lowered_column`] cut a member down to its built top, rounding down
//! ([`floor`]), so no top passes its limit. The rows are seoul-core's peer types, the shape the page writes.

use geom::Vec3;
use seoul_core::archive::Object;
use seoul_core::consts::RoofDims;
use seoul_core::facts::production::PortalTop;
use seoul_core::facts::{RigBar, RigBox, RigColumn, Truss};
use seoul_core::frames::Frames;
use seoul_core::pyround;
use serde::{Deserialize, Serialize};

use crate::detail::{CAP_T, FLANGE_T, HEAD_TOL, PRECISION, SIZE_YX_ROLES};
use crate::error::{ProductionError, Result};

/// The column SKY GATE's roof return lands on: its shaft rises to the return's skin top with no cap plate
/// (`RETURN_COLUMN`, `seoul_production_rigtable.py:68`; answer 142 and the director's call).
pub const RETURN_COLUMN: &str = "rigging.portal_column.003";

/// One portal member's lowered row, as the Rig table holds it.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub enum PortalRow {
    /// A `Rig.Footings` row.
    Footing(RigBox),
    /// A `Rig.Columns` row, with its `Top` and `Cap`.
    Column(RigColumn),
    /// A `Rig.Beams` row.
    Beam(RigBar),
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

/// `_floor`: `v` rounded down to [`PRECISION`] places, so a lowered top never rounds up past its limit.
#[must_use]
pub fn floor(v: f64) -> f64 {
    let scale = 10f64.powi(PRECISION);
    (v * scale).floor() / scale
}

/// `_box`: an archive box as its row.
pub fn portal_box(frames: &Frames, obj: &Object) -> Result<RigBox> {
    let b = frames.plan_box(obj)?;
    let s = if SIZE_YX_ROLES.contains(&obj.role.as_str()) {
        Vec3::new(b.size.y, b.size.x, b.size.z)
    } else {
        b.size
    };
    Ok(RigBox {
        id: obj.id.clone(),
        c: v(b.centre),
        s: v(s),
        yaw: r(b.yaw),
    })
}

/// `_beam`: an archive beam as its row.
pub fn portal_beam(frames: &Frames, obj: &Object) -> Result<RigBar> {
    let b = frames.beam(obj)?;
    Ok(RigBar {
        id: obj.id.clone(),
        a: v(b.start),
        b: v(b.end),
        w: r(b.width),
        h: r(b.height),
    })
}

/// Whether a beam end stands on the column: its plan point at the column's centre within [`HEAD_TOL`].
fn end_on(column: &RigBox, end: Vec3) -> bool {
    (end.x - column.c.x).hypot(end.y - column.c.y) <= HEAD_TOL
}

/// Whether either end of `beam` stands on `column` (so it is one of `column_top`'s beams for it).
#[must_use]
pub fn stands_on(column: &RigBox, beam: &RigBar) -> bool {
    end_on(column, beam.a) || end_on(column, beam.b)
}

/// `column_top`: the column's shaft top, or the top flange's top of a beam whose end stands on it, the higher.
#[must_use]
pub fn column_top(column: &RigBox, beams: &[RigBar]) -> f64 {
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
pub fn built_top(column: &RigBox, top: f64) -> f64 {
    let shaft_top = column.c.z + column.s.z / 2.0;
    if top - shaft_top > HEAD_TOL { top } else { shaft_top }
}

/// `portal_top`: `rig_top`, the trusses' lowest underside over the drum's top less FIXTURE_CLEAR
/// ([`RoofDims::rig_top`]), and `return_top`, the deck line of the truss nearest the return column's plan bearing
/// (`return_bearing`, radians about the root; [`RoofDims::nearest_truss`]) plus the skin. An error for no trusses.
pub fn portal_top(trusses: &[Truss], drum_top: f64, return_bearing: f64) -> Result<PortalTop> {
    let none = || ProductionError::Name("portal_top: no radial truss".to_owned());
    let bands: Vec<(f64, f64)> = trusses.iter().map(|t| (t.z, t.h)).collect();
    let rig_top = RoofDims::rig_top(drum_top, &bands).ok_or_else(none)?;
    let near = RoofDims::nearest_truss(trusses, return_bearing).ok_or_else(none)?;
    Ok(PortalTop {
        rig_top,
        return_top: RoofDims::deck_z(drum_top, near.z, near.h) + RoofDims::skin_up(),
    })
}

/// The built top of every capped column and of the collecting beam's top flange: `rig_top` less the cap plate,
/// rounded down (`_portal`'s `built`).
#[must_use]
pub fn capped_top(top: &PortalTop) -> f64 {
    floor(top.rig_top - CAP_T)
}

/// `_lowered_beam`: the beam moved down so its top flange's top is at most `built`, each end rounded down.
#[must_use]
pub fn lowered_beam(beam: &RigBar, built: f64) -> RigBar {
    let flange = beam.a.z.max(beam.b.z) + beam.h / 2.0 + FLANGE_T / 2.0;
    if flange <= built {
        return beam.clone();
    }
    let dz = built - flange;
    RigBar {
        a: Vec3::new(beam.a.x, beam.a.y, floor(beam.a.z + dz)),
        b: Vec3::new(beam.b.x, beam.b.y, floor(beam.b.z + dz)),
        ..beam.clone()
    }
}

/// `_lowered_column`: the column cut to `built` when its shaft stands higher, its height and centre rounded down.
#[must_use]
pub fn lowered_column(column: &RigBox, built: f64) -> RigBox {
    let (c, s) = (column.c, column.s);
    let (bottom, shaft_top) = (c.z - s.z / 2.0, c.z + s.z / 2.0);
    if shaft_top <= built {
        return column.clone();
    }
    let height = floor(built - bottom);
    RigBox {
        c: Vec3::new(c.x, c.y, floor(bottom + height / 2.0)),
        s: Vec3::new(s.x, s.y, height),
        ..column.clone()
    }
}

/// A `Rig.Columns` row, lowered (`_portal`): capped and cut to [`capped_top`], or the [`RETURN_COLUMN`] with no cap
/// cut to `return_top` rounded down; its `Top` the [`column_top`] over the lowered `beams`, rounded.
#[must_use]
pub fn column_row(column: &RigBox, beams: &[RigBar], top: &PortalTop) -> RigColumn {
    let cap = column.id != RETURN_COLUMN;
    let built = capped_top(top);
    let row = lowered_column(column, if cap { built } else { floor(top.return_top) });
    let beams: Vec<RigBar> = beams.iter().map(|b| lowered_beam(b, built)).collect();
    RigColumn {
        top: r(column_top(&row, &beams)),
        cap,
        row,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn column(z: f64, sz: f64) -> RigBox {
        RigBox {
            id: "c".into(),
            c: Vec3::new(10.0, 20.0, z),
            s: Vec3::new(3.0, 3.0, sz),
            yaw: 0.0,
        }
    }

    fn beam(end: Vec3) -> RigBar {
        RigBar {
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

    #[test]
    fn a_lowered_member_never_passes_its_limit() {
        assert_eq!(floor(78.2579), 78.257);
        let c = column(50.0, 100.0);
        assert_eq!(lowered_column(&c, 120.0), c);
        let cut = lowered_column(&c, 78.2579);
        assert!(cut.c.z + cut.s.z / 2.0 <= 78.2579);
        let b = beam(Vec3::new(10.0, 20.0, 110.0));
        let low = lowered_beam(&b, 78.257);
        assert!(low.b.z + low.h / 2.0 + FLANGE_T / 2.0 <= 78.257);
        assert_eq!(lowered_beam(&b, 200.0), b);
    }

    #[test]
    fn the_return_column_rises_to_return_top_with_no_cap() {
        let top = PortalTop {
            rig_top: 79.058,
            return_top: 106.725,
        };
        let mut ret = column(50.0, 140.0);
        ret.id = RETURN_COLUMN.into();
        let row = column_row(&ret, &[], &top);
        assert!(!row.cap);
        assert!(row.row.c.z + row.row.s.z / 2.0 <= floor(top.return_top));
        let other = column_row(&column(50.0, 140.0), &[], &top);
        assert!(other.cap);
        assert!(other.top + CAP_T <= top.rig_top + HEAD_TOL);
    }
}
