//! face_kit reads Kit's values statically (no value it needs is known only when Kit runs).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use kit::Kit;
use seoul_towerkit::values::{BAND_H, EAVE_SEGS, KIT_PATHS, KIT_TABLE, PIER_SLOTS, SLOT_W};
use seoul_towerkit::{band_law, face_kit};

#[test]
fn face_kit_reads_every_value_from_kit() {
    let repo = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    let kit = Kit::load(&repo).unwrap();
    let fk = face_kit(&kit).unwrap();
    for path in KIT_PATHS {
        kit.fingerprint(&path).unwrap();
    }
    assert_eq!(fk.band_h, kit.number(&[KIT_TABLE, BAND_H]).unwrap());
    assert_eq!(f64::from(fk.eave_segs), kit.number(&[KIT_TABLE, EAVE_SEGS]).unwrap());
    assert_eq!(
        fk.pier_w(),
        kit.number(&[KIT_TABLE, PIER_SLOTS]).unwrap() * kit.number(&[KIT_TABLE, SLOT_W]).unwrap()
    );
    assert_eq!(band_law(&fk).h, fk.band_h);
}
