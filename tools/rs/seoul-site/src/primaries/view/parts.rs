//! What a [`super::SiteView`] is made from ([`ViewInputs`], the layer 2 facts) and a head as the fills read it
//! ([`ViewHead`]).

use crate::facts::{ArchiveFacts, District, DistrictBlock, Face, Footprint, Head, PlanRect, PlateOpening, SiteFrame};
use crate::names::ids::OpeningName;

/// A service head as the fills read it: its box and walls (`site.head.<head>`) with its eaves and door as the frame
/// fitted them.
#[derive(Clone, Debug, PartialEq)]
pub struct ViewHead {
    /// The opening's key and Python name.
    pub opening_name: OpeningName,
    /// The head's box.
    pub rect: PlanRect,
    /// The opening.
    pub opening: PlanRect,
    /// The walled sides.
    pub walls: Vec<u8>,
    /// The sides the roof overhangs.
    pub eaves: Vec<u8>,
    /// The door's face: the frame's, else (a give-up) Below's.
    pub door: Face,
    /// Whether the frame found a face its door clears the owners on (`false`: `Site.lost_doors`).
    pub door_placed: bool,
    /// The door's span, when Below's is placed.
    pub span: Option<[f64; 2]>,
}

/// The layer 2 facts a [`SiteView`] is made from.
#[derive(Clone, Debug)]
pub struct ViewInputs {
    /// `site.district.main`.
    pub district: District,
    /// `site.district_block.main`.
    pub block: DistrictBlock,
    /// `site.archive.main`.
    pub archive: ArchiveFacts,
    /// `site.frame.main`.
    pub frame: SiteFrame,
    /// `site.plate.main`.
    pub plate: Vec<PlanRect>,
    /// Each footprint, in `TOWER_NAMES` order.
    pub footprints: Vec<Footprint>,
    /// Each `site.opening.<o>`, in `OPENINGS` order.
    pub openings: Vec<Option<PlateOpening>>,
    /// Each `site.head.<h>`, in `HEADS` order.
    pub heads: Vec<Option<Head>>,
}
