//! The export manifests `tablemeshes gen` reads: `<out>/<item>/manifest.json`. A table item's is schema 1
//! (`docs/detail-notes/72/mesh-contract.md` section 2); a cosmetic finish's (the cosmetics pipeline's, no `schema`, no
//! `select`, with a `unit_part`) is a [`FinishManifest`]. Only the fields the runtime table needs are read; the rest of
//! a manifest (recipe, variant, drivers, hashes, triangle counts, files) is the Blender side's.

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};

use serde::Deserialize;

/// The manifest file's name.
pub const MANIFEST_FILE: &str = "manifest.json";
/// The key that tells a cosmetic finish's manifest from a table item's: the part its unit is measured on.
pub const FINISH_UNIT_PART_KEY: &str = "unit_part";
/// The manifest schema this reads.
pub const SCHEMA: u32 = 1;
/// A liquid mesh's role.
pub const LIQUID_ROLE: &str = "liquid";

/// The key of a manifest's `variant` that lists the item's length family.
pub const LENGTHS_KEY: &str = "lengths";

/// A table item's manifest keys a finish's manifest has none of.
const ITEM_ONLY_KEYS: [&str; 2] = ["schema", "select"];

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

/// One member of a length family (a held grill piece's `_short`, `_mid` and `_long`): the item and the share of its
/// cut's length it shows. The other fields of the manifest's entry are the Blender side's.
#[derive(Clone, Debug, Deserialize, PartialEq)]
pub struct Length {
    /// The item id.
    pub id: String,
    /// The fraction of the cut's length.
    pub share: f64,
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
    /// The Blender side's description of the item (a name, or an object); only its `lengths` are read ([`Self::lengths`]).
    #[serde(default)]
    pub variant: serde_json::Value,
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
        self.lengths()?;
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

    /// The item's length family from `variant.lengths`, by share (then id); empty for an item without one. A share that
    /// is not a positive finite number, or an id listed twice, is an error.
    pub fn lengths(&self) -> Result<Vec<Length>, String> {
        let Some(list) = self.variant.get(LENGTHS_KEY) else {
            return Ok(Vec::new());
        };
        let mut lengths: Vec<Length> =
            serde_json::from_value(list.clone()).map_err(|e| format!("variant.{LENGTHS_KEY}: {e}"))?;
        if let Some(bad) = lengths.iter().find(|l| !(l.share.is_finite() && l.share > 0.0)) {
            return Err(format!("variant.{LENGTHS_KEY}: {} has share {}", bad.id, bad.share));
        }
        lengths.sort_by(|a, b| a.share.total_cmp(&b.share).then_with(|| a.id.cmp(&b.id)));
        if let Some(pair) = lengths.windows(2).find(|w| w[0].id == w[1].id) {
            return Err(format!("variant.{LENGTHS_KEY}: {} is listed twice", pair[0].id));
        }
        Ok(lengths)
    }

    /// The mesh named `name`.
    #[must_use]
    pub fn mesh(&self, name: &str) -> Option<&MeshEntry> {
        self.meshes.iter().find(|m| m.name == name)
    }
}

/// One mesh of a finish: an upload placed by its box, in the finish's item units.
#[derive(Clone, Debug, Deserialize, PartialEq)]
pub struct FinishMeshEntry {
    /// The upload name (the FBX's).
    pub name: String,
    /// Map kind to its upload.
    #[serde(default)]
    pub maps: BTreeMap<String, MapEntry>,
    /// The box, in item units.
    pub box_size: [f64; 3],
    /// The box's centre in the unit part's frame, in item units.
    pub box_centre: [f64; 3],
}

/// A cosmetic finish's manifest: the meshes of one catalogue finish, modelled in item units along the unit part.
#[derive(Clone, Debug, Deserialize, PartialEq)]
pub struct FinishManifest {
    /// The catalogue finish key.
    pub item: String,
    /// Studs per item unit.
    pub unit_studs: f64,
    /// The part the item unit is measured on.
    pub unit_part: String,
    /// The axis of that part the unit runs along.
    pub unit_axis: String,
    /// Each upload once, in the finish's order.
    pub meshes: Vec<FinishMeshEntry>,
}

impl FinishManifest {
    /// Reads and checks a finish manifest's text; `origin` names it in errors.
    pub fn parse(text: &str, origin: &str) -> Result<Self, String> {
        let finish: Self = serde_json::from_str(text).map_err(|e| format!("{origin}: {e}"))?;
        finish.check().map_err(|e| format!("{origin}: {e}"))?;
        Ok(finish)
    }

    fn check(&self) -> Result<(), String> {
        if self.meshes.is_empty() {
            return Err("a finish with no meshes".to_owned());
        }
        let mut names: Vec<&str> = self.meshes.iter().map(|m| m.name.as_str()).collect();
        names.sort_unstable();
        if let Some(pair) = names.windows(2).find(|w| w[0] == w[1]) {
            return Err(format!("mesh {} is listed twice", pair[0]));
        }
        Ok(())
    }
}

/// Everything under the `--out` folders: the table items and the cosmetic finishes, each by id.
#[derive(Debug, Default)]
pub struct Manifests {
    /// Table items (schema 1).
    pub items: BTreeMap<String, Manifest>,
    /// Cosmetic finishes.
    pub finishes: BTreeMap<String, FinishManifest>,
}

/// Whether a manifest's JSON is a cosmetic finish's: a `unit_part` and none of a table item's keys.
fn is_finish(text: &str) -> bool {
    serde_json::from_str::<serde_json::Value>(text)
        .is_ok_and(|v| v.get(FINISH_UNIT_PART_KEY).is_some() && ITEM_ONLY_KEYS.iter().all(|key| v.get(key).is_none()))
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

/// Every manifest under the `--out` folders, by id; an id in two manifests is an error naming both files.
pub fn load(outs: &[PathBuf]) -> Result<Manifests, String> {
    let mut seen: BTreeMap<String, PathBuf> = BTreeMap::new();
    let mut loaded = Manifests::default();
    for out in outs {
        let mut paths = Vec::new();
        find(out, &mut paths)?;
        for path in paths {
            let text = fs::read_to_string(&path).map_err(|e| format!("cannot read {}: {e}", path.display()))?;
            let origin = path.display().to_string();
            let id = if is_finish(&text) {
                let finish = FinishManifest::parse(&text, &origin)?;
                let id = finish.item.clone();
                loaded.finishes.insert(id.clone(), finish);
                id
            } else {
                let manifest = Manifest::parse(&text, &origin)?;
                let id = manifest.item.clone();
                loaded.items.insert(id.clone(), manifest);
                id
            };
            if let Some(first) = seen.insert(id.clone(), path.clone()) {
                return Err(format!("item {id} is in {} and in {}", first.display(), path.display()));
            }
        }
    }
    if seen.is_empty() {
        return Err(format!("no {MANIFEST_FILE} under {outs:?}"));
    }
    Ok(loaded)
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

    const FAMILY: &str = r#""variant":{"cut":"thick","lengths":[
        {"id":"x_long","length":"long","share":0.4},{"id":"x","length":"mid","share":0.25},
        {"id":"x_short","length":"short","share":0.1}],"share":0.25},"#;

    #[test]
    fn a_length_family_reads_sorted_by_share_and_an_item_without_one_has_none() {
        let with = GOOD.replace(r#""variant":null,"#, FAMILY);
        let m = Manifest::parse(&with, "x").unwrap_or_else(|e| panic!("{e}"));
        let lengths = m.lengths().unwrap_or_default();
        let ids: Vec<&str> = lengths.iter().map(|l| l.id.as_str()).collect();
        assert_eq!(ids, ["x_short", "x", "x_long"]);
        assert_eq!(lengths[1].share, 0.25);
        for variant in [
            r#""variant":null,"#,
            r#""variant":"Soju","#,
            r#""variant":{"cut":"thick"},"#,
        ] {
            let plain =
                Manifest::parse(&GOOD.replace(r#""variant":null,"#, variant), "x").unwrap_or_else(|e| panic!("{e}"));
            assert_eq!(plain.lengths(), Ok(Vec::new()), "{variant}");
        }
    }

    #[test]
    fn a_length_family_with_a_bad_share_or_a_repeated_id_is_refused() {
        let with = GOOD.replace(r#""variant":null,"#, FAMILY);
        let zero = with.replace(r#""share":0.1}"#, r#""share":0}"#);
        assert!(Manifest::parse(&zero, "x").err().unwrap_or_default().contains("share"));
        let twice = with.replace(r#""id":"x_short""#, r#""id":"x""#);
        assert!(
            Manifest::parse(&twice, "x")
                .err()
                .unwrap_or_default()
                .contains("listed twice")
        );
        let no_id = with.replace(r#""id":"x_short","#, "");
        assert!(Manifest::parse(&no_id, "x").is_err());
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

    const FINISH: &str = r#"{"item":"chopsticks_x","unit_studs":0.95,"unit_part":"Chopsticks","unit_axis":"X",
        "texture_px":1024,"meshes":[{"name":"XChopsticks","kind":"textured","file":"XChopsticks.fbx",
          "maps":{"color":{"upload":"XChopsticksColor","file":"XChopsticksColor.png","shared":false}},
          "box_size":[1,0.03,0.12],"box_centre":[0,0.015,0]}]}"#;

    #[test]
    fn a_manifest_with_a_unit_part_and_no_schema_or_select_is_a_finish() {
        assert!(is_finish(FINISH));
        assert!(!is_finish(GOOD));
        assert!(!is_finish(&FINISH.replace("\"item\"", "\"schema\":1,\"item\"")));
        assert!(!is_finish("not json"));
    }

    #[test]
    fn a_finish_reads_its_unit_and_meshes() {
        let f = FinishManifest::parse(FINISH, "x").unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(
            (f.item.as_str(), f.unit_studs, f.unit_axis.as_str()),
            ("chopsticks_x", 0.95, "X")
        );
        assert_eq!(f.meshes[0].maps["color"].upload, "XChopsticksColor");
        assert_eq!(f.meshes[0].box_centre, [0.0, 0.015, 0.0]);
    }

    #[test]
    fn a_finish_with_no_meshes_or_a_repeated_mesh_is_refused() {
        let none = FINISH.replace(
            r#""meshes":[{"name":"XChopsticks","kind":"textured","file":"XChopsticks.fbx",
          "maps":{"color":{"upload":"XChopsticksColor","file":"XChopsticksColor.png","shared":false}},
          "box_size":[1,0.03,0.12],"box_centre":[0,0.015,0]}]"#,
            r#""meshes":[]"#,
        );
        assert!(FinishManifest::parse(&none, "x").is_err());
        let one = r#"{"name":"A","box_size":[1,1,1],"box_centre":[0,0,0]}"#;
        let twice = format!(r#"{{"item":"k","unit_studs":1,"unit_part":"P","unit_axis":"X","meshes":[{one},{one}]}}"#);
        assert!(FinishManifest::parse(&twice, "x").is_err());
    }
}
