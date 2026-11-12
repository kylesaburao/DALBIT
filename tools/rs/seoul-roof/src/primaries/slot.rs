//! `roof.slot.<T>`'s rule: the lit glass slot between the roof's edge and a tower (answer 127) as a keep-out. A tower's
//! seat lines (`outline_at`: the stone without its fins pushed out by the standoff, `seoul_roof_kit_faces`) at the
//! TOWER_SAMPLES heights of the seat's band (the deck line less the spine's depth to the skin's top, the band the
//! tower edge reads, `seoul_roof.tower_edge`), each offset by SLOT_W (`seoul_towers_roof_seat.py:180`) with its arcs as
//! circumscribed chords, as convex prisms: a height's pieces stand from the height below it to the one above, so each
//! slab between two heights holds both its outlines. A kit tower's outline has no recess to bridge
//! (`bridged` keeps it whole). Built already offset and grown by nothing more (design section 4).

use geom::Vec2;
use graph::NodeId;
use keepout::KeepOut;
use seoul_core::consts::seat::SLOT_W;
use seoul_core::facts::RoofBand;
use serde::{Deserialize, Serialize};

use crate::error::RoofError;
use crate::names::keepout::SLOT;
use crate::primaries::band::band_heights;
use crate::primaries::error::Result;
use crate::primaries::keepoff::prisms;
use crate::primaries::offset::Offset;

/// The slot's facts: the seat's band and its seat lines at the band's heights.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct SlotLines {
    /// The seat's band.
    pub band: RoofBand,
    /// The heights, ascending.
    pub heights: Vec<f64>,
    /// The seat line at each height, counter-clockwise.
    pub outlines: Vec<Vec<Vec2>>,
}

/// The seat lines at the band's heights (`bridged_outlines` of a kit tower), from `outline_at`.
pub fn slot_lines(band: RoofBand, outline_at: &impl Fn(f64) -> Result<Vec<Vec2>>) -> Result<SlotLines> {
    let heights = band_heights(band.z0, band.z1);
    let outlines = heights.iter().map(|z| outline_at(*z)).collect::<Result<_>>()?;
    Ok(SlotLines {
        band,
        heights,
        outlines,
    })
}

/// The `slot` keep-outs, owned by `owner`.
pub fn keep_outs(owner: &NodeId, lines: &SlotLines) -> std::result::Result<Vec<KeepOut>, RoofError> {
    let n = lines.heights.len();
    let mut out = Vec::new();
    for (i, outline) in lines.outlines.iter().enumerate() {
        let z0 = lines.heights[i.saturating_sub(1)];
        let z1 = lines.heights[(i + 1).min(n - 1)];
        let pieces = Offset::new(outline, SLOT_W)?.pieces()?;
        out.extend(prisms(owner, SLOT, &pieces, z0, z1)?);
    }
    Ok(out)
}
