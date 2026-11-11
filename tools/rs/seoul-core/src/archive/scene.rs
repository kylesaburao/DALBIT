//! scene.json's `constants` (each with its JSON text, for its fingerprint) and scene_index.json's counts.

use std::collections::BTreeMap;
use std::path::Path;

use cache::{Fingerprint, FingerprintBuilder};
use serde::Deserialize;
use serde_json::value::RawValue;

use crate::error::{Result, SeoulError, read_text};

/// The domain of a scene constant's source fingerprint.
pub const CONSTANT_DOMAIN: &str = "seoul.archive.constant";

/// One scene constant.
#[derive(Clone, Debug, PartialEq)]
pub struct Constant {
    /// Its name.
    pub name: String,
    /// Its JSON text as scene.json writes it.
    pub text: String,
    /// Its value.
    pub value: serde_json::Value,
}

impl Constant {
    /// Its source fingerprint: [`CONSTANT_DOMAIN`] over its name and text.
    #[must_use]
    pub fn fingerprint(&self) -> Fingerprint {
        FingerprintBuilder::new(CONSTANT_DOMAIN)
            .str(&self.name)
            .bytes(self.text.as_bytes())
            .finish()
    }
}

/// scene.json: only its constants are read (`json.load(f)["constants"]`); serde skips every other field.
#[derive(Deserialize)]
struct Scene<'a> {
    #[serde(borrow)]
    constants: BTreeMap<String, &'a RawValue>,
}

/// scene.json's constants by name.
pub(crate) fn constants(path: &Path) -> Result<BTreeMap<String, Constant>> {
    let text = read_text(path)?;
    let json = |source| SeoulError::Json {
        place: path.display().to_string(),
        source,
    };
    let scene: Scene<'_> = serde_json::from_str(&text).map_err(json)?;
    let mut out = BTreeMap::new();
    for (name, raw) in scene.constants {
        let value = serde_json::from_str(raw.get()).map_err(json)?;
        out.insert(
            name.clone(),
            Constant {
                name,
                text: raw.get().to_owned(),
                value,
            },
        );
    }
    Ok(out)
}

/// One group of scene_index.json.
#[derive(Clone, Debug, Default, PartialEq, Eq, Deserialize)]
pub struct IndexGroup {
    /// The group's id (an object's `parent_group`).
    pub id: String,
    /// Its object count.
    pub object_count: usize,
}

/// scene_index.json's counts (`check_counts` reads `object_count` and each group's).
#[derive(Clone, Debug, Default, PartialEq, Eq, Deserialize)]
pub struct SceneIndex {
    /// The archive's object count.
    pub object_count: usize,
    /// The groups.
    pub groups: Vec<IndexGroup>,
}

impl SceneIndex {
    /// Reads scene_index.json.
    pub fn load(path: &Path) -> Result<Self> {
        let text = read_text(path)?;
        serde_json::from_str(&text).map_err(|source| SeoulError::Json {
            place: path.display().to_string(),
            source,
        })
    }
}
