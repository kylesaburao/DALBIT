//! The page oracle on the held Python Site page: every part is keyed by its Meta and a family `Fam` names, the keys'
//! sourceIds and components are the Site's (`house.site.<role>.001` with a role the table names, or an exit route),
//! the Pieces are in `PieceKinds`, and the comparison is a multiset's. Prints its counts (`cargo test -p seoul-site
//! --test oracle -- --nocapture`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::path::{Path, PathBuf};

use seoul_site::names::rows::{EXIT_COMPONENT, PIECE_KINDS, family, house_source, key, role};
use seoul_site::oracle::{PageOracle, compare, family_of};

/// The Site's house roles.
const ROLES: [&str; 19] = [
    role::PLAZA_PAVING,
    role::PLAZA_KERB,
    role::PLAZA_BED,
    role::DRUM_FOOT,
    role::COLUMN_COLLAR,
    role::ENTRY_PAVING,
    role::ENTRY_BORDER,
    role::ENTRY_AXIS,
    role::ENTRY_INLAY,
    role::ENTRY_TOTEM,
    role::PATH,
    role::PATH_PAD,
    role::TOWER_KERB,
    role::YARD,
    role::YARD_BOOTH,
    role::SERVICE_HEAD,
    role::KERB,
    role::APPROACH,
    role::LAWN,
];

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

#[test]
fn the_committed_page_decodes_into_keyed_rows() {
    let o = PageOracle::load(&repo()).unwrap();
    assert!(
        o.unkeyed().is_empty(),
        "{} parts with no Meta or model",
        o.unkeyed().len()
    );
    let keys: Vec<_> = o.keys().collect();
    let houses: BTreeSet<String> = ROLES.iter().map(|r| house_source(r)).collect();
    for k in &keys {
        assert!(family::ALL.contains(&k.family.as_str()), "{k:?}: family");
        let house = houses.contains(&k.source_id) && ROLES.contains(&k.component.as_str());
        assert!(house || k.component == EXIT_COMPONENT, "{k:?}: not a Site sourceId");
    }
    let families: BTreeSet<&str> = keys.iter().map(|k| k.family.as_str()).collect();
    println!(
        "site page: {} parts under {} keys, {} families, {} pieces, lowest {}",
        o.part_count(),
        keys.len(),
        families.len(),
        o.pieces().len(),
        o.lowest()
    );
    assert!(o.pieces().iter().all(|p| PIECE_KINDS.contains(&p.kind.as_str())));
    assert!(o.after(key::DISTRICT).is_some() && o.after(key::PIECE_KINDS).is_some());
}

#[test]
fn a_key_compares_equal_with_itself_and_reports_a_moved_row() {
    let o = PageOracle::load(&repo()).unwrap();
    let k = o.keys().next().unwrap().clone();
    let rows = o.rows(&k).to_vec();
    assert!(compare(&rows, &rows.iter().rev().cloned().collect::<Vec<_>>()).is_equal());
    let mut moved = rows.clone();
    moved[0].centre[0] = geom::Milli::from_f64(moved[0].centre[0].to_f64() + 1.0).unwrap();
    let d = compare(&rows, &moved);
    assert_eq!((d.missing.len(), d.extra.len(), d.same), (1, 1, rows.len() - 1));
}

#[test]
fn a_models_family_drops_its_number() {
    assert_eq!(family_of("PlazaSlabs12"), family::PLAZA_SLABS);
    assert_eq!(family_of("North-east service stairDoor"), family::DOOR);
    assert_eq!(family_of("Lawn1"), family::LAWN);
}
