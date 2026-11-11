//! The shared constructors' detailing (context_plan.py `DETAIL`), in studs unless a field says it is a share. Field
//! names are the Python keys; a pair or triple is a Python list of that length.

mod parts;

use serde::{Deserialize, Serialize};

pub use parts::{
    BrassDetail, BridgeDetail, CrownDetail, FloorDetail, GardenDetail, JunctionDetail, LawnDetail, MastDetail,
    TaxiDetail, TreeDetail,
};

/// context_plan.py `DETAIL`.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Detail {
    /// Floor lines and lit panels.
    pub floor: FloorDetail,
    /// Brass lines.
    pub brass: BrassDetail,
    /// Lawns.
    pub lawn: LawnDetail,
    /// Trees.
    pub tree: TreeDetail,
    /// Junction floors.
    pub junction: JunctionDetail,
    /// The mast.
    pub mast: MastDetail,
    /// The crown.
    pub crown: CrownDetail,
    /// The sky bridge.
    pub bridge: BridgeDetail,
    /// Open garden floors.
    pub garden: GardenDetail,
    /// Air-taxi craft.
    pub taxi: TaxiDetail,
}

/// `DETAIL["floor"]["person_margin"]`, which `lit_pitch` derives from.
const PERSON_MARGIN: f64 = 2.0;
/// How many person margins a lit panel's pitch is (context_plan.py `lit_pitch = 2 * person_margin`).
const LIT_PITCH_MARGINS: f64 = 2.0;

/// context_plan.py `DETAIL`, `lit_pitch` derived as the Python derives it.
pub const DETAIL: Detail = Detail {
    floor: FloorDetail {
        edge: 0.4,
        spandrel_out: 0.3,
        lit_t: 0.2,
        lit_min: 8.0,
        lit_gap: 1.0,
        lit_start: 0.3,
        lit_len: [0.4, 1.4],
        person_margin: PERSON_MARGIN,
        person_w: [1.2, 3.0],
        person_h: [4.5, 6.5],
        person_d: 0.8,
        lit_pitch: LIT_PITCH_MARGINS * PERSON_MARGIN,
    },
    brass: BrassDetail { proud: 0.1, half: 0.2 },
    lawn: LawnDetail { inset: 1.5, h: 0.6 },
    tree: TreeDetail {
        trunk: 2.0,
        top: 0.65,
        yaw: 45.0,
    },
    junction: JunctionDetail {
        ring_h: 0.6,
        ring_out: 0.3,
        glass_end: 1.0,
        glass_d: [1.0, 1.2],
        glass_h: 3.5,
        rail_d: [0.9, 1.3],
        rail_top: 3.9,
        ceiling_in: 0.5,
        ceiling_h: 0.6,
        core: 0.45,
        table_at: 0.5,
        table_half: 3.0,
        table_d: [3.0, 6.0],
        table_h: 2.6,
        tree: [16.0, 24.0],
        trunk_z: 8.0,
        trunk_h: 15.0,
        canopy_z: 15.0,
        canopy_h: 7.0,
        top_z: 20.5,
        top_h: 5.0,
        bench_half: 4.0,
        bench_d: 1.0,
        bench_top: 2.0,
    },
    mast: MastDetail {
        r: 3.0,
        rings: [0.35, 0.7],
        ring_h: 1.0,
        ring_r: 3.6,
        glow: 3.0,
    },
    crown: CrownDetail {
        core: 0.6,
        mid: 0.55,
        post: 3.0,
        post_d: 6.0,
        beam: 3.0,
        beam_d: 4.0,
        brace_in: 2.0,
        brace: 1.5,
    },
    bridge: BridgeDetail {
        w: 0.2,
        ceiling_in: 2.0,
        ceiling_h: 0.6,
        glass_in: 1.0,
        glass: 0.3,
        truss_out: 1.0,
        chord: 1.0,
        chord_h: 2.0,
        post: 0.6,
        diagonal: 0.8,
    },
    garden: GardenDetail {
        col_gap: 1.0,
        trunk: 0.6,
        canopy_h: 0.35,
        top_rise: 0.3,
        top_h: 0.25,
    },
    taxi: TaxiDetail {
        band: 0.4,
        band_d: 0.1,
        band_at: 0.3,
        pylon: [3.0, 0.6],
        drop: 0.5,
        pod_l: 0.4,
        glow: 0.3,
        glow_dia: 1.6,
        glow_at: 0.2,
        glow_back: 0.2,
        light: [0.6, 1.0, 1.0],
        light_in: 0.1,
        light_z: 0.6,
        canopy_h: 2.2,
        canopy_w: 0.7,
        canopy_at: 0.12,
        canopy_sink: 0.5,
        frame: [0.4, 2.4, 0.72],
        fin: [4.0, 3.0, 0.5],
        fin_z: 0.8,
        skid: [0.5, 0.4, 1.0],
    },
};
