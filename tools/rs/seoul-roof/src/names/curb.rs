//! `CURB_WIDTH`: the curb's width per (tower, fin place), four named constants (director decision 1). The widths are
//! the Python curb's logged widths (survey B, `seoul_roof_curb.py`'s `_widths`: the largest extent of the parts the
//! fin holes dropped there); with fins cut exactly at their keep-outs, nothing is dropped whole, so the widths are
//! named values of their own.

use seoul_core::facts::tower_key::TowerKey;

/// GUST's fin 0.
pub const CURB_WIDTH_GUST_0: f64 = 44.85;
/// GUST's fin 1.
pub const CURB_WIDTH_GUST_1: f64 = 40.46;
/// NEEDLE's fin 0.
pub const CURB_WIDTH_NEEDLE_0: f64 = 45.11;
/// SKY GATE's fin 0.
pub const CURB_WIDTH_SKY_GATE_0: f64 = 27.89;

/// One fin's curb width.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct CurbWidth {
    /// The tower's key.
    pub tower: TowerKey,
    /// The fin's place (the curb sourceId's last field, `house.roof.fin_curb.<tower>.<fin>`).
    pub fin: u32,
    /// The width, studs.
    pub width: f64,
}

/// The four widths.
pub const CURB_WIDTH: [CurbWidth; 4] = [
    CurbWidth {
        tower: TowerKey::Gust,
        fin: 0,
        width: CURB_WIDTH_GUST_0,
    },
    CurbWidth {
        tower: TowerKey::Gust,
        fin: 1,
        width: CURB_WIDTH_GUST_1,
    },
    CurbWidth {
        tower: TowerKey::Needle,
        fin: 0,
        width: CURB_WIDTH_NEEDLE_0,
    },
    CurbWidth {
        tower: TowerKey::SkyGate,
        fin: 0,
        width: CURB_WIDTH_SKY_GATE_0,
    },
];

/// The width of `tower`'s fin `fin`, looked up by key; `None` for a fin the table doesn't name.
#[must_use]
pub fn curb_width(tower: TowerKey, fin: u32) -> Option<f64> {
    CURB_WIDTH
        .iter()
        .find(|c| c.tower == tower && c.fin == fin)
        .map(|c| c.width)
}
