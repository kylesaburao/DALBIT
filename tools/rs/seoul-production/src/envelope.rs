//! The portal's clearance boxes (`seoul_production_rig.envelopes` on the Rig table's Footings, Columns and Beams): each
//! footing as built, each column's shaft grown by [`COLUMN_PROUD`] to its built top (its cap plate's when capped) and
//! its foot, each collecting beam grown by its flanges, `Exposed` on the exposed members'
//! (`seoul_production_rigtable.envelopes`). Every operation in the Python's order, so the doubles are the Python's up to
//! the libm calls (`atan2`, `cos`, `sin`, `hypot`). The members come lowered from the archive (`crate::nodes`) or
//! from Production's committed page ([`portal_envelopes`]). [`check_under_rig_top`] is
//! `production.portal-under-rig-top`, asserted where the envelopes are made.

use geom::frame::{Frame, RowAngles};
use geom::solid::Block;
use geom::{Solid, Vec3};
use seoul_core::consts::RoofDims;
use seoul_core::consts::seat::SHOE_MARGIN;
use seoul_core::facts::production::PortalTop;
use seoul_core::facts::rig::{RigEnvelope, RigRole};
use seoul_core::facts::{RigBar, RigBox, RigPortal};

use crate::detail::{CAP_T, COLUMN_PROUD, FLANGE_OUT, FLANGE_T, FOOT_H, FOOT_REACH, STREET_Z, exposed};
use crate::error::{ProductionError, Result};
use crate::portal::{PortalRow, RETURN_COLUMN, built_top};

/// The tier table's id of the portal's top rule.
pub const UNDER_RIG_TOP: &str = "production.portal-under-rig-top";

/// A footing's envelope: the box as built (`ENVELOPE_FOOTING`).
#[must_use]
pub fn footing_envelope(footing: &RigBox) -> RigEnvelope {
    RigEnvelope {
        id: footing.id.clone(),
        role: RigRole::Footing,
        c: footing.c,
        s: footing.s,
        yaw: footing.yaw,
        exposed: exposed(&footing.id),
    }
}

/// A column's shaft, grown by [`COLUMN_PROUD`] over its full height to its built top (its cap plate's top when `cap`),
/// and its foot (`_column_envelopes`); `top` is the Rig table's rounded `Top`, `cap` its `Cap`.
#[must_use]
pub fn column_envelopes(column: &RigBox, top: f64, cap: bool) -> [RigEnvelope; 2] {
    let (c, s) = (column.c, column.s);
    let plate = if cap { CAP_T } else { 0.0 };
    let (bottom, top) = (c.z - s.z / 2.0, built_top(column, top) + plate);
    let at = |role, c, s| RigEnvelope {
        id: column.id.clone(),
        role,
        c,
        s,
        yaw: column.yaw,
        exposed: exposed(&column.id),
    };
    [
        at(
            RigRole::Column,
            Vec3::new(c.x, c.y, (bottom + top) / 2.0),
            Vec3::new(s.x + 2.0 * COLUMN_PROUD, s.y + 2.0 * COLUMN_PROUD, top - bottom),
        ),
        at(
            RigRole::ColumnFoot,
            Vec3::new(c.x, c.y, STREET_Z + FOOT_H / 2.0),
            Vec3::new(s.x + 2.0 * FOOT_REACH, s.y + 2.0 * FOOT_REACH, FOOT_H),
        ),
    ]
}

/// A collecting beam's envelope: the beam grown by its flanges (`beam_envelope`), turned to its plan run.
#[must_use]
pub fn beam_envelope(beam: &RigBar) -> RigEnvelope {
    let (a, b) = (beam.a, beam.b);
    let yaw = (b.y - a.y).atan2(b.x - a.x).to_degrees();
    let corners = member_corners(a, b, beam.w + 2.0 * FLANGE_OUT, beam.h + FLANGE_T, 0.0);
    let mut env = box_around(&beam.id, RigRole::CollectingBeam, &corners, yaw);
    env.exposed = exposed(&beam.id);
    env
}

/// A lowered member's envelopes: a footing's, a column's shaft and foot by its `Top` and `Cap`, a beam's.
#[must_use]
pub fn row_envelopes(row: &PortalRow) -> Vec<RigEnvelope> {
    match row {
        PortalRow::Footing(f) => vec![footing_envelope(f)],
        PortalRow::Column(c) => column_envelopes(&c.row, c.top, c.cap).to_vec(),
        PortalRow::Beam(b) => vec![beam_envelope(b)],
    }
}

/// The portal's envelopes from Production's page (`seoul_production_rig.envelopes` on its Rig table, read by
/// `seoul_core::peers::tables::portal`): each footing, each column's shaft and foot by its `Top` and `Cap`, each kept
/// collecting beam, in that order.
#[must_use]
pub fn portal_envelopes(portal: &RigPortal) -> Vec<RigEnvelope> {
    let footings = portal.footings.iter().map(footing_envelope);
    let columns = portal
        .columns
        .iter()
        .flat_map(|c| column_envelopes(&c.row, c.top, c.cap));
    let beams = portal.beams.iter().map(beam_envelope);
    footings.chain(columns).chain(beams).collect()
}

/// An envelope's box as a solid, for its keep-out.
pub fn envelope_solid(e: &RigEnvelope) -> Result<Solid> {
    let angles = RowAngles {
        yaw: e.yaw,
        pitch: 0.0,
        roll: 0.0,
    };
    let block = Block::new(Frame::from_row(e.c, angles), e.s)
        .map_err(|err| ProductionError::Name(format!("{} {}: {err}", e.id, e.role.name())))?;
    Ok(Solid::Block(block))
}

/// `production.portal-under-rig-top` (the user, "Lower the rig columns"; `seoul_production_portal_test.py`'s rules):
/// every column shaft's envelope but the [`RETURN_COLUMN`]'s, and every collecting beam's, tops at or under
/// `rig_top`; the return column's at or under `return_top` (the return's skin top) and at or over its deck line plus
/// SHOE_MARGIN. An error naming the first envelope that breaks it.
pub fn check_under_rig_top(envelopes: &[RigEnvelope], top: &PortalTop) -> Result<()> {
    for e in envelopes {
        let t = e.zrange().1;
        let (ok, need) = match e.role {
            RigRole::Column if e.id == RETURN_COLUMN => {
                let low = top.return_top - RoofDims::skin_up() + SHOE_MARGIN;
                (
                    t <= top.return_top && t >= low,
                    format!("from {low} to return_top {}", top.return_top),
                )
            }
            RigRole::Column | RigRole::CollectingBeam => (t <= top.rig_top, format!("at most rig_top {}", top.rig_top)),
            _ => continue,
        };
        if !ok {
            return Err(ProductionError::Name(format!(
                "{UNDER_RIG_TOP}: {} {} tops at {t}, {need}",
                e.id,
                e.role.name()
            )));
        }
    }
    Ok(())
}

/// `p + k q` (`_add`).
fn add(p: Vec3, q: Vec3, k: f64) -> Vec3 {
    Vec3::new(p.x + k * q.x, p.y + k * q.y, p.z + k * q.z)
}

/// A member's length and (along, across, up) unit vectors as Rows.member turns it: yaw then pitch, a plumb member at
/// yaw 0 (`_member_frame`).
fn member_frame(a: Vec3, b: Vec3) -> (f64, Vec3, Vec3, Vec3) {
    let (dx, dy, dz) = (b.x - a.x, b.y - a.y, b.z - a.z);
    let run = dx.hypot(dy);
    let y = if run > 0.0 { dy.atan2(dx) } else { 0.0 };
    let p = dz.atan2(run);
    let along = Vec3::new(p.cos() * y.cos(), p.cos() * y.sin(), p.sin());
    let across = Vec3::new(-y.sin(), y.cos(), 0.0);
    let up = Vec3::new(-p.sin() * y.cos(), -p.sin() * y.sin(), p.cos());
    (run.hypot(dz), along, across, up)
}

/// The signs of a member box's corners along each axis, in `_member_corners`' order.
const SIGNS: [f64; 2] = [-1.0, 1.0];

/// The 8 corners of a member box from `a` to `b`, `w` across and `h` up, its centre moved `lift` along its up
/// (`_member_corners`).
fn member_corners(a: Vec3, b: Vec3, w: f64, h: f64, lift: f64) -> Vec<Vec3> {
    let (length, along, across, up) = member_frame(a, b);
    let mid = add(
        Vec3::new((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, (a.z + b.z) / 2.0),
        up,
        lift,
    );
    let mut out = Vec::with_capacity(SIGNS.len().pow(3));
    for i in SIGNS {
        for j in SIGNS {
            for k in SIGNS {
                out.push(add(
                    add(add(mid, along, i * length / 2.0), across, j * w / 2.0),
                    up,
                    k * h / 2.0,
                ));
            }
        }
    }
    out
}

/// The least and greatest of `xs` as Python's `min` and `max` take them (the first of equals).
fn span(xs: impl Iterator<Item = f64>) -> (f64, f64) {
    xs.fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), x| {
        (if x < lo { x } else { lo }, if x > hi { x } else { hi })
    })
}

/// The envelope turned `yaw` (plan degrees) that just encloses `points` (`_box_around`).
fn box_around(id: &str, role: RigRole, points: &[Vec3], yaw: f64) -> RigEnvelope {
    let t = yaw.to_radians();
    let (ux, uy) = (t.cos(), t.sin());
    let (u0, u1) = span(points.iter().map(|p| p.x * ux + p.y * uy));
    let (v0, v1) = span(points.iter().map(|p| -p.x * uy + p.y * ux));
    let (z0, z1) = span(points.iter().map(|p| p.z));
    let (u, v) = ((u0 + u1) / 2.0, (v0 + v1) / 2.0);
    RigEnvelope {
        id: id.to_owned(),
        role,
        c: Vec3::new(u * ux - v * uy, u * uy + v * ux, (z0 + z1) / 2.0),
        s: Vec3::new(u1 - u0, v1 - v0, z1 - z0),
        yaw,
        exposed: None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::detail::FOOT_REACH;

    #[test]
    fn a_level_beam_boxes_its_flanged_section() {
        let beam = RigBar {
            id: "rigging.portal_collecting_beam.002".into(),
            a: Vec3::new(0.0, 0.0, 100.0),
            b: Vec3::new(0.0, 40.0, 100.0),
            w: 8.0,
            h: 9.0,
        };
        let e = beam_envelope(&beam);
        assert_eq!(e.yaw, 90.0);
        assert!((e.s.x - 40.0).abs() < 1e-12);
        assert!((e.s.y - (8.0 + 2.0 * FLANGE_OUT)).abs() < 1e-12);
        assert_eq!(e.s.z, 9.0 + FLANGE_T);
        assert!((e.c.y - 20.0).abs() < 1e-12 && e.c.x.abs() < 1e-12);
        assert_eq!(e.c.z, 100.0);
        assert!(e.exposed.is_some());
    }

    #[test]
    fn a_column_has_its_shaft_and_foot() {
        let col = RigBox {
            id: "rigging.portal_column.001".into(),
            c: Vec3::new(5.0, 6.0, 50.0),
            s: Vec3::new(10.0, 10.0, 100.0),
            yaw: 10.5,
        };
        let [shaft, foot] = column_envelopes(&col, 100.0, true);
        assert_eq!(shaft.role, RigRole::Column);
        assert_eq!(shaft.s.z, 100.0 + CAP_T);
        assert_eq!(shaft.c.z, (0.0 + 100.0 + CAP_T) / 2.0);
        assert_eq!(shaft.s.x, 10.0 + 2.0 * COLUMN_PROUD);
        assert_eq!(foot.role, RigRole::ColumnFoot);
        assert_eq!(foot.c.z, FOOT_H / 2.0);
        assert_eq!(foot.s.y, 10.0 + 2.0 * FOOT_REACH);
        assert!(shaft.exposed.is_none() && foot.exposed.is_none());
        let [raised, _] = column_envelopes(&col, 112.25, true);
        assert_eq!(raised.s.z, 112.25 + CAP_T);
        let [bare, _] = column_envelopes(&col, 100.0, false);
        assert_eq!(bare.s.z, 100.0);
    }

    #[test]
    fn the_detail_reaches_are_the_pythons_maxima() {
        use crate::detail::{BASE_PLATE_MARGIN, BASE_PLATE_T, SPLICE_BOLT_L, SPLICE_T, STIFF_H};
        assert_eq!(COLUMN_PROUD, SPLICE_T + SPLICE_BOLT_L);
        assert_eq!(FOOT_REACH, BASE_PLATE_MARGIN);
        assert_eq!(FOOT_H, BASE_PLATE_T + STIFF_H);
    }
}
