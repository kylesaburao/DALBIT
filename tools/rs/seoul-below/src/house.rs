//! The house values the lobby shell and the rule read, each from its one home through the kit crate by path
//! (`seoul_below_kit._read_house`: `VALUES.plan(n)` is `Kit.Plan.<n>`, `VALUES.detail(n)` is `Kit.Detail.<n>`), with
//! the kit's own derived sizes as it derives them.

use kit::Kit;

use crate::error::Result;

/// Kit's plan table (`Plan.luau`, `Kit.Plan`).
const PLAN: &str = "Plan";
/// Kit.Detail.
const DETAIL: &str = "Detail";

/// `seoul_below_kit.py:205`: the contract's single back-of-house door width (a wider door is a double).
pub const DOOR_W_SINGLE: f64 = 8.0;

/// The values (`H[...]` in the Python), by their Python names.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct House {
    /// `CLEAR_PRIMARY`: a primary route's clear width (`Plan.luau`), the shaft's set-back behind a tower door.
    pub clear_primary: f64,
    /// `CLEAR_AISLE`: an aisle's clear width (`Plan.luau`), the heads' set-in from the hall's outline.
    pub clear_aisle: f64,
    /// `SVC_SHAFT`: the house's service lift (`Plan.SVC_LIFT`, x0, y0, x1, y1) across its door face and deep.
    pub svc_shaft: (f64, f64),
    /// `Kit.Detail.JOINT_TOL`: the tolerance a rotated door zone's touch takes.
    pub joint_tol: f64,
    /// `DOOR_H`.
    pub door_h: f64,
    /// `DOOR_LEAF_T`.
    pub door_leaf_t: f64,
    /// `AVATAR_H`.
    pub avatar_h: f64,
    /// `LOWER_TILE`.
    pub lower_tile: f64,
    /// `HWA_CEILING_CLEAR`.
    pub hwa_ceiling_clear: f64,
    /// `WALL_T` (`PARTITION_T`).
    pub wall_t: f64,
    /// `SLAB_T` (`LANDING_SLAB`).
    pub slab_t: f64,
    /// `FINISH_T`.
    pub finish_t: f64,
    /// `JOINT`.
    pub joint: f64,
    /// `BAND`.
    pub band: f64,
    /// `TONE`.
    pub tone: f64,
    /// `CASING_W`.
    pub casing_w: f64,
    /// `SKIRTING_H`.
    pub skirting_h: f64,
    /// `SKIRTING_D`.
    pub skirting_d: f64,
    /// `DOWNLIGHT_RING`.
    pub downlight_ring: f64,
    /// `DOWNLIGHT_H`.
    pub downlight_h: f64,
    /// `GLOW_W`.
    pub glow_w: f64,
    /// `DIFFUSER_T`.
    pub diffuser_t: f64,
    /// `SERVICE_R`.
    pub service_r: f64,
    /// `SERVICE_T`.
    pub service_t: f64,
    /// `SERVICE_GRILLE`.
    pub service_grille: f64,
    /// `SERVICE_RIM`.
    pub service_rim: f64,
    /// `HARDWARE_T`.
    pub hardware_t: f64,
    /// `KICK_PLATE_DOOR`.
    pub kick_plate_door: f64,
    /// `DOOR_PULL_IN`.
    pub door_pull_in: f64,
    /// `DOOR_PULL_L`.
    pub door_pull_l: f64,
    /// `DOOR_PULL_R`.
    pub door_pull_r: f64,
    /// `DOOR_PULL_SET`.
    pub door_pull_set: f64,
    /// `SEAM_W`, also the kit's `LEAF_GAP`.
    pub seam_w: f64,
    /// `DOOR_OPENING_H`: `DOOR_H + CASING_W`.
    pub door_opening_h: f64,
    /// `FIT_OFF`: `max(SKIRTING_D, RECESS)`.
    pub fit_off: f64,
    /// `CASING_D`: `FIT_OFF + CASING_PROUD`.
    pub casing_d: f64,
}

impl House {
    /// Reads the values from Kit.
    pub fn read(kit: &Kit) -> Result<Self> {
        let p = |n: &str| kit.number(&[PLAN, n]);
        let d = |n: &str| kit.number(&[DETAIL, n]);
        let (door_h, casing_w) = (p("DOOR_H")?, d("CASING_W")?);
        let fit_off = d("SKIRTING_D")?.max(d("RECESS")?);
        let svc = kit
            .list(&[PLAN, "SVC_LIFT"])?
            .iter()
            .map(|v| match v {
                kit::Value::Number(n) => Ok(*n),
                _ => Err(crate::error::page("Plan.SVC_LIFT isn't four numbers")),
            })
            .collect::<Result<Vec<f64>>>()?;
        let [x0, y0, x1, y1] = svc.as_slice() else {
            return Err(crate::error::page("Plan.SVC_LIFT isn't four numbers"));
        };
        Ok(Self {
            clear_primary: p("CLEAR_PRIMARY")?,
            clear_aisle: p("CLEAR_AISLE")?,
            svc_shaft: (y1 - y0, x1 - x0),
            joint_tol: d("JOINT_TOL")?,
            door_h,
            door_leaf_t: p("DOOR_LEAF_T")?,
            avatar_h: p("AVATAR_H")?,
            lower_tile: p("LOWER_TILE")?,
            hwa_ceiling_clear: p("HWA_CEILING_CLEAR")?,
            wall_t: p("PARTITION_T")?,
            slab_t: p("LANDING_SLAB")?,
            finish_t: d("FINISH_T")?,
            joint: d("JOINT")?,
            band: d("BAND")?,
            tone: d("TONE")?,
            casing_w,
            skirting_h: d("SKIRTING_H")?,
            skirting_d: d("SKIRTING_D")?,
            downlight_ring: d("DOWNLIGHT_RING")?,
            downlight_h: d("DOWNLIGHT_H")?,
            glow_w: d("GLOW_W")?,
            diffuser_t: d("DIFFUSER_T")?,
            service_r: d("SERVICE_R")?,
            service_t: d("SERVICE_T")?,
            service_grille: d("SERVICE_GRILLE")?,
            service_rim: d("SERVICE_RIM")?,
            hardware_t: d("HARDWARE_T")?,
            kick_plate_door: d("KICK_PLATE_DOOR")?,
            door_pull_in: d("DOOR_PULL_IN")?,
            door_pull_l: d("DOOR_PULL_L")?,
            door_pull_r: d("DOOR_PULL_R")?,
            door_pull_set: d("DOOR_PULL_SET")?,
            seam_w: d("SEAM_W")?,
            door_opening_h: door_h + casing_w,
            fit_off,
            casing_d: fit_off + d("CASING_PROUD")?,
        })
    }
}
