//! The Kit values the Roof reads, by path, read through the kit crate at run time (never copied): Kit.Detail's
//! joint values, the Kit.Light kinds and the Kit.Palette swatches [`RoofDims`] names.

use cache::Fingerprint;
use kit::Kit;

use crate::consts::roof_dims::RoofDims;
use crate::consts::source::{PyDatum, PyValue};
use crate::error::Result;
use crate::tolerance::COPLANAR_TOL_PATH;

/// Kit.Detail's table.
pub const DETAIL: &str = "Detail";
/// Kit.Light's table.
pub const LIGHT: &str = "Light";
/// Kit.Palette's table.
pub const PALETTE: &str = "Palette";
/// A front's seam width, the root of the joint tolerances.
pub const SEAM_W_PATH: [&str; 2] = [DETAIL, "SEAM_W"];
/// The glass's thickness (`seoul_towers_values.KIT_GLASS_T = kit_scalar("GLASS_T")`; the seat's `SHOE_DEPTH` reads it).
pub const GLASS_T_PATH: [&str; 2] = [DETAIL, "GLASS_T"];
/// Two faces this close count as touching.
pub const JOINT_TOL_PATH: [&str; 2] = [DETAIL, "JOINT_TOL"];
/// Two faces this far apart never read as one.
pub const COPLANAR_SET_PATH: [&str; 2] = [DETAIL, "COPLANAR_SET"];
/// A joint's section share.
pub const JOINT_SECTION_PATH: [&str; 2] = [DETAIL, "JOINT_SECTION"];
/// A joint's aspect.
pub const JOINT_ASPECT_PATH: [&str; 2] = [DETAIL, "JOINT_ASPECT"];
/// The edge module's file (the line light's kind).
pub const ROOF_EDGES_PY: &str = "studio/context/seoul_roof_edges.py";
/// The mouths' line lights' Kit.Light kind (`LINE_LIGHT_KIND = rows.LIGHT_KIT + "Soffit"`, `seoul_roof_edges.py:92`).
pub const LINE_LIGHT_KIND: &str = "Soffit";

/// A Kit number and its fingerprint.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct KitNumber {
    /// The value.
    pub value: f64,
    /// The fingerprint of the text that decides it.
    pub fingerprint: Fingerprint,
}

impl KitNumber {
    /// The number at `path`.
    pub fn read(kit: &Kit, path: &[&str]) -> Result<Self> {
        Ok(Self {
            value: kit.number(path)?,
            fingerprint: kit.fingerprint(path)?,
        })
    }
}

/// Kit.Detail's joint values.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct KitDetail {
    /// `SEAM_W`.
    pub seam_w: KitNumber,
    /// `JOINT_TOL`.
    pub joint_tol: KitNumber,
    /// `COPLANAR_TOL`.
    pub coplanar_tol: KitNumber,
    /// `COPLANAR_SET`.
    pub coplanar_set: KitNumber,
    /// `JOINT_SECTION`.
    pub joint_section: KitNumber,
    /// `JOINT_ASPECT`.
    pub joint_aspect: KitNumber,
}

impl KitDetail {
    /// Reads the six from `kit`.
    pub fn load(kit: &Kit) -> Result<Self> {
        Ok(Self {
            seam_w: KitNumber::read(kit, &SEAM_W_PATH)?,
            joint_tol: KitNumber::read(kit, &JOINT_TOL_PATH)?,
            coplanar_tol: KitNumber::read(kit, &COPLANAR_TOL_PATH)?,
            coplanar_set: KitNumber::read(kit, &COPLANAR_SET_PATH)?,
            joint_section: KitNumber::read(kit, &JOINT_SECTION_PATH)?,
            joint_aspect: KitNumber::read(kit, &JOINT_ASPECT_PATH)?,
        })
    }
}

/// The Kit entries the Roof names: the two Kit.Light kinds, then [`RoofDims`]' Kit.Palette swatches.
#[must_use]
pub fn named_entries() -> Vec<[&'static str; 2]> {
    let mut out = vec![[LIGHT, LINE_LIGHT_KIND], [LIGHT, RoofDims::UPLIGHT_KIND]];
    for swatch in [
        RoofDims::OAK,
        RoofDims::BRONZE,
        RoofDims::BRASS,
        RoofDims::SKIN,
        RoofDims::GLOW,
    ] {
        out.push([PALETTE, swatch]);
    }
    out
}

/// The fingerprint of each entry [`named_entries`] lists, in its order: an error names an entry Kit doesn't hold.
pub fn entry_fingerprints(kit: &Kit) -> Result<Vec<Fingerprint>> {
    named_entries()
        .iter()
        .map(|path| {
            kit.table(path)?;
            Ok(kit.fingerprint(path)?)
        })
        .collect()
}

/// The datum of [`LINE_LIGHT_KIND`].
pub const DATUMS: &[PyDatum] = &[PyDatum {
    name: "LINE_LIGHT_KIND",
    file: ROOF_EDGES_PY,
    line: 92,
    item: None,
    value: PyValue::Tail(LINE_LIGHT_KIND),
}];
