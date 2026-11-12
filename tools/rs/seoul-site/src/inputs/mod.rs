//! Layer 1: the Site's inputs, each read once into a fact (design section 2). Package S1 fills them.
//!
//! - [`district`]: `site.district.main`, DistrictPlan's values ([`crate::facts::District`]).
//! - [`district_block`]: `site.district_block.main`, the held District block ([`crate::facts::DistrictBlock`]).
//! - [`openings`]: `site.openings.main`, Below's PlateOpenings ([`crate::facts::PlateOpening`]).
//! - [`archive`]: `site.archive.main`, the archive's outlines ([`crate::facts::ArchiveFacts`]).
//! - [`read`]: what they share (a page's table from a build's inputs, the pages' rects, an input's output).

pub mod archive;
pub mod district;
pub mod district_block;
pub mod openings;
pub mod read;
