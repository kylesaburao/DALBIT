//! [`RoofDims`]: the Roof's named values (`studio/context/seoul_roof_dims.py`), each under its Python name with the
//! line it is assigned on ([`RoofDims::DATUMS`]). Left out: `SHOE_MARGIN` (one owner, the seat's line; the seat
//! constants), `FIT_TOL` (the tolerance table's row) and the `ACCEPT_*` figures with `Accepted` and `accepted`
//! (the Rust Roof replaces them with rules, `docs/detail-notes/62/rust-roof.md` section 6).

use crate::consts::source::{PyDatum, PyValue};

/// The Python file.
pub const ROOF_DIMS_PY: &str = "studio/context/seoul_roof_dims.py";

/// The Roof's named values, as associated constants (`RoofDims::RIB_W` is `seoul_roof_dims.RIB_W`).
#[derive(Clone, Copy, Debug)]
pub struct RoofDims;

/// A float datum of [`ROOF_DIMS_PY`].
const fn float(name: &'static str, line: usize, v: f64) -> PyDatum {
    datum(name, line, PyValue::Float(v))
}

/// An int datum of [`ROOF_DIMS_PY`].
const fn int(name: &'static str, line: usize, v: u32) -> PyDatum {
    datum(name, line, PyValue::Int(v as i64))
}

/// A string datum of [`ROOF_DIMS_PY`].
const fn text(name: &'static str, line: usize, v: &'static str) -> PyDatum {
    datum(name, line, PyValue::Str(v))
}

const fn datum(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: ROOF_DIMS_PY,
        line,
        item: None,
        value,
    }
}

impl RoofDims {
    /// The design S over the stage, at the plan root (`seoul_roof_dims.py:20`).
    pub const DESIGN_CENTRE_Z: f64 = 220.0;
    /// The design S at each mouth's crown (`:21`).
    pub const DESIGN_CROWN_Z: f64 = 180.0;
    /// The share of its design rise the edge's underside keeps over the drum's top (`:22`).
    pub const EDGE_RISE_SHARE: f64 = 0.5;
    /// S falls from the centre as (r / edge radius) to this power (`:25`).
    pub const CROWN_POWER: f64 = 2.0;
    /// The mouth arch's power (`:26`).
    pub const MOUTH_ARCH_POWER: f64 = 0.5;
    /// The arch's offset under that power (`:28`).
    pub const MOUTH_ARCH_EASE: f64 = 0.01;
    /// A spine's centre eases onto S's line over this much plan length (`:30`).
    pub const SPINE_EASE: f64 = 24.0;
    /// The spines' oak cladding round the truss's section, each side (`:31`).
    pub const SPINE_CLAD: f64 = 0.6;
    /// Each mouth's edge reaches this far past the drum's fins at its crown (`:34`).
    pub const MOUTH_SWELL: f64 = 30.0;
    /// The mouths' edges stay at least this far outside the fins' outer radius (`:35`).
    pub const DRY_MARGIN: f64 = 8.0;
    /// The angular smoothing's half-width at the centre, degrees (`:42`).
    pub const SMOOTH_MAX_DEG: f64 = 180.0;
    /// Samples of the edge's coefficient round the turn (`:43`).
    pub const SMOOTH_GRID: u32 = 3600;
    /// Near the outline the window opens over this many studs of arc (`:44`).
    pub const OUTLINE_BAND: f64 = 16.0;
    /// The window's half-width, studs of arc per stud in from the outline (`:46`).
    pub const OUTLINE_SLOPE: f64 = 2.0;
    /// The central-difference step of S's gradient (`:47`).
    pub const NORMAL_STEP: f64 = 0.25;
    /// Points per mouth when an edge or outline is sampled (`:48`).
    pub const EDGE_SAMPLES: u32 = 48;
    /// A rib's width (`:51`).
    pub const RIB_W: f64 = 1.6;
    /// A rib's depth (`:51`).
    pub const RIB_H: f64 = 3.2;
    /// A mouth's edge beam's width (`:52`).
    pub const EDGE_W: f64 = 4.0;
    /// A mouth's edge beam's depth (`:52`).
    pub const EDGE_H: f64 = 12.0;
    /// The tower edge's width (`:53`).
    pub const TOWER_EDGE_W: f64 = 3.0;
    /// The tower edge's depth (`:53`).
    pub const TOWER_EDGE_H: f64 = 8.0;
    /// The light line's width (`:54`).
    pub const EDGE_LIGHT_W: f64 = 0.6;
    /// The light line's thickness (`:54`).
    pub const EDGE_LIGHT_T: f64 = 0.2;
    /// The fan's focus stands this far behind each tower's spine spring (`:57`).
    pub const FAN_FOCUS_BACK: f64 = 120.0;
    /// Neighbouring ribs of one family are this far apart at [`Self::FAN_REF_DIST`] (`:58`).
    pub const RIB_PITCH: f64 = 8.0;
    /// The distance from the focus the pitch is measured at (`:59`).
    pub const FAN_REF_DIST: f64 = 360.0;
    /// The most ribs a family holds (`:60`).
    pub const FAN_MAX_RIBS: u32 = 400;
    /// The node plate's side (`:63`).
    pub const NODE_W: f64 = 2.6;
    /// The node plate's thickness (`:63`).
    pub const NODE_T: f64 = 0.5;
    /// Brass bolt caps per node (`:64`).
    pub const NODE_BOLTS: u32 = 4;
    /// A bolt cap's diameter (`:65`).
    pub const BOLT_CAP_D: f64 = 0.4;
    /// A bolt cap's height (`:65`).
    pub const BOLT_CAP_H: f64 = 0.2;
    /// A through-tenon stands this far past the member it passes (`:66`).
    pub const TENON_PROUD: f64 = 0.6;
    /// Every rib end stays this far (plan) off the root (`:67`).
    pub const HUB_CLEAR: f64 = 6.0;
    /// The boards on the ribs (`:71`).
    pub const DECK_T: f64 = 0.4;
    /// A shingle's thickness (`:72`).
    pub const SHINGLE_T: f64 = 0.2;
    /// Each course laps the one below by this (`:73`).
    pub const SHINGLE_LAP: f64 = 0.3;
    /// Shingle courses per rib bay along each family (`:74`).
    pub const COURSE_DIV: u32 = 4;
    /// A raised tile stands this far proud of its course (`:75`).
    pub const RAISED_PROUD: f64 = 0.4;
    /// The raised tiles' modulus (`:76`).
    pub const TILE_MOD: u32 = 7;
    /// The raised tiles' i factor (`:76`).
    pub const TILE_A: u32 = 1;
    /// The raised tiles' j factor (`:76`).
    pub const TILE_B: u32 = 3;
    /// Kit.Palette's name for the oak (`:80`).
    pub const OAK: &'static str = "Oak";
    /// Kit.Palette's name for the dark bronze steel (`:81`).
    pub const BRONZE: &'static str = "Fin";
    /// Kit.Palette's name for the bolt caps (`:82`).
    pub const BRASS: &'static str = "Brass";
    /// Kit.Palette's name for the shingles and raised tiles (`:83`).
    pub const SKIN: &'static str = "Stainless";
    /// Kit.Palette's name for the light lines (`:84`).
    pub const GLOW: &'static str = "Glow";
    /// Kit.Light's warm upward spot (`:85`).
    pub const UPLIGHT_KIND: &'static str = "GardenUplight";
    /// One uplight about this often along the spines and edge beams (`:86`).
    pub const UPLIGHT_PITCH: f64 = 24.0;
    /// The member end a spring's gap is measured from (`:89`).
    pub const SPRING_BOX_L: f64 = 6.0;
    /// The collecting beams the fit leaves out (`:92`).
    pub const DROPPED_RIG: [&'static str; 2] = [
        "rigging.portal_collecting_beam.001",
        "rigging.portal_collecting_beam.003",
    ];
    /// The tower whose seat has the exposed beam over it (`:95`).
    pub const SEAT_BEAM_TOWER: &'static str = "SkyGate";
    /// The archive's radial truss chords' role (`:98`).
    pub const ARCHIVE_CHORD: &'static str = "radial_truss_chord";
    /// The exposed beam over that seat (`:99`).
    pub const SEAT_BEAM: &'static str = "rigging.portal_collecting_beam.002";
    /// Every spring's end and shoe stays this clear of the rig's remaining members (`:101`).
    pub const BEAM_GAP: f64 = 2.0;
    /// The design shell's open band between the drum's fin crown and the roof's underside (`:105`).
    pub const DESIGN_OPEN_BAND: f64 = 40.0;
    /// That band at least, scaled with the edge (`:106`).
    pub const OPEN_BAND_MIN: f64 = Self::DESIGN_OPEN_BAND * Self::EDGE_RISE_SHARE;
    /// The roof's underside over a terrace's floor, at least (`:107`).
    pub const TERRACE_HEADROOM: f64 = 40.0;
    /// A ring's top under the spines' underside, at least (`:108`).
    pub const RING_CLEAR: f64 = 20.0;
    /// A show fixture or rig member under the roof's underside, at least (`:109`).
    pub const FIXTURE_CLEAR: f64 = 10.0;
    /// Heights sampled through the roof's band at the towers' faces (`:110`).
    pub const TOWER_SAMPLES: u32 = 9;
    /// A member's envelope box spans at most this much of its length (`:114`).
    pub const ENVELOPE_SEG: f64 = 24.0;
    /// The shell's envelope tiles' side (`:115`).
    pub const SHELL_TILE: f64 = 48.0;
    /// The smallest split tile near a tower edge (`:116`).
    pub const SHELL_TILE_MIN: f64 = 1.0;
    /// A spine envelope run near its spring rises at most this much (`:117`).
    pub const RUN_RISE: f64 = 0.5;
    /// The spine's centre line is sampled this often near its spring (`:118`).
    pub const RUN_STEP: f64 = 0.25;
    /// The dry zone's floor (`:119`).
    pub const STREET_Z: f64 = 0.0;
    /// The part budget's floor (`:123`).
    pub const BUDGET_MIN: u32 = 40000;
    /// The part budget's ceiling (`:123`).
    pub const BUDGET_MAX: u32 = 57000;
    /// The parts a node holds: the plate, its bolt caps, two tenon ends (`:124`).
    pub const PARTS_PER_NODE: u32 = 1 + Self::NODE_BOLTS + 2;

    /// The skin's top above S: the boards, a shingle and its lap, a raised tile's rise (`skin_up`, `:127`).
    #[must_use]
    pub fn skin_up() -> f64 {
        Self::DECK_T + Self::SHINGLE_T + Self::SHINGLE_LAP + Self::RAISED_PROUD
    }

    /// Every datum above with its Python line.
    pub const DATUMS: &'static [PyDatum] = &[
        float("DESIGN_CENTRE_Z", 20, Self::DESIGN_CENTRE_Z),
        float("DESIGN_CROWN_Z", 21, Self::DESIGN_CROWN_Z),
        float("EDGE_RISE_SHARE", 22, Self::EDGE_RISE_SHARE),
        float("CROWN_POWER", 25, Self::CROWN_POWER),
        float("MOUTH_ARCH_POWER", 26, Self::MOUTH_ARCH_POWER),
        float("MOUTH_ARCH_EASE", 28, Self::MOUTH_ARCH_EASE),
        float("SPINE_EASE", 30, Self::SPINE_EASE),
        float("SPINE_CLAD", 31, Self::SPINE_CLAD),
        float("MOUTH_SWELL", 34, Self::MOUTH_SWELL),
        float("DRY_MARGIN", 35, Self::DRY_MARGIN),
        float("SMOOTH_MAX_DEG", 42, Self::SMOOTH_MAX_DEG),
        int("SMOOTH_GRID", 43, Self::SMOOTH_GRID),
        float("OUTLINE_BAND", 44, Self::OUTLINE_BAND),
        float("OUTLINE_SLOPE", 46, Self::OUTLINE_SLOPE),
        float("NORMAL_STEP", 47, Self::NORMAL_STEP),
        int("EDGE_SAMPLES", 48, Self::EDGE_SAMPLES),
        float("RIB_W", 51, Self::RIB_W),
        float("RIB_H", 51, Self::RIB_H),
        float("EDGE_W", 52, Self::EDGE_W),
        float("EDGE_H", 52, Self::EDGE_H),
        float("TOWER_EDGE_W", 53, Self::TOWER_EDGE_W),
        float("TOWER_EDGE_H", 53, Self::TOWER_EDGE_H),
        float("EDGE_LIGHT_W", 54, Self::EDGE_LIGHT_W),
        float("EDGE_LIGHT_T", 54, Self::EDGE_LIGHT_T),
        float("FAN_FOCUS_BACK", 57, Self::FAN_FOCUS_BACK),
        float("RIB_PITCH", 58, Self::RIB_PITCH),
        float("FAN_REF_DIST", 59, Self::FAN_REF_DIST),
        int("FAN_MAX_RIBS", 60, Self::FAN_MAX_RIBS),
        float("NODE_W", 63, Self::NODE_W),
        float("NODE_T", 63, Self::NODE_T),
        int("NODE_BOLTS", 64, Self::NODE_BOLTS),
        float("BOLT_CAP_D", 65, Self::BOLT_CAP_D),
        float("BOLT_CAP_H", 65, Self::BOLT_CAP_H),
        float("TENON_PROUD", 66, Self::TENON_PROUD),
        float("HUB_CLEAR", 67, Self::HUB_CLEAR),
        float("DECK_T", 71, Self::DECK_T),
        float("SHINGLE_T", 72, Self::SHINGLE_T),
        float("SHINGLE_LAP", 73, Self::SHINGLE_LAP),
        int("COURSE_DIV", 74, Self::COURSE_DIV),
        float("RAISED_PROUD", 75, Self::RAISED_PROUD),
        int("TILE_MOD", 76, Self::TILE_MOD),
        int("TILE_A", 76, Self::TILE_A),
        int("TILE_B", 76, Self::TILE_B),
        text("OAK", 80, Self::OAK),
        text("BRONZE", 81, Self::BRONZE),
        text("BRASS", 82, Self::BRASS),
        text("SKIN", 83, Self::SKIN),
        text("GLOW", 84, Self::GLOW),
        text("UPLIGHT_KIND", 85, Self::UPLIGHT_KIND),
        float("UPLIGHT_PITCH", 86, Self::UPLIGHT_PITCH),
        float("SPRING_BOX_L", 89, Self::SPRING_BOX_L),
        datum("DROPPED_RIG", 92, PyValue::Strs(&Self::DROPPED_RIG)),
        text("SEAT_BEAM_TOWER", 95, Self::SEAT_BEAM_TOWER),
        text("ARCHIVE_CHORD", 98, Self::ARCHIVE_CHORD),
        text("SEAT_BEAM", 99, Self::SEAT_BEAM),
        float("BEAM_GAP", 101, Self::BEAM_GAP),
        float("DESIGN_OPEN_BAND", 105, Self::DESIGN_OPEN_BAND),
        datum(
            "OPEN_BAND_MIN",
            106,
            PyValue::Expr("DESIGN_OPEN_BAND * EDGE_RISE_SHARE"),
        ),
        float("TERRACE_HEADROOM", 107, Self::TERRACE_HEADROOM),
        float("RING_CLEAR", 108, Self::RING_CLEAR),
        float("FIXTURE_CLEAR", 109, Self::FIXTURE_CLEAR),
        int("TOWER_SAMPLES", 110, Self::TOWER_SAMPLES),
        float("ENVELOPE_SEG", 114, Self::ENVELOPE_SEG),
        float("SHELL_TILE", 115, Self::SHELL_TILE),
        float("SHELL_TILE_MIN", 116, Self::SHELL_TILE_MIN),
        float("RUN_RISE", 117, Self::RUN_RISE),
        float("RUN_STEP", 118, Self::RUN_STEP),
        float("STREET_Z", 119, Self::STREET_Z),
        int("BUDGET_MIN", 123, Self::BUDGET_MIN),
        int("BUDGET_MAX", 123, Self::BUDGET_MAX),
        datum("PARTS_PER_NODE", 124, PyValue::Expr("1 + NODE_BOLTS + 2")),
        datum("skin_up", 127, PyValue::Function),
    ];
}
