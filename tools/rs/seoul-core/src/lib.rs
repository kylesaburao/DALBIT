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
//! - [`assemble`]: page assembly: the global numbering in element-id order, the section table in the Python's key
//!   order, paging at element boundaries, the Elements table and the part ledger.
//! - [`decode`]: a section table (a committed page tree) back into rows, and its split into elements, the round
//!   trip's and the diff report's reader.
//! - [`compact`]: `seoul_rows_compact` per element.
//! - [`tolerance`]: the one tolerance table.

pub mod archive;
pub mod assemble;
pub mod compact;
pub mod decode;
pub mod element;
pub mod error;
pub mod frames;
pub mod rows;
pub mod tolerance;

pub use archive::Archive;
pub use element::{ElementId, ElementRows};
pub use error::{Result, SeoulError};
pub use frames::Frames;
