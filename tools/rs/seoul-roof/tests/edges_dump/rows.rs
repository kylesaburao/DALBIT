//! The rows' comparison: the Python's decoded rows and an element's rows, model by model, as the test compares them,
//! and the shipped Python's rows set beside them.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;

use geom::Vec3;
use seoul_core::ElementRows;
use seoul_core::rows::schema::{Cell, RowKey};
use seoul_core::rows::value::Ref;
use serde_json::Value;

use super::{Check, arr, idx, num};

/// A row's number against the Python's unrounded one: half the lattice's step (the writer rounds to it).
pub const ROW_TOL: f64 = 0.5 / geom::lattice::MILLI as f64 + super::PARITY;

/// A model's rows as the test compares them: per part its shape, nine numbers, finish, flags (sorted), sourceId,
/// component and light (class, face).
pub type RowList = Vec<(
    String,
    [f64; 9],
    String,
    String,
    String,
    String,
    Option<(String, String)>,
)>;

fn sorted(flags: &str) -> String {
    let mut f: Vec<char> = flags.chars().collect();
    f.sort_unstable();
    f.into_iter().collect()
}

/// The Python's rows by model.
pub fn python_rows(rows: &Value) -> BTreeMap<String, RowList> {
    let models: Vec<&str> = arr(&rows["Models"]).iter().map(|m| m[0].as_str().unwrap()).collect();
    let meta = arr(&rows["Meta"]);
    let mut lights = BTreeMap::new();
    for l in arr(&rows["Lights"]) {
        lights.insert(
            idx(&l[0]),
            (l[1].as_str().unwrap().to_owned(), l[2].as_str().unwrap().to_owned()),
        );
    }
    let mut out: BTreeMap<String, RowList> = BTreeMap::new();
    for (n, p) in arr(&rows["Parts"]).iter().enumerate() {
        let m = &meta[idx(&p[11]) - 1];
        let nine = std::array::from_fn(|k| num(&p[k + 1]));
        out.entry(models[idx(&p[13]) - 1].to_owned()).or_default().push((
            p[0].as_str().unwrap().to_owned(),
            nine,
            p[10].as_str().unwrap().to_owned(),
            sorted(p[12].as_str().unwrap()),
            m[0].as_str().unwrap().to_owned(),
            m[2].as_str().unwrap().to_owned(),
            lights.get(&(n + 1)).cloned(),
        ));
    }
    out
}

/// An element's rows by model.
pub fn rust_rows(rows: &ElementRows, out: &mut BTreeMap<String, RowList>) {
    let mut lights = BTreeMap::new();
    for l in rows.rows(RowKey::Lights) {
        if let (Cell::Ref(Ref::Local(i)), Cell::Str(class), Cell::Str(face)) = (&l[0], &l[1], &l[2]) {
            lights.insert(*i, (class.clone(), face.clone()));
        }
    }
    for (n, p) in rows.parts.iter().enumerate() {
        let Ref::Local(m) = p.model else {
            panic!("a part outside its element's models")
        };
        let meta = &rows.meta[p.meta as usize - 1];
        let (c, s, a) = (p.centre_f64(), p.size_f64(), p.angles_f64());
        out.entry(rows.models[m as usize - 1].name.clone()).or_default().push((
            p.shape.name().to_owned(),
            [c[0], c[1], c[2], s[0], s[1], s[2], a[0], a[1], a[2]],
            p.finish.as_str().to_owned(),
            sorted(p.flags.as_str()),
            meta.source_id.clone(),
            meta.component.clone(),
            lights.get(&u32::try_from(n + 1).unwrap()).cloned(),
        ));
    }
}

pub fn compare_rows(c: &mut Check, want: &BTreeMap<String, RowList>, got: &BTreeMap<String, RowList>) {
    c.same(
        "rows.models",
        want.keys().collect::<Vec<_>>(),
        got.keys().collect::<Vec<_>>(),
    );
    for (name, w) in want {
        let Some(g) = got.get(name) else { continue };
        c.same(&format!("rows.{name}.count"), w.len(), g.len());
        for (k, (a, b)) in w.iter().zip(g).enumerate() {
            let at = format!("rows.{name}[{k}]");
            c.same(
                &format!("{at}.text"),
                (&a.0, &a.2, &a.3, &a.4, &a.5, &a.6),
                (&b.0, &b.2, &b.3, &b.4, &b.5, &b.6),
            );
            for f in 0..9 {
                c.within(&format!("{at}.n{f}"), a.1[f], b.1[f], ROW_TOL);
            }
        }
    }
}

/// The shipped Python's rows (fin holes and `SOLVE_STEPS` as committed) beside the Python's under the Rust rules,
/// model by model: the counts and, where they agree, the farthest centre moved (rule A8's move alone, both unrounded).
/// Returns the farthest move on a model whose count agrees.
pub fn shipped_diff(shipped: &Value, ruled: &BTreeMap<String, RowList>) -> f64 {
    let mut worst: f64 = 0.0;
    for (name, rows) in shipped.as_object().unwrap() {
        let rows = arr(rows);
        let g = ruled.get(name).map_or(&[][..], Vec::as_slice);
        if rows.len() != g.len() {
            println!(
                "  shipped {name}: {} rows, under the Rust rules {} (decision 1: no fin trims)",
                rows.len(),
                g.len()
            );
            continue;
        }
        let moved = rows
            .iter()
            .zip(g)
            .map(|(r, b)| (Vec3::new(num(&r[1]), num(&r[2]), num(&r[3])) - Vec3::new(b.1[0], b.1[1], b.1[2])).length())
            .fold(0.0, f64::max);
        println!(
            "  shipped {name}: {} rows, the farthest centre moved {moved:e}",
            rows.len()
        );
        worst = worst.max(moved);
    }
    worst
}
