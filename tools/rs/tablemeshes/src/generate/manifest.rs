//! The export manifests `tablemeshes gen` reads: `<out>/<item>/manifest.json`, schema 1
//! (`docs/detail-notes/72/mesh-contract.md` section 2). Only the fields the runtime table needs are read; the rest of a
//! manifest (recipe, variant, drivers, hashes, triangle counts, files) is the Blender side's.

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};

use serde::Deserialize;

/// The manifest file's name.
pub const MANIFEST_FILE: &str = "manifest.json";
/// The manifest schema this reads.
pub const SCHEMA: u32 = 1;
/// A liquid mesh's role.
pub const LIQUID_ROLE: &str = "liquid";

/// A frame in the item's frame: a position and a 3x3 rotation, row-major.
#[derive(Clone, Debug, Deserialize, PartialEq)]
pub struct Frame {
    /// Studs.
    pub pos: [f64; 3],
    /// Row-major.
    pub rot: [[f64; 3]; 3],
}

/// One map of a mesh: the upload it is.
#[derive(Clone, Debug, Deserialize, PartialEq, Eq)]
pub struct MapEntry {
    /// The upload name its id is looked up by.
    pub upload: String,
}

/// A resolved finish: what a liquid, glow or see-through mesh is drawn with.
#[derive(Clone, Debug, Deserialize, PartialEq)]
pub struct Look {
    /// The material's name.
    pub material: String,
    /// The colour, 0 to 255 each.
    pub rgb: [f64; 3],
    /// 0 opaque to 1 invisible.
    pub transparency: f64,
    /// 0 to 1.
    pub reflectance: f64,
}

/// An attribute value a selector compares an entry's attribute with.
#[derive(Clone, Debug, Deserialize, PartialEq)]
#[serde(untagged)]
pub enum AttrValue {
    /// A boolean attribute.
    Bool(bool),
    /// A number.
    Num(f64),
    /// Text.
    Str(String),
}

/// What picks the item at run time (`FoodMeshRules.itemFor`): an entry of `recipe` whose attributes equal `attrs` and
/// leave every name in `absent` unset.
#[derive(Clone, Debug, Deserialize, PartialEq)]
pub struct Selector {
    /// The recipe the entry carries (a prop's id for an Edit-time prop).
    pub recipe: String,
    /// Attribute name to the value it must equal.
    pub attrs: BTreeMap<String, AttrValue>,
    /// Attribute names that must be unset.
    pub absent: Vec<String>,
}

/// An uploaded mesh of an item (each once).
#[derive(Clone, Debug, Deserialize, PartialEq)]
pub struct MeshEntry {
    /// The upload name (the FBX's).
    pub name: String,
    /// `solid`, `tone`, `fat`, `sear`, `liquid`, `rider` or `glow`.
    pub role: String,
    /// Map kind to its upload.
    #[serde(default)]
    pub maps: BTreeMap<String, MapEntry>,
    /// The box in the mesh's own frame.
    pub size: [f64; 3],
    /// A tone, fat or sear mesh's FoodSide.
    #[serde(default)]
    pub side: Option<u8>,
    /// A liquid's or glow's finish, or the finish a textured mesh takes its transparency from.
    #[serde(default)]
    pub finish: Option<String>,
    /// The finish resolved, for a mesh whose `finish` names none (a liquid, glow or see-through mesh).
    #[serde(default)]
    pub look: Option<Look>,
    /// The runtime part name it is found by.
    #[serde(default)]
    pub part: Option<String>,
    /// A liquid's full height.
    #[serde(default)]
    pub full_h: Option<f64>,
    /// The colour map's alpha cuts the mesh.
    #[serde(default)]
    pub alpha: Option<bool>,
    /// The vessel of a flair slot (the plate, a cup): what a worn flair replaces.
    #[serde(default)]
    pub vessel: Option<bool>,
}

/// A mesh shown at a stage and where.
#[derive(Clone, Debug, Deserialize, PartialEq)]
pub struct Show {
    /// The mesh's upload name.
    pub mesh: String,
    /// Its box centre and frame in the item's frame.
    pub cf: Frame,
    /// The nested Model it is parented to; absent for the item's root.
    #[serde(default)]
    pub model: Option<String>,
}

/// A stage of an item.
#[derive(Clone, Debug, Deserialize, PartialEq)]
pub struct StageEntry {
    /// Lowercase letters and digits.
    pub name: String,
    /// The count left or the fill fraction.
    pub value: f64,
    /// Every mesh shown at the stage.
    pub show: Vec<Show>,
}

/// A real Part of the parts version the runtime keeps beside the meshes.
#[derive(Clone, Debug, Deserialize, PartialEq, Eq)]
pub struct KeepEntry {
    /// The part's name.
    pub name: String,
    /// The nested Model names to it from the item's root.
    pub path: Vec<String>,
    /// Kept visible (true) or invisible.
    pub show: bool,
}

/// One item's manifest.
#[derive(Clone, Debug, Deserialize, PartialEq)]
pub struct Manifest {
    /// Must be [`SCHEMA`].
    pub schema: u32,
    /// The item id.
    pub item: String,
    /// What picks the item at run time; at least one.
    #[serde(default)]
    pub select: Vec<Selector>,
    /// Each upload once.
    pub meshes: Vec<MeshEntry>,
    /// The stages in the dump's order.
    pub stages: Vec<StageEntry>,
    /// The nested Models' pivots by path joined with `/`.
    #[serde(default)]
    pub models: BTreeMap<String, Frame>,
    /// The kept parts.
    #[serde(default)]
    pub keep: Vec<KeepEntry>,
}

impl Manifest {
    /// Reads and checks a manifest's text; `origin` names it in errors.
    pub fn parse(text: &str, origin: &str) -> Result<Self, String> {
        let manifest: Self = serde_json::from_str(text).map_err(|e| format!("{origin}: {e}"))?;
        manifest.check().map_err(|e| format!("{origin}: {e}"))?;
        Ok(manifest)
    }

    fn check(&self) -> Result<(), String> {
        if self.schema != SCHEMA {
            return Err(format!("schema {} (this reads {SCHEMA})", self.schema));
        }
        if self.select.is_empty() {
            return Err("no select: export it again from a dump whose items have selectors".to_owned());
        }
        for mesh in &self.meshes {
            // the runtime takes a liquid's full height from its box (FoodMeshRules.placement), as setFill scales it
            if mesh.role == LIQUID_ROLE && mesh.full_h.is_some_and(|h| h != mesh.size[0]) {
                return Err(format!(
                    "liquid {} has full_h {:?} but its box is {} along its frame's X",
                    mesh.name, mesh.full_h, mesh.size[0]
                ));
            }
        }
        let mut names: Vec<&str> = self.meshes.iter().map(|m| m.name.as_str()).collect();
        names.sort_unstable();
        if let Some(pair) = names.windows(2).find(|w| w[0] == w[1]) {
            return Err(format!("mesh {} is listed twice", pair[0]));
        }
        let mut stages: Vec<&str> = self.stages.iter().map(|s| s.name.as_str()).collect();
        stages.sort_unstable();
        if let Some(pair) = stages.windows(2).find(|w| w[0] == w[1]) {
            return Err(format!("stage {} is listed twice", pair[0]));
        }
        for stage in &self.stages {
            for show in &stage.show {
                if !names.contains(&show.mesh.as_str()) {
                    return Err(format!(
                        "stage {} shows {}, which is not in meshes",
                        stage.name, show.mesh
                    ));
                }
            }
        }
        Ok(())
    }

    /// The mesh named `name`.
    #[must_use]
    pub fn mesh(&self, name: &str) -> Option<&MeshEntry> {
        self.meshes.iter().find(|m| m.name == name)
    }
}

/// Every `manifest.json` under `dir`, in path order, as (path, text).
fn find(dir: &Path, found: &mut Vec<PathBuf>) -> Result<(), String> {
    let mut entries: Vec<PathBuf> = fs::read_dir(dir)
        .map_err(|e| format!("cannot read {}: {e}", dir.display()))?
        .filter_map(|e| e.ok().map(|e| e.path()))
        .collect();
    entries.sort();
    for path in entries {
        if path.is_dir() {
            find(&path, found)?;
        } else if path.file_name().is_some_and(|n| n == MANIFEST_FILE) {
            found.push(path);
        }
    }
    Ok(())
}

/// Every manifest under the `--out` folders, by item id; an item in two manifests is an error naming both files.
pub fn load(outs: &[PathBuf]) -> Result<BTreeMap<String, Manifest>, String> {
    let mut items: BTreeMap<String, (PathBuf, Manifest)> = BTreeMap::new();
    for out in outs {
        let mut paths = Vec::new();
        find(out, &mut paths)?;
        for path in paths {
            let text = fs::read_to_string(&path).map_err(|e| format!("cannot read {}: {e}", path.display()))?;
            let manifest = Manifest::parse(&text, &path.display().to_string())?;
            if let Some((first, _)) = items.get(&manifest.item) {
                return Err(format!(
                    "item {} is in {} and in {}",
                    manifest.item,
                    first.display(),
                    path.display()
                ));
            }
            items.insert(manifest.item.clone(), (path, manifest));
        }
    }
    if items.is_empty() {
        return Err(format!("no {MANIFEST_FILE} under {outs:?}"));
    }
    Ok(items.into_iter().map(|(id, (_, m))| (id, m)).collect())
}

#[cfg(test)]
mod tests {
    use super::*;

    const GOOD: &str = r#"{"schema":1,"item":"x","recipe":"R","variant":null,
        "select":[{"recipe":"R","attrs":{"Food":1,"Class":"Thin","Held":false},"absent":["Seed"]}],
        "meshes":[{"name":"A","role":"solid","size":[1,2,3]}],
        "stages":[{"name":"full","driver":"D","value":1,"show":[{"mesh":"A",
          "cf":{"pos":[0,1,0],"rot":[[1,0,0],[0,1,0],[0,0,1]]}}]}]}"#;

    #[test]
    fn a_manifest_reads_with_its_optional_parts_empty() {
        let m = Manifest::parse(GOOD, "x").unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(m.item, "x");
        assert!(m.keep.is_empty() && m.models.is_empty());
        assert_eq!(m.mesh("A").map(|a| a.size), Some([1.0, 2.0, 3.0]));
    }

    #[test]
    fn a_selector_reads_its_attributes_and_absent_names() {
        let m = Manifest::parse(GOOD, "x").unwrap_or_else(|e| panic!("{e}"));
        let selector = &m.select[0];
        assert_eq!(selector.recipe, "R");
        assert_eq!(selector.attrs["Food"], AttrValue::Num(1.0));
        assert_eq!(selector.attrs["Class"], AttrValue::Str("Thin".to_owned()));
        assert_eq!(selector.attrs["Held"], AttrValue::Bool(false));
        assert_eq!(selector.absent, ["Seed"]);
    }

    #[test]
    fn a_manifest_without_selectors_or_with_a_table_attribute_is_refused() {
        let none = GOOD.replace(
            r#""select":[{"recipe":"R","attrs":{"Food":1,"Class":"Thin","Held":false},"absent":["Seed"]}],"#,
            "",
        );
        let why = Manifest::parse(&none, "x").err().unwrap_or_default();
        assert!(why.contains("no select"), "{why}");
        assert!(Manifest::parse(&GOOD.replace(r#""Food":1"#, r#""Food":[1]"#), "x").is_err());
    }

    #[test]
    fn a_vessel_flag_reads() {
        let with = GOOD.replace("\"size\":[1,2,3]", "\"size\":[1,2,3],\"vessel\":true");
        let m = Manifest::parse(&with, "x").unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(m.mesh("A").and_then(|a| a.vessel), Some(true));
    }

    #[test]
    fn a_liquid_whose_full_height_is_not_its_box_is_refused() {
        let liquid = GOOD.replace(
            r#"{"name":"A","role":"solid","size":[1,2,3]}"#,
            r#"{"name":"A","role":"liquid","size":[1,2,3],"full_h":FH}"#,
        );
        assert!(Manifest::parse(&liquid.replace("FH", "1"), "x").is_ok());
        let why = Manifest::parse(&liquid.replace("FH", "1.5"), "x")
            .err()
            .unwrap_or_default();
        assert!(why.contains("full_h"), "{why}");
    }

    #[test]
    fn a_look_reads_when_a_mesh_has_one() {
        let with = GOOD.replace(
            "\"size\":[1,2,3]",
            "\"size\":[1,2,3],\"look\":{\"material\":\"Glass\",\"rgb\":[220,235,235],\"transparency\":0.6,\"reflectance\":0.1}",
        );
        let m = Manifest::parse(&with, "x").unwrap_or_else(|e| panic!("{e}"));
        let look = m.mesh("A").and_then(|a| a.look.clone());
        assert_eq!(
            look.map(|l| (l.material, l.rgb, l.transparency)),
            Some(("Glass".to_owned(), [220.0, 235.0, 235.0], 0.6))
        );
    }

    #[test]
    fn a_wrong_schema_or_a_dangling_show_is_refused() {
        assert!(Manifest::parse(&GOOD.replace("\"schema\":1", "\"schema\":2"), "x").is_err());
        assert!(Manifest::parse(&GOOD.replace("\"mesh\":\"A\"", "\"mesh\":\"B\""), "x").is_err());
        assert!(Manifest::parse("{}", "x").is_err());
    }

    #[test]
    fn a_repeated_stage_is_refused() {
        let doubled = GOOD.replace(
            "\"stages\":[",
            "\"stages\":[{\"name\":\"full\",\"value\":1,\"show\":[]},",
        );
        assert!(Manifest::parse(&doubled, "x").is_err());
    }
}
