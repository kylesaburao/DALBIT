//! The text report: the tolerances, the totals, the main list (each changed element's counts first, then its worst
//! moves, elements by severity), the region groups (each reviewed as one block), then the named cases with their
//! verdicts. Deterministic: elements and changes come in a fixed order and every number prints with fixed decimals.
//!
//! The basis: with the join on, the counts, lists and verdicts are the joined parts' and every count line also gives the
//! raw parts' after `raw`; with it off, the raw parts' alone. Severity: more changes first, then the larger worst move
//! ([`Change::reach`]), then the element id.

use geom::Vec3;

use crate::change::{Change, ChangeKind, Counts};
use crate::diff::{Diff, ElementDiff};
use crate::join::JOIN_GAP;
use crate::{MATCH_RADIUS, MOVE_TOL, SIZE_TOL};

/// The worst moves listed under each element.
pub const WORST_MOVES: usize = 5;
/// The changes listed under each case (the CSV lists every one).
pub const CASE_LISTED: usize = 40;
/// Decimal places of every number in the report and the CSV.
pub(crate) const DECIMALS: usize = 3;

/// A number with [`DECIMALS`] places (never `-0.000`).
pub(crate) fn num(v: f64) -> String {
    let s = format!("{v:.DECIMALS$}");
    if s.starts_with('-') && s[1..].chars().all(|c| c == '0' || c == '.') {
        s[1..].to_owned()
    } else {
        s
    }
}

/// A point as `(x, y, z)`.
pub(crate) fn point(p: Vec3) -> String {
    format!("({}, {}, {})", num(p.x), num(p.y), num(p.z))
}

/// Counts as `added a removed r moved m turned t reflagged f`.
fn counts_line(c: &Counts) -> String {
    format!(
        "added {} removed {} moved {} turned {} reflagged {}",
        c.added, c.removed, c.moved, c.turned, c.reflagged
    )
}

/// The primary counts and, with the join on, the raw ones after `; raw`.
fn both(primary: &Counts, raw: Option<&Counts>) -> String {
    match raw {
        Some(r) => format!("{}; raw {}", counts_line(primary), counts_line(r)),
        None => counts_line(primary),
    }
}

/// The changes of `e` selected by `keep` on the primary basis, and on the raw basis when the join is on.
fn view<'e>(e: &'e ElementDiff, keep: &dyn Fn(&Change) -> bool) -> (Vec<&'e Change>, Option<Vec<&'e Change>>) {
    let primary = e.changes().iter().filter(|c| keep(c)).collect();
    let raw = e.joined.as_ref().map(|_| e.raw.iter().filter(|c| keep(c)).collect());
    (primary, raw)
}

/// One element's block: its count line, then its worst moves.
fn element_block(out: &mut Vec<String>, e: &ElementDiff, keep: &dyn Fn(&Change) -> bool) {
    let (primary, raw) = view(e, keep);
    let mut parts = format!("parts A {} B {}", e.parts[0], e.parts[1]);
    if let Some(j) = e.joined_parts {
        parts.push_str(&format!(" (joined A {} B {})", j[0], j[1]));
    }
    let raw_counts = raw.map(Counts::of);
    out.push(format!(
        "ELEMENT {}: {parts}; {}",
        e.element,
        both(&Counts::of(primary.iter().copied()), raw_counts.as_ref())
    ));
    let mut moves: Vec<&Change> = primary
        .iter()
        .copied()
        .filter(|c| matches!(c.kind, ChangeKind::Moved | ChangeKind::Turned))
        .collect();
    moves.sort_by(|x, y| y.reach().total_cmp(&x.reach()).then(order(x).cmp(&order(y))));
    for c in moves.into_iter().take(WORST_MOVES) {
        out.push(format!("  {}", change_line(c)));
    }
    let mut reflagged: Vec<&Change> = primary
        .iter()
        .copied()
        .filter(|c| c.kind == ChangeKind::Reflagged)
        .collect();
    reflagged.sort_by_key(|c| order(c));
    for c in reflagged {
        out.push(format!("  {}", change_line(c)));
    }
}

/// A change's position in its element (kind, then A's index, then B's).
fn order(c: &Change) -> (ChangeKind, Option<usize>, Option<usize>) {
    (c.kind, c.a.as_ref().map(|p| p.index), c.b.as_ref().map(|p| p.index))
}

/// One change on a line.
fn change_line(c: &Change) -> String {
    let side = |tag: &str, p: &Option<crate::change::PartRef>| {
        p.as_ref()
            .map(|p| format!("{tag} #{} {} size {}", p.index, point(p.centre), point(p.size)))
    };
    let mut line = format!("{} {} {}", c.kind.name(), c.shape.name(), c.finish);
    if matches!(c.kind, ChangeKind::Moved | ChangeKind::Turned) {
        line.push_str(&format!(
            " by {} (solid {}, turn {} deg)",
            num(c.distance),
            num(c.shape_shift),
            num(c.rotation)
        ));
    }
    if let Some([fa, fb]) = &c.flags {
        line.push_str(&format!(" flags \"{fa}\" -> \"{fb}\""));
    }
    for s in [side("A", &c.a), side("B", &c.b)].into_iter().flatten() {
        line.push(' ');
        line.push_str(&s);
    }
    line
}

/// The severity key of an element's selected changes: more first, then the larger worst move, then the id.
fn severity(e: &ElementDiff, keep: &dyn Fn(&Change) -> bool) -> (usize, f64) {
    let (primary, _) = view(e, keep);
    let worst = primary.iter().map(|c| c.reach()).fold(0.0, f64::max);
    (primary.len(), worst)
}

/// The elements with a selected change, by severity.
fn ranked<'d>(diff: &'d Diff, keep: &dyn Fn(&Change) -> bool) -> Vec<&'d ElementDiff> {
    let mut out: Vec<(&ElementDiff, (usize, f64))> = diff
        .elements
        .iter()
        .map(|e| (e, severity(e, keep)))
        .filter(|(_, s)| s.0 > 0)
        .collect();
    out.sort_by(|(x, sx), (y, sy)| {
        sy.0.cmp(&sx.0)
            .then(sy.1.total_cmp(&sx.1))
            .then(x.element.cmp(&y.element))
    });
    out.into_iter().map(|(e, _)| e).collect()
}

/// The primary and raw counts over every element, of the changes `keep` selects.
fn totals(diff: &Diff, keep: &dyn Fn(&Change) -> bool) -> (Counts, Option<Counts>) {
    let mut primary = Counts::default();
    let mut raw: Option<Counts> = diff.options.join.then(Counts::default);
    for e in &diff.elements {
        let (p, r) = view(e, keep);
        primary = primary.plus(Counts::of(p));
        if let (Some(total), Some(r)) = (raw.as_mut(), r) {
            *total = total.plus(Counts::of(r));
        }
    }
    (primary, raw)
}

impl Diff {
    /// The text report (module doc).
    #[must_use]
    pub fn text(&self) -> String {
        let mut out = self.head();
        out.push(format!(
            "MAIN LIST (outside every region group): {} elements changed",
            { ranked(self, &|c: &Change| c.region.is_none()).len() }
        ));
        for e in ranked(self, &|c: &Change| c.region.is_none()) {
            element_block(&mut out, e, &|c: &Change| c.region.is_none());
        }
        out.push("REGION GROUPS".to_owned());
        for (g, group) in self.options.regions.iter().enumerate() {
            let keep = move |c: &Change| c.region == Some(g);
            let (p, r) = totals(self, &keep);
            let changed = ranked(self, &keep);
            out.push(format!(
                "REGION GROUP {}: {} in {} elements",
                group.name,
                both(&p, r.as_ref()),
                changed.len()
            ));
            for e in changed {
                element_block(&mut out, e, &keep);
            }
        }
        out.push("CASES".to_owned());
        for (k, case) in self.options.cases.iter().enumerate() {
            self.case_block(&mut out, k, &case.name, &case.description, case.aabb);
        }
        let mut text = out.join("\n");
        text.push('\n');
        text
    }

    /// The report's head: what was compared, the tolerances, the totals.
    fn head(&self) -> Vec<String> {
        let o = &self.options;
        let mut out = vec![format!("plandiff: B ({}) against A ({})", o.label_b, o.label_a)];
        let join = if o.join {
            format!(
                "join on (JOIN_GAP {}), counts on joined parts, raw beside",
                num(JOIN_GAP)
            )
        } else {
            "join off, counts on raw parts".to_owned()
        };
        out.push(format!(
            "tolerances: MOVE_TOL {} studs (brief 62 item 3), SIZE_TOL {}, MATCH_RADIUS {}; {join}",
            num(MOVE_TOL),
            num(SIZE_TOL),
            num(MATCH_RADIUS)
        ));
        let sum = |f: &dyn Fn(&ElementDiff) -> Option<[usize; 2]>| {
            self.elements
                .iter()
                .filter_map(f)
                .fold([0, 0], |t, p| [t[0] + p[0], t[1] + p[1]])
        };
        let raw = sum(&|e| Some(e.parts));
        let mut parts = format!("TOTAL parts A {} B {}", raw[0], raw[1]);
        if o.join {
            let j = sum(&|e| e.joined_parts);
            parts.push_str(&format!(" (joined A {} B {})", j[0], j[1]));
        }
        let changed = ranked(self, &|_| true).len();
        parts.push_str(&format!("; elements {} changed {changed}", self.elements.len()));
        out.push(parts);
        let (p, r) = totals(self, &|_| true);
        out.push(format!("TOTAL (main list and region groups) {}", both(&p, r.as_ref())));
        let (p, r) = totals(self, &|c: &Change| c.region.is_some());
        out.push(format!("TOTAL in region groups {}", both(&p, r.as_ref())));
        out
    }

    /// One case's block and verdict.
    fn case_block(&self, out: &mut Vec<String>, k: usize, name: &str, description: &str, aabb: geom::Aabb3) {
        let keep = move |c: &Change| c.cases.contains(&k);
        let (p, r) = totals(self, &keep);
        out.push(format!("CASE {name}: {description}"));
        out.push(format!("  box {} to {}", point(aabb.min()), point(aabb.max())));
        out.push(format!("  {}", both(&p, r.as_ref())));
        let listed: Vec<&Change> = self
            .elements
            .iter()
            .flat_map(|e| e.changes())
            .filter(|c| keep(c))
            .collect();
        for c in listed.iter().take(CASE_LISTED) {
            out.push(format!("  {} {}", c.element, change_line(c)));
        }
        if listed.len() > CASE_LISTED {
            out.push(format!(
                "  ... and {} more (the CSV lists every one)",
                listed.len() - CASE_LISTED
            ));
        }
        let verdict = if p.total() == 0 {
            "UNCHANGED".to_owned()
        } else {
            format!("CHANGED ({})", counts_line(&p))
        };
        out.push(format!("VERDICT {name}: {verdict}"));
    }
}
