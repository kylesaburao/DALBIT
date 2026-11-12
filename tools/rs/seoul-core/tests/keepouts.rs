//! The cross-section keep-out classes (`seoul_core::keepouts`): each name is a keep-out class and listed once, and each
//! clearance points at its value's one home (a datum row of `seoul_core::consts`, or a Kit path Kit holds).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::path::Path;

use keepout::KeepOutClass;
use kit::Kit;
use seoul_core::consts::datums;
use seoul_core::keepouts::{ClearanceSource, KEEP_OUT, SHOE, STRUCTURE, row};

#[test]
fn every_class_is_named_once() {
    let mut seen = BTreeSet::new();
    for r in KEEP_OUT.iter().map(|r| r.class).chain([STRUCTURE, SHOE]) {
        KeepOutClass::new(r).unwrap();
        assert!(seen.insert(r), "{r} listed twice");
    }
    assert!(KEEP_OUT.iter().all(|r| row(r.class) == Some(r)));
    assert!(row(STRUCTURE).is_none(), "the Roof's table holds structure's row");
}

#[test]
fn every_clearance_points_at_its_home() {
    let kit = Kit::load(&Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")).unwrap();
    for r in &KEEP_OUT {
        assert!(!r.reserved_by.is_empty() && !r.must_clear.is_empty(), "{}", r.class);
        match r.source {
            ClearanceSource::Datum { file, name } => {
                assert_eq!(r.clearance, name, "{}", r.class);
                assert!(
                    datums().any(|d| d.file == file && d.name == name),
                    "{}: no datum row {name} in {file}",
                    r.class
                );
            }
            ClearanceSource::Kit(path) => assert!(kit.number(path).unwrap() > 0.0, "{}", r.class),
            ClearanceSource::Contact => panic!("{}: a cross-section class names its clearance", r.class),
        }
    }
}
