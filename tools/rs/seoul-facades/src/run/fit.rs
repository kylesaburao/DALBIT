//! The game's fit of the junction seat (brief 64 item 34.1, the director's approved fit): each rig portal column the
//! study houses (`STADIUM.columns`) stops at its real top as Production's committed page builds it, not at the study's
//! top: the top of its column envelope (its `Rig.Columns` row's built top with its cap plate, as
//! `seoul_production::envelope::portal_envelopes` reads the portal [`super::band::page_rig`] reads). The page's column
//! is the one whose plan centre lies in the study's column rectangle. The fit is the stage 1 input
//! [`SeatFit`] and a line per column in the map report ([`ColumnFit`]); with it go Below's heads ([`heads`]), which the
//! seat keeps out of, and the drum's real face at each joint ([`drum`]): each tower's joint opening from its joint
//! record ([`joints`]) and the drum's outer line, which the passage's jambs stop short of.

use seoul_core::facts::peers::RigPortal;
use seoul_core::facts::rig::RigRole;
use seoul_production::envelope::portal_envelopes;

use crate::names::StudyTower;
use crate::run::error::{Result, RunError};
use std::collections::BTreeMap;

use seoul_core::facts::tower_key::TowerKey;

use seoul_core::facts::joint::JointRecord;
use seoul_towers::context::TowerContext;
use seoul_towers::drum_line::outer_line;
use seoul_towers::joint::joint;

use crate::game::ground::places::Places;
use crate::run::place::Form;
use crate::study::poly::Pt;
use crate::study::site::{Heads, SeatFit, SiteData};

/// One housed column's fit: the page's id, the study's top and the real top.
#[derive(Clone, Debug, PartialEq, serde::Serialize)]
pub struct ColumnFit {
    /// The tower.
    pub tower: StudyTower,
    /// The page's column id.
    pub id: String,
    /// The study's top (`STADIUM.columns`).
    pub study_top: f64,
    /// The real top (Production's page).
    pub real_top: f64,
    /// Whether the drawing houses it in a pilaster over the joint block (so draws no casing there).
    pub housed: bool,
}

impl ColumnFit {
    /// The fit as one line of the map report.
    pub fn line(&self) -> String {
        let above = if self.housed {
            "its pilaster over the joint block as drawn".to_owned()
        } else {
            format!(
                "the drawing's casing from {} to {} not built",
                self.real_top, self.study_top
            )
        };
        format!(
            "fit: {} rig column {} casing and keep-out stop at its real top {} (Production's page), not the study's {}; \
             the seat is solid above it under its coping, out of the roof's band, {above}",
            self.tower.as_str(),
            self.id,
            self.real_top,
            self.study_top
        )
    }
}

/// Below's heads in each tower's hall for the seat's fit ([`Heads`]), by the study tower's key, from the ground
/// level's places (Below's heads fact).
pub fn heads(places: &BTreeMap<TowerKey, Places>) -> BTreeMap<String, Heads> {
    let pts = |v: &[geom::Vec2]| v.iter().map(|p| [p.x, p.y]).collect();
    places
        .iter()
        .map(|(tower, p)| {
            (
                StudyTower::of_tower_key(*tower).as_str().to_owned(),
                Heads {
                    stair: pts(&p.stair),
                    shaft: pts(&p.shaft),
                },
            )
        })
        .collect()
}

/// Each tower's joint record (`seoul.towers.joint.<Tower>`) from its placed form in `forms`.
pub fn joints(cx: &TowerContext, forms: &BTreeMap<TowerKey, Form>) -> Result<BTreeMap<TowerKey, JointRecord>> {
    seoul_towers::towers::ALL
        .into_iter()
        .map(|tower| {
            let form = forms
                .get(&tower)
                .ok_or_else(|| RunError::Value(format!("no placed form for {}", tower.key())))?;
            Ok((tower, joint(&cx.frame, tower, &form.form, cx.lobby_top.value)?))
        })
        .collect()
}

/// The drum's real face at each joint for the seat's fit: each tower's opening edges (by the study tower's key) from
/// `joints`, and the drum's outer line (plan points), as [`SeatFit::openings`] and [`SeatFit::drum`] take them.
#[allow(clippy::type_complexity)]
pub fn drum(cx: &TowerContext, joints: &BTreeMap<TowerKey, JointRecord>) -> (BTreeMap<String, [Pt; 2]>, Vec<Pt>) {
    let openings = joints
        .iter()
        .map(|(tower, record)| {
            let [a, b] = record.opening.edges;
            (
                StudyTower::of_tower_key(*tower).as_str().to_owned(),
                [[a.x, a.y], [b.x, b.y]],
            )
        })
        .collect();
    let line = outer_line(&cx.frame).iter().map(|p| [p.x, p.y]).collect();
    (openings, line)
}

/// The seat fit from Production's `portal` for the study's `data`, with each column's line.
pub fn seat_fit(portal: &RigPortal, data: &SiteData) -> Result<(SeatFit, Vec<ColumnFit>)> {
    let mut fit = SeatFit::default();
    let mut lines = Vec::new();
    let envelopes = portal_envelopes(portal);
    for tower in StudyTower::BUILD_ORDER {
        let Some(cols) = data.stadium.columns.get(tower.as_str()) else {
            continue;
        };
        let mut tops = Vec::with_capacity(cols.len());
        for c in cols {
            let found = portal
                .columns
                .iter()
                .find(|p| p.row.c.x >= c[0] && p.row.c.x <= c[1] && p.row.c.y >= c[2] && p.row.c.y <= c[3])
                .ok_or_else(|| {
                    RunError::Value(format!(
                        "no Rig.Columns row in Production's page stands in {}'s study column {c:?}",
                        tower.as_str()
                    ))
                })?;
            let top = envelopes
                .iter()
                .find(|e| e.role == RigRole::Column && e.id == found.row.id)
                .map(|e| e.c.z + e.s.z / 2.0)
                .ok_or_else(|| RunError::Value(format!("no column envelope for {}", found.row.id)))?;
            tops.push(top);
            lines.push(ColumnFit {
                tower,
                id: found.row.id.clone(),
                study_top: c[4],
                real_top: top,
                housed: c[5] != 0.0,
            });
        }
        fit.column_tops.insert(tower.as_str().to_owned(), tops);
    }
    Ok((fit, lines))
}
