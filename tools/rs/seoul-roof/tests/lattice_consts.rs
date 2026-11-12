//! The drift test of the lattice's ported names: each boundary kind's name (`seoul_roof::lattice::lines`'s `*_KIND`,
//! which order the Python's tied ray hits) is still what `seoul_roof_geom.py` assigns it (a statement moved off its
//! cited line is printed, not failed). The Python is read here only, through `pysource`; the tool never reads a `.py`
//! file.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use pysource::PySource;
use seoul_roof::lattice::lines::{BoundKind, KIND_LINE, KIND_PY};

#[test]
fn every_bound_kind_matches_its_python() {
    let src = PySource::load(&support::repo(), KIND_PY).unwrap();
    for (kind, name) in [
        (BoundKind::Spine, "SPINE_KIND"),
        (BoundKind::Tower, "TOWER_KIND"),
        (BoundKind::Mouth, "MOUTH_KIND"),
        (BoundKind::Return, "RETURN_KIND"),
    ] {
        assert_eq!(src.string(name).unwrap(), kind.py_name(), "{name}");
        let line = src.statement(name).unwrap().line;
        if line != KIND_LINE {
            println!("{name}: assigned on line {line}, cited {KIND_LINE}");
        }
    }
}
