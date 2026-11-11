//! The CSV: one row per part added, removed, moved, turned or reflagged (the last with `flags_a` and `flags_b`), on the report's basis (the joined parts with the join on,
//! else the raw ones; the `basis` column says which), elements by id and each element's changes in kind, then index,
//! order. A field holding a comma, a quote or a line break is quoted, its quotes doubled (RFC 4180). Deterministic.

use geom::Vec3;

use crate::change::{Change, PartRef};
use crate::diff::Diff;
use crate::report::num;

/// The header row.
pub const CSV_HEADER: &str = "basis,kind,element,region,cases,shape,finish,\
a_index,a_pieces,a_x,a_y,a_z,a_sx,a_sy,a_sz,\
b_index,b_pieces,b_x,b_y,b_z,b_sx,b_sy,b_sz,\
distance,shape_shift,rotation_deg,size_change,flags_a,flags_b";
/// The `basis` column's values.
const BASIS_JOINED: &str = "joined";
const BASIS_RAW: &str = "raw";
/// Joins a change's case names in the `cases` column.
const CASE_JOIN: &str = ";";
/// The fields of a side the change has no part on.
const NO_SIDE_FIELDS: usize = 8;

/// A field, quoted when it must be.
fn field(s: &str) -> String {
    if s.contains([',', '"', '\n', '\r']) {
        format!("\"{}\"", s.replace('"', "\"\""))
    } else {
        s.to_owned()
    }
}

/// A side's fields: index, pieces, centre and size (empty when the change has no part there).
fn side(p: Option<&PartRef>) -> Vec<String> {
    let v = |v: Vec3| [num(v.x), num(v.y), num(v.z)];
    match p {
        Some(p) => {
            let mut out = vec![p.index.to_string(), p.pieces.to_string()];
            out.extend(v(p.centre));
            out.extend(v(p.size));
            out
        }
        None => vec![String::new(); NO_SIDE_FIELDS],
    }
}

impl Diff {
    /// The CSV (module doc), header first, every line ended by a newline.
    #[must_use]
    pub fn csv(&self) -> String {
        let basis = if self.options.join { BASIS_JOINED } else { BASIS_RAW };
        let mut out = String::from(CSV_HEADER);
        out.push('\n');
        for e in &self.elements {
            for c in e.changes() {
                out.push_str(&self.row(basis, c).join(","));
                out.push('\n');
            }
        }
        out
    }

    /// One change's row.
    fn row(&self, basis: &str, c: &Change) -> Vec<String> {
        let region = c
            .region
            .and_then(|g| self.options.regions.get(g))
            .map_or(String::new(), |g| g.name.clone());
        let cases: Vec<&str> = c
            .cases
            .iter()
            .filter_map(|&k| self.options.cases.get(k))
            .map(|k| k.name.as_str())
            .collect();
        let mut row = vec![
            basis.to_owned(),
            c.kind.name().to_owned(),
            field(&c.element),
            field(&region),
            field(&cases.join(CASE_JOIN)),
            c.shape.name().to_owned(),
            field(&c.finish),
        ];
        row.extend(side(c.a.as_ref()));
        row.extend(side(c.b.as_ref()));
        row.extend([num(c.distance), num(c.shape_shift), num(c.rotation), num(c.size_change)]);
        let [fa, fb] = c.flags.clone().unwrap_or_default();
        row.extend([field(&fa), field(&fb)]);
        row
    }
}
