//! `roof.shell.main`'s rule: the Shell's parameters as `seoul_roof._params` resolves them (`seoul_roof.py:549`) and
//! the Shell built over the seats by `seoul_roofshell::build_shell`.

use geom::Vec2;
use geom::pymath::radians;
use seoul_core::consts::RoofDims;
use seoul_core::consts::seat::SHOE_MARGIN;
use seoul_core::consts::stadium::{ARRIVAL, FIN_R1};
use seoul_core::facts::shell::{Seat, ShellData, ShellParams};
use seoul_core::frames::{Frames, yaw};
use seoul_roofshell::build_shell;
use seoul_roofshell::turn::wrap;

use crate::primaries::band::heights;
use crate::primaries::error::Result;

/// `_params(ctx)`, with `shoe_depth` the seat's SHOE_DEPTH (`TIER.glass_in + Kit.Detail.GLASS_T`).
#[must_use]
pub fn params(f: &Frames, shoe_depth: f64) -> ShellParams {
    let (centre_z, mouth_crown_z) = heights(f);
    ShellParams {
        centre_z,
        mouth_crown_z,
        mouth_r: f.studs(FIN_R1) + RoofDims::MOUTH_SWELL,
        crown_power: RoofDims::CROWN_POWER,
        arch_power: RoofDims::MOUTH_ARCH_POWER,
        arch_ease: RoofDims::MOUTH_ARCH_EASE,
        smooth_max: radians(RoofDims::SMOOTH_MAX_DEG),
        smooth_grid: RoofDims::SMOOTH_GRID as usize,
        normal_step: RoofDims::NORMAL_STEP,
        focus_back: RoofDims::FAN_FOCUS_BACK,
        rib_pitch: RoofDims::RIB_PITCH,
        fan_ref: RoofDims::FAN_REF_DIST,
        fan_max: RoofDims::FAN_MAX_RIBS as usize,
        outline_band: RoofDims::OUTLINE_BAND,
        outline_slope: RoofDims::OUTLINE_SLOPE,
        arrival_axis: Some(wrap(radians(yaw(ARRIVAL.deg)))),
        landing_gap: Some(RoofDims::BEAM_GAP),
        landing_depth: Some(shoe_depth),
        landing_width: Some(RoofDims::EDGE_W),
        landing_margin: Some(SHOE_MARGIN),
    }
}

/// The Shell over the seats (any order) about the stage's centre `root`.
pub fn shell(root: Vec2, seats: Vec<Seat>, p: ShellParams) -> Result<ShellData> {
    Ok(build_shell(root, seats, p)?)
}
