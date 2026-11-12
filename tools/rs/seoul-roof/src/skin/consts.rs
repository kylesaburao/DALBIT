//! The skin's own values (`studio/context/seoul_roof_skin.py`, under their Python names, plan studs), the rules it
//! reads from Kit.Detail ([`SkinRules`]) and its levels over the boards' line (`high_lift`, `cap_lift`,
//! `spine_setback`, `tower_set`, `crown_t`, `_mid`).

use graph::{BuildError, BuildInputs, SourceId};
use seoul_core::consts::RoofDims;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_ASPECT_PATH, JOINT_TOL_PATH};
use seoul_core::consts::skin::{PIECE_MAX_OF_PITCH, RAISED_LIP};
use seoul_core::sources::{kit_number_from, kit_path};
use seoul_core::tolerance::COPLANAR_TOL_PATH;

use crate::error::RoofError;

/// The Kit.Detail values [`SkinRules`] holds.
pub const KIT_PATHS: [&[&str]; 4] = [
    &COPLANAR_SET_PATH,
    &COPLANAR_TOL_PATH,
    &JOINT_TOL_PATH,
    &JOINT_ASPECT_PATH,
];

/// [`KIT_PATHS`] as source items.
pub fn kit_sources() -> Result<Vec<SourceId>, RoofError> {
    KIT_PATHS.iter().map(|p| Ok(kit_path(p)?)).collect()
}

/// The skin's rules from a node's Kit inputs ([`kit_sources`]).
pub fn rules_from(inputs: &BuildInputs) -> Result<SkinRules, BuildError> {
    Ok(SkinRules {
        coplanar_set: kit_number_from(inputs, &COPLANAR_SET_PATH)?,
        coplanar_tol: kit_number_from(inputs, &COPLANAR_TOL_PATH)?,
        joint_tol: kit_number_from(inputs, &JOINT_TOL_PATH)?,
        joint_aspect: kit_number_from(inputs, &JOINT_ASPECT_PATH)?,
    })
}

/// `CAP_W` (`seoul_roof_skin.py:106`): the spine caps' width, over the seam where two lobes' courses meet.
pub const CAP_W: f64 = 3.0;
/// `CAP_SEG_OF_PITCH` (`seoul_roof_skin.py:107`): a spine cap's pieces are at most this many rib pitches long.
pub const CAP_SEG_OF_PITCH: f64 = 1.0;
/// `HEAD_STRIDE` (`seoul_roof_skin.py:108`): the head joints lie on every second ray of the second course pencil.
pub const HEAD_STRIDE: f64 = 2.0;
/// `SAG_MAX` (`seoul_roof_skin.py:111`) is this many `COPLANAR_SET`s: a plate is halved while S's sagitta passes it.
pub const SAG_MAX_OF_SET: f64 = 4.0;
/// `SAG_MIN_PIECE` (`seoul_roof_skin.py:112`): a plate isn't halved below this long.
pub const SAG_MIN_PIECE: f64 = 2.0;
/// `END_MAX_OF_PITCH` (`seoul_roof_skin.py:117`): an end triangle longer than this many rib pitches tapers.
pub const END_MAX_OF_PITCH: f64 = 0.5;
/// `SPLIT_DEPTH` (`seoul_roof_skin.py:118`): a strip with an edge never inside the lobe halves this often.
pub const SPLIT_DEPTH: u32 = 4;
/// `CLIP_INSET` (`seoul_roof_skin.py:122`): a strip's edge is clipped this far inside it.
pub const CLIP_INSET: f64 = 1e-4;
/// `END_PIECE_MIN` (`seoul_roof_skin.py:124`): a strip's end piece shorter than this may have its cut dropped.
pub const END_PIECE_MIN: f64 = 1.0;
/// `MIN_PIECE` (`seoul_roof_skin.py:126`): a cut closer than this to the last one is dropped.
pub const MIN_PIECE: f64 = 0.5;
/// `MIN_STRETCH` (`seoul_roof_skin.py:129`): a strip's whole stretch shorter than this is left out.
pub const MIN_STRETCH: f64 = 0.05;
/// `EPS` (`seoul_roof_skin.py:130`).
pub const EPS: f64 = 1e-9;

/// What the skin reads from Kit.Detail, with the values derived from them.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SkinRules {
    /// Kit.Detail's `COPLANAR_SET`.
    pub coplanar_set: f64,
    /// Kit.Detail's `COPLANAR_TOL` (`JOINT_GAP`, `seoul_roof_skin.py:113`: an end triangle's tapered plates stand
    /// this far apart).
    pub coplanar_tol: f64,
    /// Kit.Detail's `JOINT_TOL`.
    pub joint_tol: f64,
    /// Kit.Detail's `JOINT_ASPECT`.
    pub joint_aspect: f64,
}

impl SkinRules {
    /// `SAG_MAX`: a plate is halved while S's sagitta along it passes this.
    #[must_use]
    pub fn sag_max(&self) -> f64 {
        SAG_MAX_OF_SET * self.coplanar_set
    }

    /// `JOINT_GAP`.
    #[must_use]
    pub fn joint_gap(&self) -> f64 {
        self.coplanar_tol
    }

    /// `JOINT_HAIR` (`seoul_roof_skin.py:115`): a head joint opens this much past its plates' end faces' overhang.
    #[must_use]
    pub fn joint_hair(&self) -> f64 {
        self.joint_tol / 2.0
    }

    /// `WEDGE_MIN` (`seoul_roof_skin.py:128`): a part with a side under this is left out.
    #[must_use]
    pub fn wedge_min(&self) -> f64 {
        self.coplanar_set
    }

    /// `MIN_PLATE` (`seoul_roof_skin.py:121`): a raised tile narrower or shorter than this is left out.
    #[must_use]
    pub fn min_plate(&self) -> f64 {
        2.0 * RAISED_LIP
    }

    /// A shingle's longest plan length (`PIECE_MAX_OF_PITCH` rib pitches).
    #[must_use]
    pub fn piece_max(&self) -> f64 {
        PIECE_MAX_OF_PITCH * RoofDims::RIB_PITCH
    }

    /// An end triangle's longest plan length before it tapers (`END_MAX_OF_PITCH` rib pitches).
    #[must_use]
    pub fn end_max(&self) -> f64 {
        END_MAX_OF_PITCH * RoofDims::RIB_PITCH
    }

    /// `high_lift(d)`: the high courses' underside over the low courses'.
    #[must_use]
    pub fn high_lift(&self) -> f64 {
        RoofDims::SHINGLE_LAP
    }

    /// `cap_lift(d)`: the spine caps' underside over the boards' line, clear of the high courses' top.
    #[must_use]
    pub fn cap_lift(&self) -> f64 {
        self.high_lift() + RoofDims::SHINGLE_T + self.sag_max() + self.coplanar_set
    }

    /// `spine_setback(d)`: how far each lobe's shingles stop short of a spine's line, under its cap.
    #[must_use]
    pub fn spine_setback(&self) -> f64 {
        RoofDims::SHINGLE_T
    }

    /// `tower_set(d)`: how far the skin stops short of a tower edge.
    #[must_use]
    pub fn tower_set(&self) -> f64 {
        RoofDims::SHINGLE_T / 2.0 + 2.0 * self.coplanar_set
    }

    /// `crown_t(d)`: the crown cap's thickness, from the caps' top to the skin's top.
    #[must_use]
    pub fn crown_t(&self) -> f64 {
        RoofDims::skin_up() - RoofDims::DECK_T - self.cap_lift() - RoofDims::SHINGLE_T
    }

    /// `_mid(d, lift)`: the lift over S of a plate's mid-plane whose underside is `lift` over the boards' line.
    #[must_use]
    pub fn mid(&self, lift: f64) -> f64 {
        RoofDims::DECK_T + lift + RoofDims::SHINGLE_T / 2.0
    }
}

/// `COVER_EDGE_TOL` (`seoul_roof_skin_checks.py:28`): the coverage leaves this band along the outline open (the tower
/// edges and edge beams close it), so a corner fill no deeper than it is left out.
pub const COVER_EDGE_TOL: f64 = 0.5;
