//! The row model of `studio/context/seoul_rows.py` (`docs/detail-notes/seoul/rows.md`), element-local.
//!
//! - [`names`]: the key, column, shape, flag, stream, finish, light, emitter, sign and attribute names, with the
//!   Python's names.
//! - [`value`]: the cell types ([`Shape`], [`Flags`], [`Finish`], [`Stream`], [`AttrValue`], [`CFrame`], [`Ref`]).
//! - [`detail`]: [`LevelOfDetail`], a Models row's optional level of detail.
//! - [`part`]: [`Part`], [`Model`] and [`Meta`].
//! - [`schema`]: the per-part keys ([`RowKey`]) as one schema of [`Cell`]s.
//! - [`geometry`]: `corners()`, `bounds()` and `member()`'s frame on geom.
//! - [`house`]: house-added objects' ids ([`house::house_id`], [`house::HouseIds`]) and kit chunk names.
//! - [`writer`]: [`ElementWriter`], `RowWriter` for one element.
//!
//! A row is built element-locally: strings are values and references are [`Ref`]s (an index into the element's own
//! list, or another element's row by its id). The encoding (Strings indices, 0/1 booleans, the global numbering) is
//! page assembly's ([`crate::assemble`]). Every number is a lattice value ([`geom::Milli`]) from the moment it is
//! written, so every check sees what ships (arch-fable's proposal 1).

pub mod detail;
pub mod geometry;
pub mod house;
pub mod names;
pub mod part;
pub mod schema;
pub mod value;
pub mod writer;

pub use detail::LevelOfDetail;
pub use part::{Meta, Model, Part, Pivot};
pub use schema::{Cell, Col, Row, RowKey, Target};
pub use value::{AttrValue, CFrame, Finish, Flags, Ref, Shape, Stream, attr_value_len, is_finish};
pub use writer::{BeamSpec, ElementWriter, GateSpec, LightSpec, PartSpec, attr_cframe, attr_number, cframe};
