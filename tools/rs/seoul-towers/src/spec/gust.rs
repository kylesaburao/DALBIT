//! 바람 GUST's stone spec (`studio/context/seoul_tower_gust.py` `base_spec`, `:433`): a band on each block's top
//! (`band_tops`), the collar (its meeting outline), a pilaster on block 1 round each housed rig column (`pilasters`,
//! `pilaster_proud`, `:680`: the corners on the face's line moved `SET` into the block) and the junction storey's zone
//! (`zones`, `:422`).

use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::rig::RigEnvelope;
use seoul_core::facts::stone::{Proud, ProudKind, ProudLaw, Zone};
use seoul_towerkit::plan::{EPS, edge_normal};

use crate::error::{Result, TowersError};
use crate::spec::face::{column_id, face_line, faces, housed_column, in_front, pilaster_face, pilaster_plan};
use crate::spec::values::GustValues;

/// The module's name in its errors.
const MODULE: &str = "seoul_tower_gust";
/// `HOUSED_COLUMNS`: rig columns 005 and 006, housed in pilasters on block 1.
/// Python: `seoul_tower_gust.py:170`.
pub const HOUSED_COLUMNS: [u32; 2] = [5, 6];
/// `KEEP_EVERY`: every second pier runs through MOONLIGHT's storey.
/// Python: `seoul_tower_gust.py:172`.
pub const KEEP_EVERY: u32 = 2;
/// Block 1, the pilasters' block (`f.faces(0)`).
const BLOCK1: usize = 0;

/// `band_tops()`: each block's top.
#[must_use]
pub fn band_tops(form: &PlacedForm) -> Vec<f64> {
    form.blocks.iter().map(|b| b.z1).collect()
}

/// `zones()`: the junction storey, keeping every `KEEP_EVERY`-th pier.
#[must_use]
pub fn zones(v: &GustValues) -> Vec<Zone> {
    vec![Zone {
        z0: v.junction_z0,
        z1: v.junction_z1,
        keep_every: KEEP_EVERY,
    }]
}

/// `pilasters` and `pilaster_proud`: each housed column's pilaster as proud stone (`EDGE_FIN`) from the collar's top
/// to its cap's top.
pub fn pilasters(form: &PlacedForm, rig: &[RigEnvelope], v: &GustValues) -> Result<Vec<Proud>> {
    let block = form
        .blocks
        .get(BLOCK1)
        .ok_or_else(|| TowersError::value(format!("{MODULE}: the form has no block 1")))?;
    let fs = faces(block)?;
    let z0 = form.collar.1;
    let set = v.pilaster.set;
    let mut out = Vec::new();
    for n in HOUSED_COLUMNS {
        let column = housed_column(rig, &column_id(n), MODULE)?;
        let face = pilaster_face(&fs, &column, MODULE)?;
        let envelope = in_front(face, &column.envelope, Some(EPS))?;
        let plan = pilaster_plan(face, &envelope, z0, column.top + v.pilaster.cover, &v.pilaster)?;
        let (a, b) = face_line(face, z0);
        let n = edge_normal(a, b)?;
        let outline = plan
            .outline
            .iter()
            .map(|&q| {
                let d = (q.x - a.x) * n.x + (q.y - a.y) * n.y;
                if d.abs() <= set {
                    geom::Vec2::new(q.x - n.x * set, q.y - n.y * set)
                } else {
                    q
                }
            })
            .collect();
        out.push(Proud {
            kind: ProudKind::Fin,
            z0,
            z1: plan.top,
            law: ProudLaw::Fixed(vec![outline]),
        });
    }
    Ok(out)
}
