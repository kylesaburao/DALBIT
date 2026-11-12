//! `DETAIL`'s sections, one struct each, field names the Python keys.

use serde::{Deserialize, Serialize};

/// Floor lines, lit panels and their people (`DETAIL["floor"]`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct FloorDetail {
    /// The slab edge's half height.
    pub edge: f64,
    /// The spandrel proud of the glass line.
    pub spandrel_out: f64,
    /// A lit panel's thickness.
    pub lit_t: f64,
    /// The shortest lit panel on a partly covered face.
    pub lit_min: f64,
    /// The gap past the covered part.
    pub lit_gap: f64,
    /// The latest start, a share of the half face.
    pub lit_start: f64,
    /// The length range, shares of the half face.
    pub lit_len: [f64; 2],
    /// A person's margin from the panel ends.
    pub person_margin: f64,
    /// A person's width range.
    pub person_w: [f64; 2],
    /// A person's height range.
    pub person_h: [f64; 2],
    /// A person's outer face off the glass.
    pub person_d: f64,
    /// The pitch a panel's ends keep on the face's member grid (`2 * person_margin`).
    pub lit_pitch: f64,
}

/// Brass lines on decks, eaves and bridges (`DETAIL["brass"]`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct BrassDetail {
    /// Proud of the surface.
    pub proud: f64,
    /// Half height.
    pub half: f64,
}

/// Junction and garden lawns (`DETAIL["lawn"]`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct LawnDetail {
    /// In from the deck edge.
    pub inset: f64,
    /// Height.
    pub h: f64,
}

/// Trees (`DETAIL["tree"]`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct TreeDetail {
    /// The trunk's section.
    pub trunk: f64,
    /// The upper canopy, a share of the lower.
    pub top: f64,
    /// The canopy's turn in degrees.
    pub yaw: f64,
}

/// Junction floors (`DETAIL["junction"]`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct JunctionDetail {
    /// A column brass ring's height.
    pub ring_h: f64,
    /// A column brass ring's reach proud of the column.
    pub ring_out: f64,
    /// Balustrade glass in from the corners.
    pub glass_end: f64,
    /// Balustrade glass inside the deck edge, from and to.
    pub glass_d: [f64; 2],
    /// Balustrade glass height.
    pub glass_h: f64,
    /// The rail inside the deck edge, from and to.
    pub rail_d: [f64; 2],
    /// The rail's top.
    pub rail_top: f64,
    /// The room's lit ceiling inset.
    pub ceiling_in: f64,
    /// The lit ceiling's thickness.
    pub ceiling_h: f64,
    /// The dark core, a share.
    pub core: f64,
    /// Tables at -1, 0, 1 times this share of the half face.
    pub table_at: f64,
    /// A table's half width.
    pub table_half: f64,
    /// A table inside the room face, from and to.
    pub table_d: [f64; 2],
    /// A table's height.
    pub table_h: f64,
    /// Tree canopy sizes.
    pub tree: [f64; 2],
    /// The trunk's centre height.
    pub trunk_z: f64,
    /// The trunk's height.
    pub trunk_h: f64,
    /// The canopy's centre height.
    pub canopy_z: f64,
    /// The canopy's height.
    pub canopy_h: f64,
    /// The upper canopy's centre height.
    pub top_z: f64,
    /// The upper canopy's height.
    pub top_h: f64,
    /// A bench's half length.
    pub bench_half: f64,
    /// A bench's half depth.
    pub bench_d: f64,
    /// A bench's top.
    pub bench_top: f64,
}

/// The mast (`DETAIL["mast"]`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct MastDetail {
    /// The mast's radius.
    pub r: f64,
    /// Ring heights, shares of the mast above the crown.
    pub rings: [f64; 2],
    /// A ring's height.
    pub ring_h: f64,
    /// A ring's radius.
    pub ring_r: f64,
    /// The glow's size.
    pub glow: f64,
}

/// The crown (`DETAIL["crown"]`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct CrownDetail {
    /// The glass core, a share of the half sides.
    pub core: f64,
    /// The middle level, a share of the height.
    pub mid: f64,
    /// A post's half width.
    pub post: f64,
    /// A post's depth.
    pub post_d: f64,
    /// A ring beam's height.
    pub beam: f64,
    /// A ring beam's depth.
    pub beam_d: f64,
    /// The brace inset.
    pub brace_in: f64,
    /// The brace section.
    pub brace: f64,
}

/// The sky bridge (`DETAIL["bridge"]`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct BridgeDetail {
    /// The deck's width, a share of the narrower tower's depth.
    pub w: f64,
    /// The lit ceiling in from the sides.
    pub ceiling_in: f64,
    /// The lit ceiling's thickness.
    pub ceiling_h: f64,
    /// The glass sides in from the edge.
    pub glass_in: f64,
    /// The glass sides' half thickness.
    pub glass: f64,
    /// The trusses off the edge.
    pub truss_out: f64,
    /// A chord's half width.
    pub chord: f64,
    /// A chord's height.
    pub chord_h: f64,
    /// A post's half section.
    pub post: f64,
    /// A diagonal's section.
    pub diagonal: f64,
}

/// Open garden floors (`DETAIL["garden"]`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct GardenDetail {
    /// Columns this far in past their radius.
    pub col_gap: f64,
    /// The trunk's height, a share of the canopy size.
    pub trunk: f64,
    /// The canopy's height, a share.
    pub canopy_h: f64,
    /// The upper canopy's rise over the lower, a share.
    pub top_rise: f64,
    /// The upper canopy's height, a share.
    pub top_h: f64,
}

/// Air-taxi craft (`DETAIL["taxi"]`; shares of the taxi's length, diameter or pod radius where context_plan.py
/// says so).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct TaxiDetail {
    /// The brass band's thickness.
    pub band: f64,
    /// The band's reach past the body.
    pub band_d: f64,
    /// The band's place, a share of the half body.
    pub band_at: f64,
    /// The pylon's length and height.
    pub pylon: [f64; 2],
    /// Pods and pylons below the axis.
    pub drop: f64,
    /// A pod's length, a share of the length.
    pub pod_l: f64,
    /// The pod glow's thickness.
    pub glow: f64,
    /// The glow's diameter, a share of the pod radius.
    pub glow_dia: f64,
    /// The glow aft at this share of the length.
    pub glow_at: f64,
    /// The glow further aft.
    pub glow_back: f64,
    /// The nose and tail lights' size.
    pub light: [f64; 3],
    /// The lights in from the ends.
    pub light_in: f64,
    /// The lights above the axis.
    pub light_z: f64,
    /// The canopy's height.
    pub canopy_h: f64,
    /// The canopy's width, a share of the diameter.
    pub canopy_w: f64,
    /// The canopy ahead at this share of the length.
    pub canopy_at: f64,
    /// The canopy sunk into the body.
    pub canopy_sink: f64,
    /// The canopy frame's thickness, height and width share.
    pub frame: [f64; 3],
    /// The tail fin's size.
    pub fin: [f64; 3],
    /// The tail fin above the body.
    pub fin_z: f64,
    /// The skid's length share, height and width.
    pub skid: [f64; 3],
}
