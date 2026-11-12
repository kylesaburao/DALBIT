//! `towers.coplanar` (the "No z-fighting" process rule, `docs/BUILDER.md`): no two parts' faces coplanar and
//! overlapping. The predicate is `seoul_stadium_checks.coplanar`'s, ported in `planar::coplanar_overlap`: faces facing
//! the same way, within `Kit.Detail.COPLANAR_TOL` of one plane (the Python's `COPLANAR_TOL`), overlapping by more than
//! `planar::sliver_area` of it (`SLIVER_AREA`, `COPLANAR_TOL` squared). Local: only pairs whose boxes, grown by the
//! tolerance, meet in a `spatial::Grid3` are tested.
//!
//! One line per pair of elements with an offending pair of parts (an element with itself when both parts are its),
//! then one passing line per element with none.

use std::collections::{BTreeMap, BTreeSet};

use ::checks::Outcome;
use geom::solid::Polyhedron;
use planar::{coplanar_overlap, sliver_area};
use spatial::Grid3;

use crate::checks::{Rows, check_id, element, row_name, row_solid, worst};
use crate::keep::Result;
use crate::keep::column::INDEX_CELL;
use crate::names::check;

/// The check over `rows`, `tol` being `Kit.Detail.COPLANAR_TOL`.
pub fn coplanar(rows: &Rows<'_>, tol: f64) -> Result<Vec<Outcome>> {
    let sliver = sliver_area(tol);
    let mut parts: Vec<(usize, Polyhedron, String)> = Vec::new();
    let mut grid = Grid3::new(INDEX_CELL)?;
    for (k, (_, rs)) in rows.iter().enumerate() {
        for r in *rs {
            let poly = row_solid(r)?.polyhedron()?;
            grid.insert(parts.len(), poly.aabb()?.expand(tol)?)?;
            parts.push((k, poly, row_name(r)));
        }
    }
    let mut found: BTreeMap<(usize, usize), Vec<(String, f64)>> = BTreeMap::new();
    for (i, j) in grid.pairs() {
        let (Some(a), Some(b)) = (parts.get(i), parts.get(j)) else {
            continue;
        };
        if let Some(area) = coplanar_overlap(&a.1, &b.1, tol, sliver)? {
            let key = (a.0.min(b.0), a.0.max(b.0));
            found
                .entry(key)
                .or_default()
                .push((format!("{} and {}", a.2, b.2), area));
        }
    }
    let id = check_id(check::COPLANAR)?;
    let mut out = Vec::new();
    let mut offending = BTreeSet::new();
    for ((ka, kb), pairs) in &found {
        let (Some((ea, _)), Some((eb, _))) = (rows.get(*ka), rows.get(*kb)) else {
            continue;
        };
        offending.extend([*ka, *kb]);
        let message = format!(
            "{} part pairs share a face plane within COPLANAR_TOL {tol} over more than {sliver} sq studs, by area [{}]",
            pairs.len(),
            worst(pairs)
        );
        out.push(if ka == kb {
            Outcome::new(id.clone(), element(ea)?, false, &message)?
        } else {
            Outcome::between(id.clone(), element(ea)?, element(eb)?, false, &message)?
        });
    }
    for (k, (e, rs)) in rows.iter().enumerate() {
        if !offending.contains(&k) {
            let message = format!("{} parts, no coplanar overlapping faces", rs.len());
            out.push(Outcome::new(id.clone(), element(e)?, true, &message)?);
        }
    }
    Ok(out)
}
