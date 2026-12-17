//! Fingerprints: a field's changes when its own text, an entry it reads or a later assignment to it changes, and
//! not when another field's text or a comment elsewhere does; a block's covers every statement that fills it; the
//! real Kit's are the same on every load.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::path::Path;

use cache::Fingerprint;
use kit::Kit;
use support::{load, module};

/// The base module the cases edit.
const BASE: &str = "local grid = 4
Kit.Detail = {
\tA = 1,
\tB = 2,
\tS = grid * 2,
}
Kit.Finish = { Rim = Kit.Palette.Brass }
do
\tlocal d = Kit.Detail
\td.C = 3
end";

fn fp(name: &str, body: &str, path: &[&str]) -> Fingerprint {
    load(name, &module(body)).unwrap().fingerprint(path).unwrap()
}

fn edited(from: &str, to: &str) -> String {
    assert!(BASE.contains(from), "{from}");
    BASE.replacen(from, to, 1)
}

#[test]
fn a_field_follows_its_own_text() {
    let a = fp("own", BASE, &["Detail", "A"]);
    assert_eq!(
        a,
        fp("other", &edited("B = 2", "B = 5"), &["Detail", "A"]),
        "another field's text"
    );
    assert_eq!(
        a,
        fp("comment", &format!("-- a note\n\n{BASE}"), &["Detail", "A"]),
        "lines moved by a comment"
    );
    assert_ne!(
        a,
        fp("changed", &edited("A = 1", "A = 1.5"), &["Detail", "A"]),
        "its own text"
    );
    assert_ne!(a, fp("block", BASE, &["Detail"]), "a block differs from its field");
}

#[test]
fn a_field_follows_what_it_reads_and_later_assignments() {
    let s = fp("local", BASE, &["Detail", "S"]);
    assert_ne!(
        s,
        fp("local2", &edited("grid = 4", "grid = 5"), &["Detail", "S"]),
        "a local it reads"
    );
    let rim = fp("ref", BASE, &["Finish", "Rim"]);
    let palette = support::PALETTE.replacen("rgb(181, 146, 88)", "rgb(181, 146, 89)", 1);
    let root = support::checkout("ref2", &module(BASE));
    std::fs::write(root.join(kit::PALETTE_MODULE), palette).unwrap();
    assert_ne!(
        rim,
        Kit::load(&root).unwrap().fingerprint(&["Finish", "Rim"]).unwrap(),
        "the swatch it names"
    );
    let a = fp("later", BASE, &["Detail", "A"]);
    assert_ne!(
        a,
        fp("later2", &format!("{BASE}\nKit.Detail.A += 1"), &["Detail", "A"]),
        "a compound assignment"
    );
}

#[test]
fn a_block_covers_every_statement_filling_it() {
    let block = fp("blk", BASE, &["Detail"]);
    assert_ne!(
        block,
        fp("blk2", &edited("d.C = 3", "d.C = 4"), &["Detail"]),
        "a do block's assignment"
    );
    assert_ne!(
        block,
        fp("blk3", &format!("{BASE}\nKit.Detail.Z = 1"), &["Detail"]),
        "a field added later"
    );
    assert_eq!(
        block,
        fp("blk4", &format!("{BASE}\nKit.Other = 1"), &["Detail"]),
        "another block"
    );
}

#[test]
fn a_loop_that_may_change_a_block_is_in_its_fingerprint() {
    let block = fp("loop", BASE, &["Detail"]);
    let looped = format!("{BASE}\nfor k in Kit.Detail do\n\tKit.Detail[k] = 0\nend");
    assert_ne!(block, fp("loop2", &looped, &["Detail"]));
    let kit = load("loop3", &module(&looped)).unwrap();
    assert!(
        matches!(kit.number(&["Detail", "A"]), Err(kit::KitError::NotStatic { .. })),
        "its field isn't static"
    );
    assert_ne!(
        fp("loop4", BASE, &["Detail", "A"]),
        kit.fingerprint(&["Detail", "A"]).unwrap(),
        "a loop keyed by the block's own keys is in each field's fingerprint"
    );
}

#[test]
fn the_real_kit_fingerprints_are_stable() {
    let repo = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    let (one, two) = (Kit::load(&repo).unwrap(), Kit::load(&repo).unwrap());
    for path in [&["Detail", "JOINT_TOL"][..], &["Detail"], &["Finish", "GrillRim"], &[]] {
        assert_eq!(
            one.fingerprint(path).unwrap(),
            two.fingerprint(path).unwrap(),
            "{path:?}"
        );
    }
    assert_ne!(
        one.fingerprint(&["Detail", "JOINT_TOL"]).unwrap(),
        one.fingerprint(&["Detail"]).unwrap()
    );
    assert!(
        one.untraceable().is_empty(),
        "today's Kit has no call the trace can't follow"
    );
}

#[test]
fn changing_only_helper_parameter_order_invalidates_cached_height() {
    let module_for = |params: &str| {
        module(&format!(
            "local function height({params}) return a + 2*b end\nKit.CallPanel = {{ z = height(2,1) }}"
        ))
    };
    let root = support::checkout("helper", &module_for("a,b"));
    let cache = cache::Cache::open(&root, "fixture").unwrap();
    let height = |kit: &Kit| {
        let path = ["CallPanel", "z"];
        (
            kit.fingerprint(&path).unwrap(),
            kit.number(&path).unwrap().to_le_bytes(),
        )
    };
    let (key, old) = height(&Kit::load(&root).unwrap());
    cache.put("height", &key, &old).unwrap();
    std::fs::write(root.join(kit::KIT_ENTRY), module_for("b,a")).unwrap();
    let (changed, cold) = height(&Kit::load(&root).unwrap());
    let warm = cache
        .get("height", &changed)
        .unwrap()
        .into_bytes()
        .unwrap_or_else(|| cold.to_vec());
    assert_eq!(old, 4_f64.to_le_bytes());
    assert_eq!(cold, 5_f64.to_le_bytes());
    assert_eq!(warm, cold);
    assert_ne!(key, changed);
}
