//! A piece's kind and flags from its tag and material.
//!
//! **Kind** ([`kind_of`]), the first rule that holds: the park's builder makes a park piece and the ceiling's a ceiling
//! piece; the `collar` and `seal` helpers (whatever line calls them) a collar or seal piece; then the builder's site, by
//! the html line ranges in [`SITE_KINDS`] (GUST's crown and junction, NEEDLE's fins and crown, SKY GATE's terraces and
//! lintel); then the `band` helper a band piece and `plantTerrace` a terrace piece; anything else is a facade slice.
//!
//! **Flags** ([`flags`]): a piece of SKY GATE's park the park package names ([`park::study_flags`]: its walk surfaces
//! and guards collide, the water and the lobby's glass front don't) takes the park's flags; any other piece, one rule
//! by helper and material (the plan's section 6 item 5): the envelope collides (piers,
//! glass, bands' eaves and rails, the collar, crowns, slabs and soffits, the walkable surfaces and their guards); the
//! fine detail behind the glass line or in a recess is decor (no collide, no touch). A piece drawn through one of
//! [`DECOR_HELPERS`] (lattice bars, mullions, louvres, loggias, brackets, the lip lines, the trees) is decor whatever its
//! material; a piece drawn through one of [`MATERIAL_HELPERS`] (inline, the eave and rail profiles, bands, glass
//! slices, the collar, the seal) collides when its material is one of [`ENVELOPE_MATS`] and is decor otherwise. A
//! helper in neither list is an error. Every study piece casts a shadow and none is a Seat (the park's and terraces'
//! seats are their package's rows).

use super::error::ElementError;
use super::kind::Kind;
use crate::Result;
use crate::game::{RowFlags, park};
use crate::names::{Builder, Helper, Mat};
use crate::study::PieceTag;

/// One builder's html lines whose pieces are one kind.
#[derive(Clone, Copy, Debug)]
pub struct SiteKind {
    /// The builder.
    pub builder: Builder,
    /// The first line.
    pub first: u32,
    /// The last line.
    pub last: u32,
    /// The kind.
    pub kind: Kind,
}

/// The builders' site ranges by kind (the spec at eeda0bd9d, the lines the builders' site constants carry).
pub const SITE_KINDS: [SiteKind; 6] = [
    // `buildGust`'s `if (k === 3)` crown: the stone attic, its hanji and bitsal (lines 589 to 597).
    site(Builder::Gust, 589, 597, Kind::Crown),
    // `buildGust`'s junction storey and its roof (lines 608 to 632).
    site(Builder::Gust, 608, 632, Kind::Junction),
    // `buildNeedle`'s drum-side fin foot and the buttress fins with their joints and eaves (lines 685 to 759).
    site(Builder::Needle, 685, 759, Kind::Fin),
    // `buildNeedle`'s pagoda crown and finial (lines 769 to 792).
    site(Builder::Needle, 769, 792, Kind::Crown),
    // `buildGate`'s sky terraces with their furniture and lift stops (lines 815 to 858).
    site(Builder::Gate, 815, 858, Kind::Terrace),
    // `buildGate`'s lintel, the stone crown (lines 902 to 919).
    site(Builder::Gate, 902, 919, Kind::Crown),
];

/// The park's sections, each a run of `buildPark`'s html lines under one of its comments (lines 939 to 1010): the
/// forecourts, the ground (beds, bodies, paving, stairs, deck), the lift lobby, the pool, the jeongja, the deck's
/// furniture, the planting and the guards. A park element's `b` is its section's index here.
pub const PARK_SECTIONS: [[u32; 2]; 8] = [
    [939, 947],
    [948, 952],
    [953, 959],
    [960, 967],
    [968, 981],
    [982, 989],
    [990, 1006],
    [1007, 1010],
];

/// The helpers whose pieces are decor whatever their material: lattice bars, mullions, lines, louvres, loggias,
/// brackets, the lip profile's lines and the trees.
pub const DECOR_HELPERS: [Helper; 13] = [
    Helper::Bracket,
    Helper::Hbar,
    Helper::Vbar,
    Helper::Vline,
    Helper::FrameBars,
    Helper::DiagBars,
    Helper::GridBars,
    Helper::AjaCell,
    Helper::Louvres,
    Helper::Loggia,
    Helper::LipProf,
    Helper::Tree,
    Helper::PlantTerrace,
];

/// The helpers whose pieces collide by their material ([`ENVELOPE_MATS`]).
pub const MATERIAL_HELPERS: [Helper; 7] = [
    Helper::Inline,
    Helper::EaveProf,
    Helper::RailProf,
    Helper::Band,
    Helper::GlassSlices,
    Helper::Collar,
    Helper::Seal,
];

/// The envelope's materials: stone, the eaves' giwa, soffits, oak bands and decks, glass, the junction's warm glass,
/// the seal's block, the finial, and the walkable surfaces and guards (paving, lawn, rock, balustrade glass, rails).
pub const ENVELOPE_MATS: [Mat; 18] = [
    Mat::Stone,
    Mat::Giwa,
    Mat::Soffit,
    Mat::Oak,
    Mat::Glass,
    Mat::Glass0,
    Mat::Glass1,
    Mat::Glass2,
    Mat::GlassBox,
    Mat::Warm,
    Mat::Seal,
    Mat::SigAbronze,
    Mat::Pave,
    Mat::Lawn,
    Mat::Rock,
    Mat::Bglass,
    Mat::Rail,
    Mat::SigRail,
];

/// A [`SiteKind`] row.
const fn site(builder: Builder, first: u32, last: u32, kind: Kind) -> SiteKind {
    SiteKind {
        builder,
        first,
        last,
        kind,
    }
}

/// A piece's kind (the module's header).
pub fn kind_of(tag: &PieceTag) -> Kind {
    match (tag.builder, tag.helper) {
        (Builder::Park, _) => Kind::Park,
        (Builder::Ceiling, _) => Kind::Ceiling,
        (_, Helper::Collar) => Kind::Collar,
        (_, Helper::Seal) => Kind::Seal,
        _ => {
            let by_site = SITE_KINDS
                .iter()
                .find(|s| s.builder == tag.builder && (s.first..=s.last).contains(&tag.site));
            match (by_site, tag.helper) {
                (Some(s), _) => s.kind,
                (None, Helper::Band) => Kind::Band,
                (None, Helper::PlantTerrace) => Kind::Terrace,
                (None, _) => Kind::Slice,
            }
        }
    }
}

/// A park piece's section: its index in [`PARK_SECTIONS`].
pub fn park_section(tag: &PieceTag) -> Result<u32> {
    PARK_SECTIONS
        .iter()
        .position(|[a, b]| (*a..=*b).contains(&tag.site))
        .and_then(|i| u32::try_from(i).ok())
        .ok_or(ElementError::ParkSite(*tag).into())
}

/// A piece's flags (the module's header).
pub fn flags(tag: &PieceTag, mat: Mat) -> Result<RowFlags> {
    if let Some(park) = park::study_flags(tag) {
        return Ok(park);
    }
    let collide = if DECOR_HELPERS.contains(&tag.helper) {
        false
    } else if MATERIAL_HELPERS.contains(&tag.helper) {
        ENVELOPE_MATS.contains(&mat)
    } else {
        return Err(ElementError::UnlistedHelper(tag.helper).into());
    };
    Ok(RowFlags {
        collide,
        seat: false,
        shadow: true,
    })
}
