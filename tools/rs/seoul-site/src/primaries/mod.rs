//! Layer 2: the keep-out producers, each reserving its class (`names::keepout`) before any fill is placed.
//!
//! - [`footprint`]: `site.footprint.<T>` (package S2 in Stage A, S7 in Stage B), `foundation`.
//! - [`drum`]: `site.drum.main`, `drum`; [`columns`]: `site.columns.main`, `column` (package S3).
//! - [`opening`]: `site.opening.<opening>`, `opening`; [`head`]: `site.head.<head>`, `head` (package S3).
//! - [`frame`]: `site.frame.main`, `district`, after the heads (the road's last leg ends short of a head) (package S3).
//! - [`plate`]: `site.plate.main`, `plate-cut` (package S3).
//! - [`view`]: [`view::SiteView`], the layer 2 facts as the fills read them (package S3).

pub mod columns;
pub mod drum;
pub mod footprint;
pub mod frame;
pub mod head;
pub mod opening;
pub mod plate;
pub mod view;

use graph::NodeId;
use seoul_core::facts::tower_key::TowerKey;

use crate::error::SiteError;

/// The footprints' ids, in `towers` order.
pub fn footprint_ids(towers: &[TowerKey]) -> Result<Vec<NodeId>, SiteError> {
    towers.iter().map(|&t| footprint::id(t)).collect()
}
