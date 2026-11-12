//! The game's fit of the junction seat (brief 64 item 34.1, the director's approved fit): each rig portal column the
//! study houses (`STADIUM.columns`) stops at its real top as Production's committed page builds it, not at the study's
//! top: the top of its column envelope (its `Rig.Columns` row's built top with its cap plate, as
//! `seoul_production::envelope::portal_envelopes` reads the portal [`super::band::page_rig`] reads). The page's column
//! is the one whose plan centre lies in the study's column rectangle. The fit is the stage 1 input
//! [`SeatFit`] and a line per column in the map report ([`ColumnFit`]).

use seoul_core::facts::peers::RigPortal;
use seoul_core::facts::rig::RigRole;
use seoul_production::envelope::portal_envelopes;

use crate::names::StudyTower;
use crate::run::error::{Result, RunError};
use crate::study::site::{SeatFit, SiteData};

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
}

impl ColumnFit {
    /// The fit as one line of the map report.
    pub fn line(&self) -> String {
        format!(
            "fit: {} rig column {} casing and keep-out stop at its real top {} (Production's page), not the study's {}; \
             the seat is solid above it under its coping, and the drawing's casing from {} to {} is not built",
            self.tower.as_str(),
            self.id,
            self.real_top,
            self.study_top,
            self.real_top,
            self.study_top
        )
    }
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
            });
        }
        fit.column_tops.insert(tower.as_str().to_owned(), tops);
    }
    Ok((fit, lines))
}
