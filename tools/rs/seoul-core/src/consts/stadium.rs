//! `studio/context/seoul_stadium_dims.py`'s values (brief 42, s2) under its names: the drum's radii and heights, the
//! openings, the galleries and the arrival. Archive metres and degrees. The towers, the stadium's joints and the Roof
//! read them.

use crate::consts::source::{PyDatum, PyValue};

/// The drum's values.
pub const STADIUM_DIMS_PY: &str = "studio/context/seoul_stadium_dims.py";

/// `RING_FACETS`: facets of every ring at the drum's scale.
/// Python: `seoul_stadium_dims.py:19`.
pub const RING_FACETS: usize = 120;
/// `RING_PHASE`: a facet vertex at archive 0 degrees.
/// Python: `seoul_stadium_dims.py:20`.
pub const RING_PHASE: f64 = 0.0;
/// `BAY_DEG`: one archive fascia arc per bay.
/// Python: `seoul_stadium_dims.py:23`.
pub const BAY_DEG: f64 = 3.0;
/// `GLAZING_R`: the fascia's centreline, the drum's glazing line.
/// Python: `seoul_stadium_dims.py:24`.
pub const GLAZING_R: f64 = 74.6;
/// `GLAZING_T`: the fascia's thickness.
/// Python: `seoul_stadium_dims.py:25`.
pub const GLAZING_T: f64 = 0.42;
/// `FIN_R0`: the fins' inner radius, the joints' seam.
/// Python: `seoul_stadium_dims.py:26`.
pub const FIN_R0: f64 = 74.81;
/// `FIN_R1`: the fins' outer radius.
/// Python: `seoul_stadium_dims.py:26`.
pub const FIN_R1: f64 = 75.6;
/// `FOOT_GLOW_W`: the foot band's Glow strip in front of the fins' feet.
/// Python: `seoul_stadium_dims.py:27`.
pub const FOOT_GLOW_W: f64 = 0.12;
/// `FOOT_LIP_W`: the stone lip in front of the strip.
/// Python: `seoul_stadium_dims.py:28`.
pub const FOOT_LIP_W: f64 = 0.15;
/// `DRUM_TOP`: the drum's top (answer 15).
/// Python: `seoul_stadium_dims.py:29`.
pub const DRUM_TOP: f64 = 20.1;
/// `EXIT_CLEAR`: an exit route's width.
/// Python: `seoul_stadium_dims.py:42`.
pub const EXIT_CLEAR: f64 = 5.0;
/// `OPENING_FRAME`: every opening's frame width in the glazing line.
/// Python: `seoul_stadium_dims.py:49`.
pub const OPENING_FRAME: f64 = 0.3;
/// The exits' count (`EXITS`: `range(1, 13)`).
/// Python: `seoul_stadium_dims.py:70`.
pub const EXIT_COUNT: usize = 12;
/// `exit_deg`'s first exit's bearing.
/// Python: `seoul_stadium_dims.py:55`.
const EXIT_FIRST_DEG: f64 = 15.0;
/// `exit_deg`'s pitch between exits.
/// Python: `seoul_stadium_dims.py:55`.
const EXIT_PITCH_DEG: f64 = 30.0;

/// A joint's gallery (`GALLERIES`' rows): its key (s3's entrance key), its bearing and the archive's route id there.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Gallery {
    /// The key (`"GalleryA"`).
    pub key: &'static str,
    /// The bearing, archive degrees.
    pub deg: f64,
    /// The archive route's id.
    pub source: &'static str,
}

/// `GalleryA`.
/// Python: `seoul_stadium_dims.py:66`.
pub const GALLERY_A: &str = "GalleryA";
/// `GalleryB`.
/// Python: `seoul_stadium_dims.py:67`.
pub const GALLERY_B: &str = "GalleryB";
/// `GalleryC`.
/// Python: `seoul_stadium_dims.py:68`.
pub const GALLERY_C: &str = "GalleryC";

/// `GALLERIES`: the three joints (answers 88 and 89), in the Python's order.
/// Python: `seoul_stadium_dims.py:66`.
pub const GALLERIES: [Gallery; 3] = [
    Gallery {
        key: GALLERY_A,
        deg: 90.0,
        source: "operations.public_entry_route.001",
    },
    Gallery {
        key: GALLERY_B,
        deg: 330.0,
        source: "operations.public_entry_route.002",
    },
    Gallery {
        key: GALLERY_C,
        deg: 210.0,
        source: "operations.public_entry_route.003",
    },
];

/// `ARRIVAL`: the 4th grand entrance (answer 14), as a gallery row.
/// Python: `seoul_stadium_dims.py:69`.
pub const ARRIVAL: Gallery = Gallery {
    key: "Arrival",
    deg: 270.0,
    source: "house.stadium.arrival_portal.001",
};

/// `exit_deg(n)`: exit n's centre, archive degrees (`15.0 + 30.0 * (n - 1)`).
#[must_use]
pub fn exit_deg(n: usize) -> f64 {
    // n is an exit number, at most EXIT_COUNT, so the cast is exact
    #[allow(clippy::cast_precision_loss)]
    let k = (n - 1) as f64;
    EXIT_FIRST_DEG + EXIT_PITCH_DEG * k
}

/// `outer_apothem()`: the foot band plinth's outer face (metres, an apothem), `FIN_R1 + FOOT_GLOW_W + FOOT_LIP_W`.
#[must_use]
pub fn outer_apothem() -> f64 {
    FIN_R1 + FOOT_GLOW_W + FOOT_LIP_W
}

/// The gallery row named `key` in [`GALLERIES`].
#[must_use]
pub fn gallery(key: &str) -> Option<&'static Gallery> {
    GALLERIES.iter().find(|g| g.key == key)
}

const fn at(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: STADIUM_DIMS_PY,
        line,
        item: None,
        value,
    }
}

/// The datum rows of this module's constants with their Python lines.
pub const DATUMS: &[PyDatum] = &[
    at("FIN_R0", 26, PyValue::Float(FIN_R0)),
    at("FIN_R1", 26, PyValue::Float(FIN_R1)),
    at("DRUM_TOP", 29, PyValue::Float(DRUM_TOP)),
    at("BAY_DEG", 23, PyValue::Float(BAY_DEG)),
    at("RING_PHASE", 20, PyValue::Float(RING_PHASE)),
    PyDatum {
        item: Some(0),
        ..at("ARRIVAL", 69, PyValue::Str(ARRIVAL.key))
    },
    PyDatum {
        item: Some(1),
        ..at("ARRIVAL", 69, PyValue::Float(ARRIVAL.deg))
    },
    PyDatum {
        item: Some(2),
        ..at("ARRIVAL", 69, PyValue::Str(ARRIVAL.source))
    },
];

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn exits_and_the_plinth() {
        assert_eq!(exit_deg(1), 15.0);
        assert_eq!(exit_deg(EXIT_COUNT), 345.0);
        // python3 -I -c 'print(repr(75.6 + 0.12 + 0.15))' prints 75.87
        assert_eq!(outer_apothem(), 75.87);
        assert_eq!(gallery(GALLERY_C).map(|g| g.deg), Some(210.0));
    }
}
