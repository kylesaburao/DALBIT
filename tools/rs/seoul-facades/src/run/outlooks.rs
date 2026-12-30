//! GUST's café openings. The same study and package switch drive the lounge liners and these cuts.
//! Reserve the full reveal from backing to glass. Only scenery in the matching room and glazing
//! elements yields to it. The original glass, mullions, fins and every other tier stay in place.

use std::collections::BTreeMap;

use cache::{Fingerprint, FingerprintBuilder};
use geom::Vec3;
use kit::Kit;
use seoul_core::data_centre::{STUDY, windows};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;

use super::tower::ElementGame;
use super::{Result, RunError};
use crate::game::GameRow;
use crate::game::glazing::pieces::Basis;
use crate::game::rooms::{BACKING_FINISH, BACKING_SET};
use crate::game::skycar::keep::{KeepOut, cut};
use crate::game::strips::Host;
use crate::lower::limits::{EPS, PANEL_DEPTH};
use crate::lower::{PartRow, Placement};
use crate::names::{ElementId, ElementKind, ElementPart};
use crate::study::gust::UPPER_TURN_DEG;
use crate::study::poly::rot2;

const PACKAGE: &str = "DataCentre";
const ENABLED: [&str; 2] = [PACKAGE, "Enabled"];
const MACHINE: [&str; 2] = [PACKAGE, "MachineY"];
pub(super) const DATUM: [&str; 1] = ["Y0"];
/// Match the backing panel gauge at the jambs and across the sill and head.
const TRIM: f64 = PANEL_DEPTH;

pub(super) struct View {
    centre: Vec3,
    width: f64,
    height: f64,
}

/// Only GUST reads the switch. Disabled builds never depend on the study.
pub(super) fn read(kit: &Kit, place: &Placement, key: FingerprintBuilder) -> Result<(Vec<View>, Fingerprint)> {
    if place.tower != TowerKey::Gust {
        return Ok((vec![], key.finish()));
    }
    let key = key.fingerprint(&kit.fingerprint(&ENABLED)?);
    if !kit.boolean(&ENABLED)? {
        return Ok((vec![], key.finish()));
    }
    let key = key
        .fingerprint(&kit.fingerprint(&MACHINE)?)
        .fingerprint(&kit.fingerprint(&DATUM)?)
        .str(STUDY);
    let floor = kit.number(&MACHINE)? - kit.number(&DATUM)? - datum::GROUND_Z;
    let mut views = Vec::new();
    for window in windows().map_err(RunError::Value)? {
        let [u, v] = window.upper_studs;
        let [x, z] = rot2([u, -v], UPPER_TURN_DEG.to_radians());
        let [bottom, top] = window.clear.map(|h| floor + h / datum::M_PER_STUD);
        views.push(View {
            centre: place.point([x, (bottom + top) / 2.0, z]),
            width: window.width / datum::M_PER_STUD,
            height: top - bottom,
        });
    }
    if views.is_empty() {
        return Err(RunError::Value("GUST: no outlooks in floor study".into()));
    }
    Ok((views, key.finish()))
}

pub(super) type Elements = BTreeMap<ElementId, ElementGame>;

/// Find the backing from its actual inside face, including the lowering's set-backs at corners.
fn backing(elements: &Elements, view: &View) -> Result<(ElementId, Basis, GameRow)> {
    for (id, e) in elements {
        if !matches!(
            id.part,
            ElementPart::Element {
                kind: ElementKind::Rooms,
                ..
            }
        ) {
            continue;
        }
        for row in &e.rows {
            let p = &row.part;
            if (p.centre.z - view.centre.z).abs() + view.height / 2.0 + TRIM > p.size.z / 2.0
                || p.finish.to_string() != BACKING_FINISH
            {
                continue;
            }
            let host = Host::of_row(p).map_err(|e| RunError::Value(e.to_string()))?;
            let [inward, along, _] = host.axes;
            let offset = view.centre - p.centre;
            if (offset.dot(inward) - p.size.x / 2.0).abs() < EPS
                && offset.dot(along).abs() + view.width / 2.0 + TRIM <= p.size.y / 2.0
            {
                return Ok((
                    *id,
                    Basis {
                        origin: view.centre,
                        along,
                        up: Vec3::Z,
                        out: inward * -1.0,
                    },
                    row.clone(),
                ));
            }
        }
    }
    Err(RunError::Value(format!("GUST: no intact backing at {:?}", view.centre)))
}

/// Project upright panels onto (along, depth, up) so the bay cutter parts their elevations.
pub(super) fn split(rows: &mut Vec<GameRow>, basis: Basis, keep: &KeepOut) -> Result<()> {
    let mut parts = Vec::new();
    for row in std::mem::take(rows) {
        let host = Host::of_row(&row.part).map_err(|e| RunError::Value(e.to_string()))?;
        let delta = host.centre - basis.origin;
        let axes = [basis.along, basis.out, basis.up];
        let c = axes.map(|a| delta.dot(a));
        let s = axes.map(|a| {
            host.axes
                .iter()
                .zip(host.size)
                .map(|(axis, len)| a.dot(*axis).abs() * len)
                .sum()
        });
        let pieces = cut(c, s, std::slice::from_ref(keep));
        if pieces.len() == 1 && pieces[0].1.iter().zip(s).all(|(a, b)| (a - b).abs() < EPS) {
            parts.push(row);
            continue;
        }
        if !axes
            .iter()
            .all(|a| host.axes.iter().any(|v| a.dot(*v).abs() > 1.0 - EPS))
        {
            return Err(RunError::Value("GUST: sloped scenery intersects an outlook".into()));
        }
        for ([x, d, y], [w, t, h]) in pieces {
            let solid = basis.boxed([x, y, d], [w, h, t]);
            let part = PartRow::of(&solid, &row.part.finish, row.part.tag)?;
            parts.push(GameRow { part, ..row.clone() });
        }
    }
    *rows = parts;
    Ok(())
}

pub(super) fn open(elements: &mut Elements, views: &[View], oak: FinishKey) -> Result<()> {
    // Locate all hosts before splitting a shared backing (both south windows).
    let hosts = views.iter().map(|v| backing(elements, v)).collect::<Result<Vec<_>>>()?;
    for (view, (id, basis, source)) in views.iter().zip(hosts) {
        let ElementPart::Element { b, f, t, .. } = id.part else {
            unreachable!()
        };
        let depth = BACKING_SET;
        let w = view.width;
        let h = view.height;
        let keep = KeepOut::of_box([0.0, depth / 2.0, 0.0], [w + 2.0 * TRIM, depth, h + 2.0 * TRIM]);
        for kind in [ElementKind::Rooms, ElementKind::Glazing] {
            if let Some(element) = elements.get_mut(&ElementId::new(id.tower, kind, b, f, t)) {
                split(&mut element.rows, basis, &keep)?;
            }
        }
        let room = elements
            .get_mut(&id)
            .ok_or_else(|| RunError::Value(format!("GUST: missing backing element {id}")))?;
        for side in [-1.0, 1.0] {
            for solid in [
                basis.boxed([side * (w + TRIM) / 2.0, 0.0, depth / 2.0], [TRIM, h, depth]),
                basis.boxed(
                    [0.0, side * (h + TRIM) / 2.0, depth / 2.0],
                    [w + 2.0 * TRIM, TRIM, depth],
                ),
            ] {
                room.rows.push(GameRow {
                    part: PartRow::of(&solid, &oak, source.part.tag)?,
                    ..source.clone()
                });
            }
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    //! cargo test -p seoul-facades --lib run::outlooks
    use super::*;
    use crate::game::RowFlags;
    use crate::lower::finish::finish;
    use crate::lower::solid::cuboid;
    use crate::names::{Builder, Helper, Mat};
    use crate::study::PieceTag;

    #[test]
    fn two_views_share_a_backing_and_part_the_blinds_only_in_the_reveals() -> Result<()> {
        // Synthetic wall at x=0, along y. The blind runs in front of both openings.
        let tag = PieceTag {
            builder: Builder::Gust,
            helper: Helper::Inline,
            site: 0,
            call: 0,
        };
        let backing_key = FinishKey::parse(BACKING_FINISH).map_err(|_| RunError::Value("missing backing".into()))?;
        let oak = finish(Mat::Oak, TowerKey::Gust);
        let row = |x, width, height| -> Result<GameRow> {
            let solid = cuboid(Vec3::new(x, 0.0, 0.0), Vec3::X, Vec3::Y, [PANEL_DEPTH, width, height]);
            Ok(GameRow {
                part: PartRow::of(&solid, &backing_key, tag)?,
                flags: RowFlags::default(),
                name: None,
            })
        };
        let id = |kind| ElementId::new(TowerKey::Gust, kind, 0, 0, 0);
        let room = id(ElementKind::Rooms);
        let blind = id(ElementKind::Glazing);
        let mut elements = Elements::new();
        elements
            .entry(room)
            .or_default()
            .rows
            .push(row(-PANEL_DEPTH / 2.0, 60.0, 30.0)?);
        elements
            .entry(blind)
            .or_default()
            .rows
            .push(row(-BACKING_SET / 2.0, 50.0, 2.0)?);
        let before = elements.clone();
        open(&mut elements, &[], oak.clone())?;
        assert_eq!(before, elements, "off leaves both element sums unchanged");
        let views = [-10.0, 10.0].map(|y| View {
            centre: Vec3::new(0.0, y, 0.0),
            width: 8.0,
            height: 6.0,
        });
        open(&mut elements, &views, oak.clone())?;
        assert_eq!(
            elements[&room].rows.iter().filter(|r| r.part.finish == oak).count(),
            4 * views.len()
        );
        assert_eq!(elements[&blind].rows.len(), 3);
        for v in views {
            for r in elements.values().flat_map(|e| &e.rows) {
                let host = Host::of_row(&r.part).map_err(|e| RunError::Value(e.to_string()))?;
                let separated = |axis: Vec3, span: f64| {
                    let extent = host
                        .axes
                        .iter()
                        .zip(host.size)
                        .map(|(a, s)| a.dot(axis).abs() * s)
                        .sum::<f64>();
                    (host.centre - v.centre).dot(axis).abs() + EPS >= (extent + span) / 2.0
                };
                assert!(
                    separated(Vec3::Y, v.width) || separated(Vec3::Z, v.height),
                    "blocked by {r:?}"
                );
            }
        }
        Ok(())
    }
}
