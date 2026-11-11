//! The Seoul archive (`docs/detail-notes/seoul/archive/geometry`), data only: every object of the chunk files, scene.json's
//! constants and scene_index.json, the port of `seoul_plan.load_archive` with `Ctx`'s lookups by id, role and group.
//!
//! Each object keeps its ndjson line ([`Object::line`]) and each constant its JSON text ([`Constant::text`]), so a node
//! fingerprints exactly the source it reads. Objects are in id order, as `load_archive` returns them; an id given twice
//! is an error, as there. A role's or group's objects are in id order (`ctx.role`, `ctx.group`).

pub mod object;
pub mod scene;

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

pub use object::{Geometry, Object};
pub use scene::{Constant, SceneIndex};

use crate::error::{Result, SeoulError, read_text};

/// The archive's folder under the repo (`seoul_plan.ARCHIVE`).
pub const ARCHIVE: &str = "docs/detail-notes/seoul/archive/geometry";
/// The chunk files' folder under it (`seoul_plan.CHUNKS`).
pub const CHUNKS: &str = "chunks";
/// A chunk file's extension (`seoul_plan.CHUNK_GLOB` is `*.ndjson`).
pub const CHUNK_EXT: &str = "ndjson";
/// The scene file (`seoul_plan.SCENE`).
pub const SCENE: &str = "scene.json";
/// The scene index (`seoul_plan.SCENE_INDEX`).
pub const SCENE_INDEX: &str = "scene_index.json";

/// The loaded archive.
#[derive(Clone, Debug)]
pub struct Archive {
    /// Every object, in id order.
    objects: Vec<Object>,
    /// Each id's position in `objects`.
    by_id: BTreeMap<String, usize>,
    /// Each role's objects' positions, in id order.
    roles: BTreeMap<String, Vec<usize>>,
    /// Each group's objects' positions, in id order.
    groups: BTreeMap<String, Vec<usize>>,
    /// scene.json's constants by name.
    constants: BTreeMap<String, Constant>,
    /// scene_index.json.
    index: SceneIndex,
}

impl Archive {
    /// Loads the archive under `repo` ([`ARCHIVE`]).
    pub fn load(repo: &Path) -> Result<Self> {
        Self::load_from(&repo.join(ARCHIVE))
    }

    /// Loads the archive in `folder` (its [`CHUNKS`], [`SCENE`] and [`SCENE_INDEX`]).
    pub fn load_from(folder: &Path) -> Result<Self> {
        let mut objects = Vec::new();
        for path in chunk_files(&folder.join(CHUNKS))? {
            let text = read_text(&path)?;
            for (n, line) in text.lines().enumerate() {
                if line.trim().is_empty() {
                    continue;
                }
                let place = format!("{}:{}", path.display(), n + 1);
                objects.push(Object::parse(line, &place)?);
            }
        }
        let constants = scene::constants(&folder.join(SCENE))?;
        let index = SceneIndex::load(&folder.join(SCENE_INDEX))?;
        Self::new(objects, constants, index)
    }

    /// The archive of these objects (any order), constants and index; an error when an id appears twice.
    pub fn new(mut objects: Vec<Object>, constants: BTreeMap<String, Constant>, index: SceneIndex) -> Result<Self> {
        objects.sort_by(|a, b| a.id.cmp(&b.id));
        let mut by_id = BTreeMap::new();
        let mut roles: BTreeMap<String, Vec<usize>> = BTreeMap::new();
        let mut groups: BTreeMap<String, Vec<usize>> = BTreeMap::new();
        for (i, o) in objects.iter().enumerate() {
            if by_id.insert(o.id.clone(), i).is_some() {
                return Err(SeoulError::Archive {
                    reason: format!("archive id {} appears twice", o.id),
                });
            }
            roles.entry(o.role.clone()).or_default().push(i);
            groups.entry(o.parent_group.clone()).or_default().push(i);
        }
        Ok(Self {
            objects,
            by_id,
            roles,
            groups,
            constants,
            index,
        })
    }

    /// Every object, in id order (`ctx.objects`).
    #[must_use]
    pub fn objects(&self) -> &[Object] {
        &self.objects
    }

    /// The object with this id.
    #[must_use]
    pub fn get(&self, id: &str) -> Option<&Object> {
        self.by_id.get(id).map(|&i| &self.objects[i])
    }

    /// The object with this id, or an error naming it.
    pub fn object(&self, id: &str) -> Result<&Object> {
        self.get(id).ok_or_else(|| SeoulError::Archive {
            reason: format!("no object has id {id}"),
        })
    }

    /// A role's objects, in id order (`ctx.role`); none for a role no object has.
    #[must_use]
    pub fn role(&self, role: &str) -> Vec<&Object> {
        self.picks(self.roles.get(role))
    }

    /// A group's objects, in id order (`ctx.group`).
    #[must_use]
    pub fn group(&self, group: &str) -> Vec<&Object> {
        self.picks(self.groups.get(group))
    }

    /// The roles, in name order, with their object counts.
    pub fn role_counts(&self) -> impl Iterator<Item = (&str, usize)> {
        self.roles.iter().map(|(k, v)| (k.as_str(), v.len()))
    }

    /// The groups, in name order, with their object counts.
    pub fn group_counts(&self) -> impl Iterator<Item = (&str, usize)> {
        self.groups.iter().map(|(k, v)| (k.as_str(), v.len()))
    }

    /// The objects at these positions.
    fn picks(&self, at: Option<&Vec<usize>>) -> Vec<&Object> {
        at.map(|v| v.iter().map(|&i| &self.objects[i]).collect())
            .unwrap_or_default()
    }

    /// scene.json's constants by name (`ctx.constants`).
    #[must_use]
    pub fn constants(&self) -> &BTreeMap<String, Constant> {
        &self.constants
    }

    /// One constant, or an error naming it.
    pub fn constant(&self, name: &str) -> Result<&Constant> {
        self.constants.get(name).ok_or_else(|| SeoulError::Archive {
            reason: format!("scene.json has no constant {name}"),
        })
    }

    /// A constant that is a number.
    pub fn number(&self, name: &str) -> Result<f64> {
        let c = self.constant(name)?;
        c.value.as_f64().ok_or_else(|| SeoulError::Archive {
            reason: format!("scene.json's constant {name} is {}, not a number", c.text),
        })
    }

    /// scene_index.json.
    #[must_use]
    pub fn index(&self) -> &SceneIndex {
        &self.index
    }
}

/// The chunk files in a folder, in path order (`sorted(CHUNKS.glob(CHUNK_GLOB))`).
fn chunk_files(folder: &Path) -> Result<Vec<PathBuf>> {
    let io = |source| SeoulError::Io {
        path: folder.to_owned(),
        source,
    };
    let mut out = Vec::new();
    for entry in std::fs::read_dir(folder).map_err(io)? {
        let path = entry.map_err(io)?.path();
        if path.extension().is_some_and(|e| e == CHUNK_EXT) {
            out.push(path);
        }
    }
    out.sort();
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn obj(id: &str, role: &str, group: &str) -> Object {
        let line = format!(
            r#"{{"id":"{id}","name":"n","parent_group":"{group}","role":"{role}","kind":"point","material":"m","geometry":{{"position_m":[0,0,0]}},"tags":[],"physical":true}}"#
        );
        Object::parse(&line, "test").unwrap()
    }

    #[test]
    fn objects_sort_by_id_and_group_by_role_and_group() {
        let a = Archive::new(
            vec![obj("b.2", "r", "g"), obj("a.1", "r", "h"), obj("c.3", "s", "g")],
            BTreeMap::new(),
            SceneIndex::default(),
        )
        .unwrap();
        let ids: Vec<&str> = a.objects().iter().map(|o| o.id.as_str()).collect();
        assert_eq!(ids, ["a.1", "b.2", "c.3"]);
        let r: Vec<&str> = a.role("r").iter().map(|o| o.id.as_str()).collect();
        assert_eq!(r, ["a.1", "b.2"]);
        let g: Vec<&str> = a.group("g").iter().map(|o| o.id.as_str()).collect();
        assert_eq!(g, ["b.2", "c.3"]);
        assert!(a.role("none").is_empty());
        assert_eq!(a.object("c.3").unwrap().role, "s");
    }

    #[test]
    fn an_id_twice_is_an_error() {
        let r = Archive::new(
            vec![obj("a", "r", "g"), obj("a", "s", "g")],
            BTreeMap::new(),
            SceneIndex::default(),
        );
        assert!(matches!(r, Err(SeoulError::Archive { .. })));
    }
}
