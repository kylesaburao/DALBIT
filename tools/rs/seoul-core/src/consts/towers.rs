//! The Towers' values other sections read: row classes (Meta components the Roof's rules class Towers rows by), the
//! slot's band, the tower kit's band (its height read from Kit at run time) and the megaframes' Tower white strip
//! (finish, flags and section) the Stadium's show lines share. The seat's constants (`SHOE_ROLE`, `SLOT_W`,
//! `SET` and the rest) are the seat's own.

use cache::Fingerprint;
use kit::Kit;

use crate::consts::source::{PyDatum, PyValue};
use crate::error::Result;
use crate::rows::names::{FINISH_KIT, FINISH_KIT_SEP, FLAG_DECOR, FLAG_NO_SHADOW, FLAG_STRUCTURAL};

/// The roof brace's module.
pub const ROOF_BRACE_PY: &str = "studio/context/seoul_towers_roof_brace.py";
/// The kit fin's module.
pub const TOWERKIT_FIN_PY: &str = "studio/context/seoul_towerkit_fin.py";
/// The kit cap's module.
pub const TOWERKIT_CAP_PY: &str = "studio/context/seoul_towerkit_cap.py";
/// The fill cuts' module.
pub const FILL_CUTS_PY: &str = "studio/context/seoul_towers_fill_cuts.py";
/// The tower kit's values.
pub const TOWERKIT_VALUES_PY: &str = "studio/context/seoul_towerkit_values.py";
/// The towers' megaframes' values.
pub const FRAME_VALUES_PY: &str = "studio/context/seoul_towers_frame_values.py";

/// The bearer beam's rows' Meta component (`seoul_towers_roof_brace.py:96`).
pub const BEARER_BEAM_ROLE: &str = "roofseat_bearer_beam";
/// A kit fin's Meta component (`seoul_towerkit_fin.COMPONENT`, `:60`).
pub const COMPONENT: &str = "tower_fin";
/// A kit pilaster's Meta component (`seoul_towerkit_fin.COMPONENT_PILASTER`, `:61`).
pub const COMPONENT_PILASTER: &str = "tower_pilaster";
/// A kit cap stone's Meta component (`seoul_towerkit_cap.py:44`).
pub const COMPONENT_CAP: &str = "cap_stone";
/// The slot's lit band height (`seoul_towers_fill_cuts.py:77`).
pub const SLOT_H: f64 = 3.0;
/// The Kit table the tower kit's sizes live in (`seoul_towerkit_values.KIT_TABLE`, `:64`).
pub const KIT_TABLE: &str = "SeoulTowerKit";
/// The tower kit's band height's Kit key (`BAND_H = kit("BAND_H")`, `seoul_towerkit_values.py:105`).
pub const BAND_H_KEY: &str = "BAND_H";
/// The Kit table whose `Finish` holds the kit's finishes (`seoul_towerkit_values.TOWERS_TABLE`, `:65`).
pub const TOWERS_TABLE: &str = "SeoulTowers";
/// The bands' finish entry (`BAND = _K + "TowerBand"`, `seoul_towerkit_values.py:189`).
pub const BAND: &str = "TowerBand";
/// The lit edges' finish entry, Tower white (answer 54; `WHITE`'s last operand, `seoul_towers_frame_values.py:23`).
pub const TOWER_WHITE: &str = "TowerWhite";
/// A Tower white strip's flags: decor, no shadow, locked as all Seoul is (`LIT = SR.FLAG_DECOR + SR.FLAG_NO_SHADOW +
/// SR.FLAG_STRUCTURAL`, `seoul_towers_frame_values.py:25`), in that order.
pub const LIT: [char; 3] = [FLAG_DECOR, FLAG_NO_SHADOW, FLAG_STRUCTURAL];
/// A Tower white strip's square section, centred on a member's outer edge (`STRIP`, `seoul_towers_frame_values.py:66`).
pub const STRIP: f64 = 1.0;

/// The bands' finish as rows write it (`K:SeoulTowers.TowerBand`).
#[must_use]
pub fn band_finish() -> String {
    format!("{FINISH_KIT}{TOWERS_TABLE}{FINISH_KIT_SEP}{BAND}")
}

/// The lit strips' finish as rows write it (`WHITE`, `K:SeoulTowers.TowerWhite`).
#[must_use]
pub fn white_finish() -> String {
    format!("{FINISH_KIT}{TOWERS_TABLE}{FINISH_KIT_SEP}{TOWER_WHITE}")
}

/// The lit strips' flags as rows write them ([`LIT`]).
#[must_use]
pub fn lit_flags() -> String {
    LIT.iter().collect()
}

/// The tower kit's band height, Kit.SeoulTowerKit.BAND_H, with its fingerprint.
pub fn band_h(kit: &Kit) -> Result<(f64, Fingerprint)> {
    let path = [KIT_TABLE, BAND_H_KEY];
    Ok((kit.number(&path)?, kit.fingerprint(&path)?))
}

const fn at(file: &'static str, name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file,
        line,
        item: None,
        value,
    }
}

/// Every datum above with its Python line.
pub const DATUMS: &[PyDatum] = &[
    at(ROOF_BRACE_PY, "BEARER_BEAM_ROLE", 96, PyValue::Str(BEARER_BEAM_ROLE)),
    at(TOWERKIT_FIN_PY, "COMPONENT", 60, PyValue::Str(COMPONENT)),
    at(
        TOWERKIT_FIN_PY,
        "COMPONENT_PILASTER",
        61,
        PyValue::Str(COMPONENT_PILASTER),
    ),
    at(TOWERKIT_CAP_PY, "COMPONENT_CAP", 44, PyValue::Str(COMPONENT_CAP)),
    at(FILL_CUTS_PY, "SLOT_H", 77, PyValue::Float(SLOT_H)),
    at(TOWERKIT_VALUES_PY, "KIT_TABLE", 64, PyValue::Str(KIT_TABLE)),
    at(TOWERKIT_VALUES_PY, "TOWERS_TABLE", 65, PyValue::Str(TOWERS_TABLE)),
    at(TOWERKIT_VALUES_PY, "BAND_H", 105, PyValue::CallOf(BAND_H_KEY)),
    at(TOWERKIT_VALUES_PY, "BAND", 189, PyValue::Tail(BAND)),
    at(FRAME_VALUES_PY, "WHITE", 23, PyValue::Tail(TOWER_WHITE)),
    at(
        FRAME_VALUES_PY,
        "LIT",
        25,
        PyValue::Expr("SR.FLAG_DECOR + SR.FLAG_NO_SHADOW + SR.FLAG_STRUCTURAL"),
    ),
    at(FRAME_VALUES_PY, "STRIP", 66, PyValue::Float(STRIP)),
];
