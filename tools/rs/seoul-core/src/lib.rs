//! What every Seoul section crate shares (brief 62 order item 3; the construction plan's "Crates"): not the sections
//! themselves.
//!
//! - [`archive`]: the archive (`seoul_plan.load_archive`): typed objects with their source lines, scene.json's
//!   constants, scene_index.json, lookups by id, role and group.
//! - [`frames`]: `context_plan.py`'s GROUND_Z, M_PER_STUD and FALL_Z from their one owner, the `datum` crate (with
//!   datum's source fingerprints), ROOT_XY, and `Ctx`'s helpers (xy, z, studs, yaw, outline, bounds, beam, box) as pure
//!   functions.
//! - [`rows`]: the row model of `seoul_rows.py`, element-local, on the lattice, with its writer.
//! - [`element`]: [`ElementId`] and [`ElementRows`].
//! - [`node`]: making a section's element nodes: [`ElementOut`], the section's layers ([`node::SectionLayer`]),
//!   [`node::link`], [`node::Inputs`] and [`node::element_node`].
//! - [`assemble`]: page assembly: the global numbering in element-id order, the section table in the Python's key
//!   order, paging at element boundaries, the Elements table and the part ledger.
//! - [`decode`]: a section table (a committed page tree) back into rows, and its split into elements, the round
//!   trip's and the diff report's reader.
//! - [`compact`]: `seoul_rows_compact` per element.
//! - [`diff_parts`]: a row as the diff report's part (`plandiff::Part`), the adapter every section's report shares.
//! - [`tolerance`]: the one tolerance table.
//! - [`finishes`]: the rows' finish keys resolved to their material and transparency through `kit`, each a graph
//!   source item; a node's declared finishes, the writer's check and the compaction's opaque predicate.
//! - [`facts`]: the cross-section fact types one section's nodes export and another's read.
//! - [`keepouts`]: the keep-out table's row shape ([`keepouts::KeepOutRow`], [`keepouts::ClearanceSource`]) and the
//!   cross-section classes ([`keepouts::KEEP_OUT`]).
//! - [`peers`]: the peer-page reader: a section's committed pages as [`facts::PagePeers`]' rows and tables.
//! - [`consts`]: the datum constants, each under its Python name with its line and fingerprint.
//! - [`pyround`]: Python's `round(x, nd)`, re-exported from its home, `geom::pymath`.
//! - [`oracle`]: the oracle fixtures' inputs: their fingerprint, the `.inputs` sidecar and the stale check that keeps
//!   an oracle test hermetic.
//! - [`sources`]: the graph source ids every section reads (archive objects, Kit paths, context module paths, datum
//!   items) and the source items for archive objects and the frames' datum items.

pub mod archive;
pub mod assemble;
pub mod compact;
pub mod consts;
pub mod data_centre;
pub mod decode;
pub mod diff_parts;
pub mod element;
pub mod error;
pub mod facts;
pub mod finishes;
pub mod frames;
pub mod keepouts;
pub mod node;
pub mod oracle;
pub mod peers;
pub mod publish;
pub mod rows;
pub mod sources;
pub mod tolerance;

pub use archive::Archive;
pub use element::{ElementId, ElementRows};
pub use error::{Result, SeoulError};
pub use frames::Frames;
pub use geom::pymath::pyround;
pub use node::ElementOut;
