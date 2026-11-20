//! `tablemeshes`: the tools of brief 72 (the table's food, drinks and tableware as Blender meshes).
//!
//! - [`dump`]: `tablemeshes dump --out <specs.json> [--repo <root>]` builds every table model through the real
//!   constructors on the offline mock and writes their parts and consumption stages as one canonical JSON.
//! - [`generate`]: `tablemeshes gen --out <dir>... [--ids <file>] [--module <file>] [--repo <root>]` writes the runtime
//!   mesh table `FoodMeshes.luau` from the export manifests and the uploaded ids.
//! - [`blender`]: `tablemeshes blender [--slots N] -- <blender args...>` runs Blender under machine-pool slots.
//!
//! [`cli`] parses the command line.

pub mod blender;
pub mod cli;
pub mod dump;
pub mod generate;
