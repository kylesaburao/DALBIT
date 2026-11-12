//! The page classes of a fill's comparison with the committed Site page (pull it in with
//! `#[path = "support/page_classes.rs"] mod page_classes;`): an element's parts keyed by their own Meta and model family
//! ([`keyed`]), and each difference from the page classed ([`check`]): a row one rounded input off ([`rounded`]), a
//! built row the page hides inside another element's part ([`within`]), or unexplained.
#![allow(clippy::unwrap_used, clippy::expect_used, dead_code)]

use std::collections::BTreeMap;

use geom::Milli;
use seoul_core::ElementRows;
use seoul_core::decode::read_section;
use seoul_core::rows::{Cell, Part, Ref, RowKey};
use seoul_site::names::rows::house_source;
use seoul_site::oracle::{OracleKey, OracleRow, PAGES, SECTION, compare, family_of};

use super::site_view::repo;

/// A page number's lattice steps per stud.
pub const MILLI_PER_STUD: f64 = 1000.0;
/// A rounded input moves a part's centre or angle by at most this many lattice steps, and its size by twice it (both
/// ends).
pub const ROUNDING_STEPS: i64 = 1;

/// A role's parts keyed by their Meta and family (the oracle's key, read from each part's own Meta and model), and
/// each of those parts' signs (its row and the sign's cells past the part).
#[derive(Debug, Default, PartialEq)]
pub struct Keyed {
    pub rows: BTreeMap<OracleKey, Vec<OracleRow>>,
    pub signs: Vec<(OracleRow, Vec<Cell>)>,
}

/// The parts of `e` whose Meta is the house role `role`'s.
pub fn keyed(e: &ElementRows, role: &str) -> Keyed {
    let mut out = Keyed::default();
    let mut by_index = BTreeMap::new();
    let at = |i: u32| usize::try_from(i).ok().and_then(|i| i.checked_sub(1));
    for (i, p) in e.parts.iter().enumerate() {
        let meta = at(p.meta).and_then(|m| e.meta.get(m)).unwrap();
        if meta.component != role || meta.source_id != house_source(role) {
            continue;
        }
        let Ref::Local(m) = &p.model else {
            panic!("a {role} part with no model of its own");
        };
        let k = OracleKey {
            source_id: meta.source_id.clone(),
            component: meta.component.clone(),
            placement: meta.placement.clone(),
            family: family_of(&e.models[at(*m).unwrap()].name).to_owned(),
        };
        let row = OracleRow::from(p);
        out.rows.entry(k).or_default().push(row.clone());
        by_index.insert(u32::try_from(i + 1).unwrap(), row);
    }
    for list in out.rows.values_mut() {
        list.sort();
    }
    for r in e.rows(RowKey::Signs) {
        if let Some(Cell::Ref(Ref::Local(i))) = r.first()
            && let Some(row) = by_index.get(i)
        {
            out.signs.push((row.clone(), r[1..].to_vec()));
        }
    }
    out.signs.sort();
    out
}

/// The committed Site page's rows.
pub fn page_rows() -> ElementRows {
    read_section(&repo().join(PAGES), SECTION).unwrap().rows
}

/// Whether `inner` lies wholly inside the box `outer` (plan corners and z range).
pub fn within(inner: &OracleRow, outer: &Part) -> bool {
    let (c, s, a) = (outer.centre_f64(), outer.size_f64(), outer.angles_f64()[0].to_radians());
    let ic = inner.centre.map(Milli::to_f64);
    let is = inner.size.map(Milli::to_f64);
    let ia = inner.angles[0].to_f64().to_radians();
    let slack = 1.0 / MILLI_PER_STUD;
    let corners = [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)].map(|(su, sv)| {
        let (u, v) = (su * is[0] / 2.0, sv * is[1] / 2.0);
        (ic[0] + u * ia.cos() - v * ia.sin(), ic[1] + u * ia.sin() + v * ia.cos())
    });
    let plan = corners.iter().all(|(x, y)| {
        let (dx, dy) = (x - c[0], y - c[1]);
        let (u, v) = (dx * a.cos() + dy * a.sin(), -dx * a.sin() + dy * a.cos());
        u.abs() <= s[0] / 2.0 + slack && v.abs() <= s[1] / 2.0 + slack
    });
    plan && c[2] - s[2] / 2.0 <= ic[2] - is[2] / 2.0 + slack && ic[2] + is[2] / 2.0 <= c[2] + s[2] / 2.0 + slack
}

/// Whether two rows differ by at most a rounded input's move ([`ROUNDING_STEPS`]) and agree on the rest.
pub fn rounded(a: &OracleRow, b: &OracleRow) -> bool {
    let near = |x: &[Milli; 3], y: &[Milli; 3], steps: i64| (0..3).all(|i| (x[i].0 - y[i].0).abs() <= steps);
    a.shape == b.shape
        && a.finish == b.finish
        && a.flags == b.flags
        && near(&a.centre, &b.centre, ROUNDING_STEPS)
        && near(&a.size, &b.size, 2 * ROUNDING_STEPS)
        && near(&a.angles, &b.angles, ROUNDING_STEPS)
}

/// What a role's comparison found.
#[derive(Debug, Default)]
pub struct Classes {
    pub same: usize,
    pub rounded: usize,
    pub hidden: usize,
    pub unexplained: Vec<String>,
}

/// The role's keys, rows and signs on the page against the build's, each difference classed (module doc).
pub fn check(page: &ElementRows, role: &str, built: &ElementRows) -> Classes {
    let (p, b) = (keyed(page, role), keyed(built, role));
    let others: Vec<&Part> = page
        .parts
        .iter()
        .filter(|q| page.meta[q.meta as usize - 1].component != role)
        .collect();
    let mut keys: Vec<&OracleKey> = p.rows.keys().chain(b.rows.keys()).collect();
    keys.sort();
    keys.dedup();
    let mut out = Classes::default();
    for k in keys {
        let pr = p.rows.get(k).map_or(&[][..], Vec::as_slice);
        let br = b.rows.get(k).map_or(&[][..], Vec::as_slice);
        let d = compare(pr, br);
        println!(
            "{role} {}/{}: page {}, built {}, same {}",
            k.placement,
            k.family,
            pr.len(),
            br.len(),
            d.same
        );
        out.same += d.same;
        let mut extra = d.extra.clone();
        for m in &d.missing {
            match extra.iter().position(|e| rounded(m, e)) {
                Some(i) => {
                    extra.remove(i);
                    out.rounded += 1;
                }
                None => out
                    .unexplained
                    .push(format!("{role} {}/{} missing {m:?}", k.placement, k.family)),
            }
        }
        for e in extra {
            if others.iter().any(|q| within(&e, q)) {
                out.hidden += 1;
            } else {
                out.unexplained
                    .push(format!("{role} {}/{} extra {e:?}", k.placement, k.family));
            }
        }
    }
    if p.signs != b.signs {
        out.unexplained.push(format!("{role}: signs differ"));
    }
    println!(
        "{role}: same {}, rounded {}, hidden across elements {}, unexplained {}",
        out.same,
        out.rounded,
        out.hidden,
        out.unexplained.len()
    );
    out
}

pub fn assert_explained(all: &[Classes]) {
    let bad: Vec<&String> = all.iter().flat_map(|c| &c.unexplained).collect();
    assert!(
        bad.is_empty(),
        "{} unexplained:\n{}",
        bad.len(),
        bad.iter().take(20).map(|s| s.as_str()).collect::<Vec<_>>().join("\n")
    );
}
