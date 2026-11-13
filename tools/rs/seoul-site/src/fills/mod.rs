//! Layer 3: the fills, each placed against the layer 2 keep-outs by construction, each reserving `paved` over its
//! walkable tops (the lawn reserves `lawn`). Every fill reads the primaries ([`primaries`]) and its own extras; its
//! facts are [`FillFacts`](crate::facts::FillFacts). Modules and packages (design section 8):
//!
//! - [`plaza`] (S4): `site.plaza.<course>`; [`entry`] (S4): `site.entry.<part>`.
//! - [`apron`] (S7, Stage B): `site.apron.<T>`, the stone between a tower's hull and what stands at grade.
//! - [`forecourt`], [`exit`], [`walk`], [`face_kerb`], [`footpath`] (S5).
//! - [`yard`], [`service_head`], [`frames`], [`approach`] (S6).
//! - [`entrance_court`] (S9, Stage B): `site.entrance_court.<T>`.
//! - [`lawn`] (S4).
//! - [`cut`]: `tower_cut`, the plaza's and the exits' cut against the towers (S4).
//! - [`out`]: the part writer every fill writes through ([`out::Out`]) (S5).
//! - [`path`]: the shared path and pad builders, with [`path::Paving`] (S5).

pub mod approach;
pub mod apron;
pub mod cut;
pub mod entrance_court;
pub mod entry;
pub mod exit;
pub mod face_kerb;
pub mod footpath;
pub mod forecourt;
pub mod frames;
pub mod lawn;
pub mod out;
pub mod path;
pub mod plaza;
pub mod service_head;
pub mod walk;
pub mod yard;

use graph::NodeId;
use seoul_core::facts::tower_key::TowerKey;

use crate::error::SiteError;
use crate::names::ids;
use crate::primaries;

/// The layer 2 nodes every fill reads, in this order: the district, the District block, the archive, the frame, the
/// drum, the columns, the plate, each footprint, each opening, each head.
pub fn primaries(towers: &[TowerKey]) -> Result<Vec<NodeId>, SiteError> {
    let mut out = vec![
        crate::inputs::district::id()?,
        crate::inputs::district_block::id()?,
        crate::inputs::archive::id()?,
        primaries::frame::id()?,
        primaries::drum::id()?,
        primaries::columns::id()?,
        primaries::plate::id()?,
    ];
    out.extend(primaries::footprint_ids(towers)?);
    for o in ids::OPENINGS {
        out.push(primaries::opening::id(o)?);
    }
    for h in ids::HEADS {
        out.push(primaries::head::id(h)?);
    }
    Ok(out)
}
