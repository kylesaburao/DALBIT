//! What the real-archive tests share: the repo, its archive and frames, and the Roof's trusses from the archive's
//! chords (`seoul_roof::primaries::trusses`, the rule `roof.trusses.main` runs), which the lowered portal reads.

use std::path::{Path, PathBuf};

use seoul_core::consts::RoofDims;
use seoul_core::facts::Truss;
use seoul_core::{Archive, Frames};

/// The repo's root.
pub fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// The repo's archive, its frames and the Roof's trusses.
pub fn load() -> (Archive, Frames, Vec<Truss>) {
    let archive = Archive::load(&repo()).unwrap();
    let frames = Frames::load(&repo()).unwrap();
    let chords: Vec<_> = archive.role(RoofDims::ARCHIVE_CHORD).into_iter().cloned().collect();
    let trusses = seoul_roof::primaries::trusses::trusses(&frames, &chords).unwrap();
    (archive, frames, trusses)
}
