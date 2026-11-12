//! The rig's facts beyond the page peers' ([`crate::facts::peers`] holds `RigRing` and `Hanger`, the ring and hanger
//! node facts): [`PortalTop`] (`seoul_production_rigtable.portal_top`, `seoul_production_rigtable.py:209`) and
//! [`PaHang`] (a `Rig.Pa` row, `_pa_hangs`, `seoul_production.py:588`). Plan studs, z above the street.

use serde::{Deserialize, Serialize};

use crate::facts::peers::RigBar;
use crate::facts::production::compounds::ArrayModule;

/// The portal's built tops under the roof (`portal_top`'s `(rig_top, return_top)`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct PortalTop {
    /// The rig's top: the trusses' lowest underside less `FIXTURE_CLEAR` (`seoul_roof_dims.rig_top`).
    pub rig_top: f64,
    /// The return column's top: its nearest truss's deck line plus the skin (`deck_z` + `skin_up`).
    pub return_top: f64,
}

/// One central PA hang: its carrier (the carrier whose end is nearest the hanger's start), hanger and modules, top
/// first.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct PaHang {
    /// The carrier.
    pub carrier: RigBar,
    /// The hanger.
    pub hanger: RigBar,
    /// The modules, from 1 at the top.
    pub modules: Vec<ArrayModule>,
}
