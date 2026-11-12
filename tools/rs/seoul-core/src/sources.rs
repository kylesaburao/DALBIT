//! The graph's source items every Seoul section reads, under one id convention so the binary adds each once:
//! - an archive object, `archive.<object id>`, its ndjson line as the value, under [`Object::fingerprint`];
//! - a scene constant, `scene.<name>` (scene.json's `constants`), its JSON text as the value, under
//!   [`Constant::fingerprint`];
//! - a Kit number or boolean, `kit.<path>` (`kit.Detail.GLASS_T`), the value as itself, under kit's fingerprint of
//!   the path;
//! - a finish key's swatch ([`crate::finishes`]), its encoded `Swatch` as the value: `kit.Palette.<entry>` and
//!   `kit.<table>.Finish.<entry>` under kit's fingerprint of the path, and `context.Finish.<entry>` (Context.luau's
//!   finish table, [`context_path`]) under the context module's;
//! - a section's committed page files, `page.<Section>` ([`page_source`]; the item is `peers::PageTexts::source`'s);
//! - a datum item, `datum.<NAME>`, as the datum crate makes it ([`datum::Datum::source`]; [`datum_item`] is its id).
//!   The frames' constants are datum items: `datum.GROUND_Z`, `datum.M_PER_STUD` and `datum.FALL_Z`
//!   ([`frames_sources`]).
//!
//! A build function reads them back with [`object_from`], [`scene_number_from`], [`frames_from`],
//! [`kit_number_from`] and [`kit_bool_from`].

use cache::Fingerprint;
use datum::{Datum, Item};
use graph::{BuildError, BuildInputs, InputId, Output, SourceId, encode};
use kit::Kit;

use crate::archive::{Constant, Object};
use crate::error::{Result, SeoulError};
use crate::facts::PeerSection;
use crate::frames::Frames;

/// The namespace of an archive object's source id.
pub const ARCHIVE_SOURCE: &str = "archive";
/// The namespace of a scene constant's source id.
pub const SCENE_SOURCE: &str = "scene";
/// The namespace of a Kit value's source id.
pub const KIT_SOURCE: &str = "kit";
/// The namespace of a context module value's source id (Context.luau, `finishes::CONTEXT_PATH`).
pub const CONTEXT_SOURCE: &str = "context";
/// The namespace of a section's committed page files' source id (`page.<Section>`).
pub const PAGE_SOURCE: &str = "page";
/// The where of an object source's line that won't parse back.
const OBJECT_PLACE: &str = "a graph source";

/// One source item: its id, fingerprint and encoded value, as `graph::Graph::add_source` takes them.
pub type SourceItem = (SourceId, Fingerprint, Output);

/// A source id from its text.
fn source_id(text: String) -> Result<SourceId> {
    SourceId::new(text.clone()).map_err(|e| SeoulError::Element {
        id: text,
        reason: e.to_string(),
    })
}

/// The source id of the archive object `id`.
pub fn archive_object(id: &str) -> Result<SourceId> {
    source_id(format!("{ARCHIVE_SOURCE}.{id}"))
}

/// The source id of scene.json's constant `name`.
pub fn scene_constant(name: &str) -> Result<SourceId> {
    source_id(format!("{SCENE_SOURCE}.{name}"))
}

/// The source id of the Kit value at `path` (`["Detail", "GLASS_T"]` gives `kit.Detail.GLASS_T`).
pub fn kit_path(path: &[&str]) -> Result<SourceId> {
    source_id(format!("{KIT_SOURCE}.{}", path.join(".")))
}

/// The source id of the context module's value at `path` (`["Finish", "TowerGlass"]` gives
/// `context.Finish.TowerGlass`).
pub fn context_path(path: &[&str]) -> Result<SourceId> {
    source_id(format!("{CONTEXT_SOURCE}.{}", path.join(".")))
}

/// The source id of `section`'s committed page files, `page.<Section>` (the section as [`PeerSection::key`] writes it).
pub fn page_source(section: PeerSection) -> Result<SourceId> {
    source_id(format!("{PAGE_SOURCE}.{}", section.key()))
}

/// The source id of the datum item `name` (`TIER`, `DESIGNS.<key>`, `P.<KEY>`), as [`datum::Datum::source`] names it.
pub fn datum_item(name: &str) -> Result<SourceId> {
    source_id(format!("{}.{name}", datum::SOURCE_PREFIX))
}

/// A Kit number as a source item, under kit's fingerprint of its path.
pub fn kit_number_source(kit: &Kit, path: &[&str]) -> Result<SourceItem> {
    Ok((kit_path(path)?, kit.fingerprint(path)?, encode(&kit.number(path)?)?))
}

/// A Kit number, from a build's inputs ([`kit_number_source`]'s).
pub fn kit_number_from(inputs: &BuildInputs, path: &[&str]) -> std::result::Result<f64, BuildError> {
    inputs.source(&kit_path(path).map_err(|e| id_failed(&e))?)
}

/// A Kit boolean (a switch) as a source item, under kit's fingerprint of its path.
pub fn kit_bool_source(kit: &Kit, path: &[&str]) -> Result<SourceItem> {
    Ok((kit_path(path)?, kit.fingerprint(path)?, encode(&kit.boolean(path)?)?))
}

/// A Kit boolean, from a build's inputs ([`kit_bool_source`]'s).
pub fn kit_bool_from(inputs: &BuildInputs, path: &[&str]) -> std::result::Result<bool, BuildError> {
    inputs.source(&kit_path(path).map_err(|e| id_failed(&e))?)
}

/// An archive object as a source item: its line, under its fingerprint.
pub fn object_source(obj: &Object) -> Result<SourceItem> {
    Ok((archive_object(&obj.id)?, obj.fingerprint(), encode(&obj.line)?))
}

/// A scene constant as a source item: its JSON text, under its fingerprint.
pub fn scene_constant_source(c: &Constant) -> Result<SourceItem> {
    Ok((scene_constant(&c.name)?, c.fingerprint(), encode(&c.text)?))
}

/// The datum items the frames are made of, in [`Frames::from_values`]' order.
pub const FRAME_ITEMS: [Item; 3] = [Item::GroundZ, Item::MPerStud, Item::FallZ];

/// The frames' constants as datum's source items (`datum.GROUND_Z`, `datum.M_PER_STUD`, `datum.FALL_Z`), in
/// [`FRAME_ITEMS`]' order: the same items [`datum::Datum::sources`] gives, so a graph holds each once.
pub fn frames_sources(datum: &Datum) -> Result<Vec<SourceItem>> {
    FRAME_ITEMS
        .into_iter()
        .map(|item| {
            let s = datum.source(item)?;
            Ok((s.id, s.fingerprint, s.value))
        })
        .collect()
}

/// The frames' constants as a node's inputs, in [`FRAME_ITEMS`]' order.
pub fn frames_inputs() -> Result<Vec<InputId>> {
    FRAME_ITEMS
        .into_iter()
        .map(|item| datum_item(&item.name()).map(InputId::Source))
        .collect()
}

/// A build error for a source id that doesn't form.
fn id_failed(e: &SeoulError) -> BuildError {
    BuildError::failed(e.to_string())
}

/// The frames, from a build's inputs ([`frames_inputs`] among them).
pub fn frames_from(inputs: &BuildInputs) -> std::result::Result<Frames, BuildError> {
    let read = |item: Item| -> std::result::Result<f64, BuildError> {
        inputs.source(&datum_item(&item.name()).map_err(|e| id_failed(&e))?)
    };
    let [ground, m, fall] = FRAME_ITEMS;
    Ok(Frames::from_values(read(ground)?, read(m)?, read(fall)?))
}

/// The archive object `id`, from a build's inputs.
pub fn object_from(inputs: &BuildInputs, id: &str) -> std::result::Result<Object, BuildError> {
    let line: String = inputs.source(&archive_object(id).map_err(|e| id_failed(&e))?)?;
    Object::parse(&line, OBJECT_PLACE).map_err(|e| id_failed(&e))
}

/// Scene constant `name` as a number, from a build's inputs ([`scene_constant_source`]'s).
pub fn scene_number_from(inputs: &BuildInputs, name: &str) -> std::result::Result<f64, BuildError> {
    let text: String = inputs.source(&scene_constant(name).map_err(|e| id_failed(&e))?)?;
    serde_json::from_str(&text)
        .map_err(|e| BuildError::failed(format!("scene constant {name} is {text}, not a number: {e}")))
}

#[cfg(test)]
mod tests {
    use std::collections::BTreeMap;
    use std::sync::Arc;

    use super::*;

    /// The repo root (the datum reads Kit and Plan there).
    fn repo() -> std::path::PathBuf {
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
    }

    #[test]
    fn sources_read_back_in_a_build() {
        let datum = Datum::load(&repo()).unwrap();
        let frames = Frames::from_datum(&datum).unwrap();
        let line = r#"{"id":"a.b.001","name":"n","parent_group":"g","role":"r","kind":"point","material":"m","geometry":{"position_m":[1,2,3]},"tags":[],"physical":true}"#;
        let obj = Object::parse(line, "test").unwrap();
        let mut values = BTreeMap::new();
        for (id, _, out) in frames_sources(&datum)
            .unwrap()
            .into_iter()
            .chain([object_source(&obj).unwrap()])
        {
            values.insert(InputId::Source(id), Arc::from(out.into_bytes()));
        }
        let inputs = BuildInputs::new(values);
        let back = frames_from(&inputs).unwrap();
        assert_eq!(back, frames);
        assert_eq!(object_from(&inputs, "a.b.001").unwrap(), obj);
        assert_eq!(archive_object("a.b.001").unwrap().as_str(), "archive.a.b.001");
        assert_eq!(frames_inputs().unwrap().len(), 3);
        assert_eq!(
            frames_inputs().unwrap()[0],
            InputId::Source(datum_item("GROUND_Z").unwrap())
        );
        assert_eq!(kit_path(&["Detail", "GLASS_T"]).unwrap().as_str(), "kit.Detail.GLASS_T");
        assert_eq!(datum_item("TIER").unwrap().as_str(), "datum.TIER");
    }

    #[test]
    fn a_scene_constant_reads_back_as_its_number() {
        let c = |name: &str, text: &str| Constant {
            name: name.to_owned(),
            text: text.to_owned(),
            value: serde_json::from_str(text).unwrap(),
        };
        let mut values = BTreeMap::new();
        for k in [c("r", "75.0"), c("list", "[1, 2]")] {
            let (id, fp, out) = scene_constant_source(&k).unwrap();
            assert_eq!(fp, k.fingerprint());
            values.insert(InputId::Source(id), Arc::from(out.into_bytes()));
        }
        let inputs = BuildInputs::new(values);
        assert_eq!(scene_constant("r").unwrap().as_str(), "scene.r");
        assert_eq!(scene_number_from(&inputs, "r").unwrap(), 75.0);
        assert!(scene_number_from(&inputs, "list").is_err());
        assert!(scene_number_from(&inputs, "absent").is_err());
    }
}
