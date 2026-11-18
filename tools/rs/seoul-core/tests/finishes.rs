//! Finish keys (`seoul_core::finishes`) on a small checkout: parsing by the rows' grammar, resolution of each form
//! (a reference, a borrowed transparency, a context entry), unknown keys as typed errors, each key's fingerprint
//! following only the text that decides it, a node's declared finishes read back from its inputs, the writer's check
//! and the compaction's opaque predicate.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::sync::Arc;

use geom::Vec3;
use graph::{BuildInputs, InputId};
use kit::{KIT_ENTRY, PALETTE_MODULE, PLAN_MODULE};
use seoul_core::finishes::{
    CONTEXT_PATH, FinishError, FinishKey, FinishSet, FinishSource, Finishes, Opaque, finish_inputs,
};
use seoul_core::rows::writer::{ElementWriter, PartSpec};
use seoul_core::rows::{Finish, Ref, Shape};
use seoul_core::{ElementId, SeoulError};

const KIT: &str = "local Plan = require(script.Parent.Plan)
local Kit = {}
Kit.Palette = require(script.Parent.KitPalette)
Kit.Towers = {
\tFinish = {
\t\tDoor = Kit.Palette.Brass,
\t\tPane = { Enum.Material.Glass, Color3.fromRGB(1, 2, 3), Transparency = Kit.Palette.Glass.Transparency },
\t\tStone = { Enum.Material.Granite, Color3.fromRGB(4, 5, 6) },
\t\tTones = { { Enum.Material.Neon }, { Enum.Material.Neon } },
\t},
}
return Kit
";
const PALETTE: &str = "local M = Enum.Material
local rgb = Color3.fromRGB
return {
\tBrass = { M.Metal, rgb(181, 146, 88) },
\tGlass = { M.Glass, rgb(196, 210, 214), Transparency = 0.75 },
\tGlow = { M.Neon, rgb(255, 200, 150) },
}
";
const PLAN: &str = "return { H = 5 }\n";
const CONTEXT: &str = "local Kit = require(script.Parent.BuildRoot)
local Context = {}
Context.Finish = {
\tWater = { Enum.Material.Glass, Color3.fromRGB(34, 62, 66), Transparency = 0.4 },
\tSlab = { Enum.Material.Concrete, Color3.fromRGB(176, 170, 160) },
}
local F = Context.Finish
local SIGNATURE = { Silver = { { Enum.Material.Glass }, F.Slab } }
for name, v in SIGNATURE do
\tF[name] = Kit.flag and v[1] or v[2]
end
return Context
";

/// A checkout under the test target's temp dir with these files.
fn checkout(name: &str, kit: &str, palette: &str, context: &str) -> PathBuf {
    let root = Path::new(env!("CARGO_TARGET_TMPDIR")).join("finishes").join(name);
    if root.exists() {
        fs::remove_dir_all(&root).unwrap();
    }
    for (path, text) in [
        (KIT_ENTRY, kit),
        (PALETTE_MODULE, palette),
        (PLAN_MODULE, PLAN),
        (CONTEXT_PATH, context),
    ] {
        let file = root.join(path);
        fs::create_dir_all(file.parent().unwrap()).unwrap();
        fs::write(file, text).unwrap();
    }
    root
}

fn base(name: &str) -> Finishes {
    Finishes::load(&checkout(name, KIT, PALETTE, CONTEXT)).unwrap()
}

fn key(text: &str) -> FinishKey {
    FinishKey::parse(text).unwrap()
}

#[test]
fn keys_parse_by_the_rows_grammar() {
    assert_eq!(key("P:Brass").source, FinishSource::Palette("Brass".to_owned()));
    assert_eq!(key("F:Water").source, FinishSource::Context("Water".to_owned()));
    let k = key("K:Towers.Door@-5");
    assert_eq!(
        k.source,
        FinishSource::Kit {
            table: "Towers".to_owned(),
            entry: "Door".to_owned()
        }
    );
    assert_eq!(k.tone, Some(-5));
    assert_eq!(k.to_string(), "K:Towers.Door@-5");
    assert_eq!(k.base().to_string(), "K:Towers.Door");
    assert_eq!(k.source_id().unwrap().as_str(), "kit.Towers.Finish.Door");
    assert_eq!(key("P:Brass@5").source_id().unwrap().as_str(), "kit.Palette.Brass");
    assert_eq!(key("F:Water").source_id().unwrap().as_str(), "context.Finish.Water");
    for bad in [
        "Brass",
        "P:",
        "K:Towers",
        "K:Towers.A.B",
        "P:Brass@x",
        "P:Brass@",
        "X:Brass",
    ] {
        assert!(
            matches!(FinishKey::parse(bad), Err(FinishError::NotAKey { .. })),
            "{bad}"
        );
    }
}

#[test]
fn each_form_resolves_to_its_swatch() {
    let f = base("resolve");
    let swatch = |text: &str| f.swatch(&key(text)).unwrap();
    assert_eq!(swatch("P:Brass").material, "Metal");
    assert_eq!(
        swatch("K:Towers.Door"),
        swatch("P:Brass"),
        "a reference to a palette swatch"
    );
    let pane = swatch("K:Towers.Pane@3");
    assert_eq!((pane.material.as_str(), pane.transparency), ("Glass", 0.75));
    assert_eq!(swatch("F:Water").transparency, 0.4);
    assert!(f.opaque(&key("P:Brass")).unwrap());
    assert!(f.opaque(&key("F:Slab")).unwrap());
    for clear in ["P:Glass", "P:Glow", "F:Water", "K:Towers.Pane"] {
        assert!(!f.opaque(&key(clear)).unwrap(), "{clear}");
    }
}

#[test]
fn an_unknown_key_is_a_typed_error() {
    let f = base("unknown");
    for unknown in ["P:Nope", "K:Towers.Nope", "K:Nope.Door", "F:Nope", "F:Silver"] {
        assert!(
            matches!(f.swatch(&key(unknown)), Err(FinishError::Unknown { .. })),
            "{unknown}"
        );
        assert!(
            matches!(
                f.source(&key(unknown)),
                Err(SeoulError::Finish(FinishError::Unknown { .. }))
            ),
            "{unknown}: no source item"
        );
    }
    assert!(matches!(
        f.swatch(&key("K:Towers.Tones")),
        Err(FinishError::NotASwatch { .. })
    ));
}

#[test]
fn a_changed_value_changes_only_the_keys_it_decides() {
    let keys = [
        "P:Brass",
        "P:Glass",
        "K:Towers.Door",
        "K:Towers.Pane",
        "K:Towers.Stone",
        "F:Water",
        "F:Slab",
    ];
    let prints = |f: &Finishes| -> BTreeMap<&str, cache::Fingerprint> {
        keys.iter().map(|k| (*k, f.fingerprint(&key(k)).unwrap())).collect()
    };
    let before = prints(&base("fp-base"));
    let changed = |name: &str, kit: &str, palette: &str, context: &str| -> Vec<&str> {
        assert!(
            kit != KIT || palette != PALETTE || context != CONTEXT,
            "{name}: an edit"
        );
        let after = prints(&Finishes::load(&checkout(name, kit, palette, context)).unwrap());
        keys.iter().copied().filter(|k| before[k] != after[k]).collect()
    };
    let brass = PALETTE.replace("rgb(181, 146, 88)", "rgb(180, 146, 88)");
    assert_eq!(changed("fp-brass", KIT, &brass, CONTEXT), ["P:Brass", "K:Towers.Door"]);
    let glass = PALETTE.replace("Transparency = 0.75", "Transparency = 0.7");
    assert_eq!(changed("fp-glass", KIT, &glass, CONTEXT), ["P:Glass", "K:Towers.Pane"]);
    let stone = KIT.replace("fromRGB(4, 5, 6)", "fromRGB(4, 5, 7)");
    assert_eq!(changed("fp-stone", &stone, PALETTE, CONTEXT), ["K:Towers.Stone"]);
    let water = CONTEXT.replace("Transparency = 0.4", "Transparency = 0.5");
    assert_eq!(changed("fp-water", KIT, PALETTE, &water), ["F:Water"]);
    let tone = key("P:Brass@5");
    assert_eq!(
        base("fp-tone").fingerprint(&tone).unwrap(),
        before["P:Brass"],
        "a tone is the same swatch"
    );
}

#[test]
fn a_node_reads_its_declared_finishes_and_its_writer_checks_them() {
    let f = base("node");
    let keys = [key("P:Brass@5"), key("P:Brass"), key("F:Water"), key("K:Towers.Stone")];
    let ids = finish_inputs(&keys).unwrap();
    let id_text: Vec<&str> = ids.iter().map(|id| id.as_str()).collect();
    assert_eq!(
        id_text,
        ["kit.Palette.Brass", "context.Finish.Water", "kit.Towers.Finish.Stone"],
        "in key order"
    );
    let sources = f.sources(&keys).unwrap();
    assert_eq!(sources.len(), 3, "each swatch once");
    let values = sources
        .into_iter()
        .map(|(id, _, out)| (InputId::Source(id), Arc::from(out.into_bytes())))
        .collect();
    let set = FinishSet::from_inputs(&BuildInputs::new(values), &keys).unwrap();
    assert_eq!(set, FinishSet::resolve(&f, &keys).unwrap());

    let mut w = ElementWriter::with_finishes(ElementId::of("deck", "slab", "a").unwrap(), set);
    let spec = |finish: &'static str| PartSpec {
        shape: Shape::Box,
        centre: Vec3::new(0.0, 0.0, 0.0),
        size: Vec3::new(4.0, 4.0, 4.0),
        angles: [0.0; 3],
        finish,
        meta: 0,
        flags: "",
        model: Ref::None,
    };
    w.part(&spec("P:Brass@-3")).unwrap();
    w.part(&spec("F:Water")).unwrap();
    assert!(matches!(
        w.part(&spec("P:Glass")),
        Err(SeoulError::Finish(FinishError::Undeclared { .. }))
    ));
    let rows = w.finish();
    let opaque = Opaque::for_rows(&f, &rows).unwrap();
    assert!(opaque.is_opaque(&Finish::parse("P:Brass@-3").unwrap()));
    assert!(!opaque.is_opaque(&Finish::parse("F:Water").unwrap()));
    let mut unknown = rows.clone();
    unknown.parts[0].finish = Finish::parse("P:Nope").unwrap();
    assert!(
        Opaque::for_rows(&f, &unknown).is_err(),
        "a row's unknown key fails the predicate's making"
    );
}
