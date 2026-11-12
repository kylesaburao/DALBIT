//! The node harness's `boxes.csv`, `tris.csv` and `blobs.csv` (`oracle/recorder.js`'s `report`): one row per box,
//! triangle or blob in creation order, which per tower and material is the export's order.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::path::Path;

use serde_json::{Value, json};

use super::super::support::field;

/// The harness's files.
const BOXES_CSV: &str = "boxes.csv";
const TRIS_CSV: &str = "tris.csv";
const BLOBS_CSV: &str = "blobs.csv";
/// The columns both files start with (the tower, its source, the material).
const TOWER: &str = "tower";
const MAT: &str = "mat";
/// A box's centre, its columns' lengths and its columns as unit vectors (`r<row><column>`).
const CENTRE: [&str; 3] = ["cx", "cy", "cz"];
const SIZE: [&str; 3] = ["sx", "sy", "sz"];
const UNIT: [[&str; 3]; 3] = [["r00", "r10", "r20"], ["r01", "r11", "r21"], ["r02", "r12", "r22"]];
/// A triangle's corners, its normals (one per corner) and its texture coordinates (empty when it has none).
const POS: [&str; 9] = ["p0", "p1", "p2", "p3", "p4", "p5", "p6", "p7", "p8"];
const NOR: [&str; 9] = ["n0", "n1", "n2", "n3", "n4", "n5", "n6", "n7", "n8"];
const UV: [&str; 6] = ["u0", "u1", "u2", "u3", "u4", "u5"];
/// A blob's centre then scale (the export's six values).
const BLOB: [&str; 6] = ["x", "y", "z", "sx", "sy", "sz"];
/// The csv's separator.
const SEP: char = ',';

/// One box row.
pub struct BoxRow {
    /// The harness's tag: builder, site, helper.
    pub tag: Value,
    /// Its centre.
    pub centre: [f64; 3],
    /// Its columns' lengths.
    pub size: [f64; 3],
    /// Its columns as unit vectors.
    pub unit: [[f64; 3]; 3],
}

/// One triangle row.
pub struct TriRow {
    /// The harness's tag.
    pub tag: Value,
    /// The corners.
    pub pos: [f64; 9],
    /// The normals.
    pub nor: [f64; 9],
    /// The texture coordinates, on the glass keys only.
    pub uv: Option<[f64; 6]>,
}

/// One blob row.
pub struct BlobRow {
    /// The harness's tag.
    pub tag: Value,
    /// Centre, then scale.
    pub values: [f64; 6],
}

/// The rows by tower and material, in creation order.
pub struct Rows {
    boxes: BTreeMap<(String, String), Vec<BoxRow>>,
    tris: BTreeMap<(String, String), Vec<TriRow>>,
    blobs: BTreeMap<(String, String), Vec<BlobRow>>,
}

/// A csv file as its header and its rows, each row a column-name lookup.
fn read(path: &Path) -> Vec<BTreeMap<String, String>> {
    let text = std::fs::read_to_string(path).unwrap_or_else(|e| panic!("{}: {e}", path.display()));
    let mut lines = text.lines();
    let header: Vec<String> = lines.next().unwrap().split(SEP).map(str::to_owned).collect();
    lines
        .map(|line| header.iter().cloned().zip(line.split(SEP).map(str::to_owned)).collect())
        .collect()
}

fn num(row: &BTreeMap<String, String>, column: &str) -> f64 {
    row[column]
        .parse()
        .unwrap_or_else(|e| panic!("{column} {:?}: {e}", row[column]))
}

fn tag(row: &BTreeMap<String, String>) -> Value {
    json!({
        field::BUILDER: row[field::BUILDER],
        field::SITE: row[field::SITE].parse::<u64>().unwrap(),
        field::HELPER: row[field::HELPER],
    })
}

fn key(row: &BTreeMap<String, String>) -> (String, String) {
    (row[TOWER].clone(), row[MAT].clone())
}

impl Rows {
    /// Reads both files from the harness's output folder.
    pub fn read(dir: &Path) -> Self {
        let mut boxes: BTreeMap<_, Vec<BoxRow>> = BTreeMap::new();
        for row in read(&dir.join(BOXES_CSV)) {
            boxes.entry(key(&row)).or_default().push(BoxRow {
                tag: tag(&row),
                centre: CENTRE.map(|c| num(&row, c)),
                size: SIZE.map(|c| num(&row, c)),
                unit: UNIT.map(|column| column.map(|c| num(&row, c))),
            });
        }
        let mut tris: BTreeMap<_, Vec<TriRow>> = BTreeMap::new();
        for row in read(&dir.join(TRIS_CSV)) {
            let uv = if row[UV[0]].is_empty() {
                assert!(
                    UV.iter().all(|c| row[*c].is_empty()),
                    "a triangle's uv is whole or absent"
                );
                None
            } else {
                Some(UV.map(|c| num(&row, c)))
            };
            tris.entry(key(&row)).or_default().push(TriRow {
                tag: tag(&row),
                pos: POS.map(|c| num(&row, c)),
                nor: NOR.map(|c| num(&row, c)),
                uv,
            });
        }
        let mut blobs: BTreeMap<_, Vec<BlobRow>> = BTreeMap::new();
        for row in read(&dir.join(BLOBS_CSV)) {
            blobs.entry(key(&row)).or_default().push(BlobRow {
                tag: tag(&row),
                values: BLOB.map(|c| num(&row, c)),
            });
        }
        Self { boxes, tris, blobs }
    }

    /// Takes `tower`'s box rows of `mat`.
    pub fn boxes(&mut self, tower: &str, mat: &str) -> Vec<BoxRow> {
        self.boxes
            .remove(&(tower.to_owned(), mat.to_owned()))
            .unwrap_or_default()
    }

    /// Takes `tower`'s triangle rows of `mat`.
    pub fn tris(&mut self, tower: &str, mat: &str) -> Vec<TriRow> {
        self.tris
            .remove(&(tower.to_owned(), mat.to_owned()))
            .unwrap_or_default()
    }

    /// Takes `tower`'s blob rows of `mat`.
    pub fn blobs(&mut self, tower: &str, mat: &str) -> Vec<BlobRow> {
        self.blobs
            .remove(&(tower.to_owned(), mat.to_owned()))
            .unwrap_or_default()
    }

    /// Every row of `tower` was taken: the harness drew no material the export lacks.
    pub fn assert_used(&self, tower: &str) {
        let left: Vec<_> = self
            .boxes
            .keys()
            .chain(self.tris.keys())
            .chain(self.blobs.keys())
            .filter(|(t, _)| t == tower)
            .collect();
        assert!(left.is_empty(), "{tower}: harness rows the export lacks: {left:?}");
    }
}
