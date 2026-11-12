//! 하늘문 SKY GATE's stone spec (`studio/context/seoul_tower_skygate.py` `_spec_of(ctx, site(ctx))`, `:549`, its
//! `base_spec`): a band on each `BANDED` block's top and one on each `FOOT_BANDED` block's foot (`band_tops`, `:401`),
//! the collar (its meeting outline) and the pilaster on block 0 round its housed rig column (`pilaster`,
//! `pilaster_proud`, `:487`: the plan's outline as it is). No zones.

use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::rig::RigEnvelope;
use seoul_core::facts::stone::{FaceKit, Proud, ProudKind, ProudLaw};

use crate::error::{Result, TowersError};
use crate::spec::face::{PilasterKit, column_id, faces, housed_column, in_front, pilaster_face, pilaster_plan};

/// The module's name in its errors.
const MODULE: &str = "seoul_tower_skygate";
/// `HOUSED_COLUMNS`: rig column 004, housed in a stone pilaster.
/// Python: `seoul_tower_skygate.py:166`.
pub const HOUSED_COLUMNS: [u32; 1] = [4];
/// `BLOCK_BASE`: block 0, the pilaster's block.
/// Python: `seoul_tower_skygate.py:177`.
pub const BLOCK_BASE: usize = 0;
/// `BLOCK_SLAB`.
/// Python: `seoul_tower_skygate.py:177`.
pub const BLOCK_SLAB: usize = 1;
/// `BLOCK_LINTEL`.
/// Python: `seoul_tower_skygate.py:177`.
pub const BLOCK_LINTEL: usize = 4;
/// `BANDED`: the blocks with a band on their top.
/// Python: `seoul_tower_skygate.py:181`.
pub const BANDED: [usize; 3] = [BLOCK_BASE, BLOCK_SLAB, BLOCK_LINTEL];
/// `FOOT_BANDED`: the blocks with a band on their foot, its top `BAND_H` up.
/// Python: `seoul_tower_skygate.py:182`.
pub const FOOT_BANDED: [usize; 1] = [BLOCK_LINTEL];

/// Block `i` of the form, or an error.
fn block(form: &PlacedForm, i: usize) -> Result<&seoul_core::facts::form::Block> {
    form.blocks
        .get(i)
        .ok_or_else(|| TowersError::value(format!("{MODULE}: the form has no block {i}")))
}

/// `band_tops(fm)`: the `BANDED` blocks' tops and the `FOOT_BANDED` blocks' foot bands' tops (`_foot_band_top`),
/// as a sorted set.
pub fn band_tops(form: &PlacedForm, kit: &FaceKit) -> Result<Vec<f64>> {
    let mut tops = Vec::new();
    for i in BANDED {
        tops.push(block(form, i)?.z1);
    }
    for i in FOOT_BANDED {
        tops.push(block(form, i)?.z0 + kit.band_h);
    }
    tops.sort_by(f64::total_cmp);
    tops.dedup();
    Ok(tops)
}

/// `pilasters` and `pilaster_proud`: the housed column's pilaster as proud stone (`EDGE_FIN`) from the drum's top
/// (the collar's) to its cap's top.
pub fn pilasters(form: &PlacedForm, rig: &[RigEnvelope], kit: &PilasterKit) -> Result<Vec<Proud>> {
    let fs = faces(block(form, BLOCK_BASE)?)?;
    let z0 = form.collar.1;
    let mut out = Vec::new();
    for n in HOUSED_COLUMNS {
        let column = housed_column(rig, &column_id(n), MODULE)?;
        let face = pilaster_face(&fs, &column, MODULE)?;
        let envelope = in_front(face, &column.envelope, None)?;
        let plan = pilaster_plan(face, &envelope, z0, column.top + kit.cover, kit)?;
        out.push(Proud {
            kind: ProudKind::Fin,
            z0,
            z1: plan.top,
            law: ProudLaw::Fixed(vec![plan.outline]),
        });
    }
    Ok(out)
}
