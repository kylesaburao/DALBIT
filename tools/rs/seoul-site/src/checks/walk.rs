//! The walk checks (`check_walk`, `lobby_point`, `seoul_landscape_checks.py:213`, `:265`), over every placer's walkable
//! tops (never the lawn): `site.walk_reach` (W), a `walk_step` flood from the entry plaza to every target, and
//! `site.goods_lift_door_approach` (C, on each approach), a primary route's width paved before the door.

use std::collections::BTreeSet;

use geom::Vec2;
use poly::locate::in_poly;
use poly::spans::frange;

use crate::checks::outcome::{SiteOutcome, listed};
use crate::checks::subject::Subject;
use crate::consts::base::{D_FOOT, D_FRAME, D_HOLE_TOL, D_PRIMARY, D_THRESHOLD, D_WALK_STEP};
use crate::consts::checks::{COVER_STEP, TARGET_PAST};
use crate::consts::landscape::{TOWER_PATH_PREFIX, WALK_WORD};
use crate::error::SiteError;
use crate::facts::Surface;
use crate::names::ids::OPENINGS;
use crate::primaries::frame::doors::{door_point, head_door_point};
use crate::primaries::view::{SiteView, poly_center};

/// A flood cell.
type Cell = (i64, i64);

/// The 4-neighbourhood the flood steps through.
const STEPS: [Cell; 4] = [(1, 0), (-1, 0), (0, 1), (0, -1)];
/// A target is reached when a cell within one step each way of its own is (`(-1, 0, 1)`).
const NEAR: [i64; 3] = [-1, 0, 1];

/// The point on a tower's kerb toward the drum (its lobby's side, `lobby_point`): a kerb's half width out from the
/// faces turned toward the root, nearest the root, at least the foot course and a flood cell out from the drum, on no
/// other owner; the footprint's vertex mean when none is.
fn lobby_point(v: &SiteView, owners: &[Vec<Vec2>], poly: &[Vec2]) -> Vec2 {
    let out = D_FRAME / 2.0;
    let mut best: Option<(f64, Vec2)> = None;
    for (i, &p) in poly.iter().enumerate() {
        let q = poly[(i + 1) % poly.len()];
        let ln = (q - p).length();
        let u = Vec2::new((q.x - p.x) / ln, (q.y - p.y) / ln);
        let n = Vec2::new(u.y, -u.x);
        if n.dot(v.root - p) <= 0.0 {
            continue;
        }
        for t in frange(0.0, ln, D_WALK_STEP) {
            let c = p + u * t + n * out;
            let r = (c - v.root).length();
            if r < v.drum_r + D_FOOT + D_WALK_STEP || owners.iter().any(|o| in_poly(c, o)) {
                continue;
            }
            if best.is_none_or(|(b, _)| r < b) {
                best = Some((r, c));
            }
        }
    }
    best.map_or_else(|| poly_center(poly), |(_, c)| c)
}

/// `site.walk_reach`: walkable over paving from the entry plaza to every target (the exits clear of the towers, each
/// tower walk's middle, each tower's lobby side, the yard, the service heads' doors, Below's doors).
pub fn walk_reach(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let step = D_WALK_STEP;
    let pave = s.tops(|t| t != Surface::Lawn)?;
    let owners: Vec<Vec<Vec2>> = v.owners().into_iter().map(|o| o.poly).collect();
    let [x0, y0, ..] = v.frame().bounds;
    #[allow(clippy::cast_possible_truncation)]
    let cell = |p: Vec2| -> Cell { (((p.x - x0) / step).round() as i64, ((p.y - y0) / step).round() as i64) };
    #[allow(clippy::cast_precision_loss)]
    let at = |c: Cell| Vec2::new(x0 + c.0 as f64 * step, y0 + c.1 as f64 * step);
    let walkable = |c: Cell| -> Result<bool, SiteError> {
        let p = at(c);
        Ok(pave.covered(p, D_HOLE_TOL)? && !owners.iter().any(|o| in_poly(p, o)))
    };
    let grid = v.facts.district.grid;
    let start = cell(Vec2::new(v.facts.block.boulevard_end_x + grid, v.root.y + grid));
    let mut seen = BTreeSet::from([start]);
    let mut todo = vec![start];
    while let Some(c) = todo.pop() {
        for d in STEPS {
            let n = (c.0 + d.0, c.1 + d.1);
            if !seen.contains(&n) && walkable(n)? {
                seen.insert(n);
                todo.push(n);
            }
        }
    }
    let mut targets: Vec<(String, Vec2)> = Vec::new();
    let lands = &v.frame().exit_lands;
    for e in &v.facts.archive.exits {
        if !lands.iter().any(|(r, _, _)| *r == e.route_id) {
            targets.push((e.route_id.clone(), v.at(e.angle, v.drum_r + D_THRESHOLD + TARGET_PAST)));
        }
    }
    let walk = format!("_{WALK_WORD}");
    for p in s.paths() {
        if p.name.starts_with(TOWER_PATH_PREFIX) && p.name.contains(&walk) {
            targets.push((p.name.clone(), Vec2::new((p.a.x + p.b.x) / 2.0, (p.a.y + p.b.y) / 2.0)));
        }
    }
    for (t, poly) in v.towers.iter().zip(&v.foundations) {
        targets.push((format!("{}'s lobby side", t.key()), lobby_point(v, &owners, poly)));
    }
    let yd = v.yard();
    targets.push((
        "the yard".to_owned(),
        Vec2::new((yd[0] + yd[2]) / 2.0, (yd[1] + yd[3]) / 2.0),
    ));
    for h in &v.heads {
        let p = head_door_point(&h.rect, h.door, h.span, D_FRAME / 2.0);
        targets.push((format!("{}'s door", h.opening_name.name), p));
    }
    for (b, name, face) in &v.doors {
        targets.push((format!("{name}'s door"), door_point(b, *face, D_FRAME + D_WALK_STEP)));
    }
    let missed: Vec<&str> = targets
        .iter()
        .filter(|(_, p)| {
            let c = cell(*p);
            !NEAR
                .iter()
                .any(|a| NEAR.iter().any(|b| seen.contains(&(c.0 + a, c.1 + b))))
        })
        .map(|(n, _)| n.as_str())
        .collect();
    let named = if missed.is_empty() {
        String::new()
    } else {
        format!("; missed {}", listed(&missed))
    };
    Ok(vec![s.outcome(
        "walk_reach",
        missed.is_empty(),
        &format!(
            "walkable over paving from the entry plaza to {} of {} targets (the {} exits clear of the towers, each \
             tower walk's middle, each tower's lobby side, the yard, the service heads, the doors of Below's heads){named}",
            targets.len() - missed.len(),
            targets.len(),
            v.facts.archive.exits.len() - lands.len()
        ),
    )?])
}

/// `site.goods_lift_door_approach`: a primary route's width is paved before the approach's door.
pub fn goods_lift_door_approach(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let key = s.element.key();
    let name = OPENINGS.iter().find(|o| o.key == key).map_or(key, |o| o.name);
    let pave = s.tops(|t| t != Surface::Lawn)?;
    let mut out = Vec::new();
    for (b, _, face) in v.doors.iter().filter(|(_, n, _)| *n == name) {
        let w = D_PRIMARY;
        let c = door_point(b, *face, v.joint + w / 2.0);
        let mut bare = Vec::new();
        for a in frange(c.x - w / 2.0, c.x + w / 2.0, COVER_STEP) {
            for y in frange(c.y - w / 2.0, c.y + w / 2.0, COVER_STEP) {
                if !pave.covered(Vec2::new(a, y), D_HOLE_TOL)? {
                    bare.push((a, y));
                }
            }
        }
        let named = if bare.is_empty() {
            String::new()
        } else {
            format!("; bare at {}", listed(&bare))
        };
        out.push(s.outcome(
            "goods_lift_door_approach",
            bare.is_empty(),
            &format!("{name}'s door has a paved approach at least {w} wide on its {face:?} side{named}"),
        )?);
    }
    Ok(out)
}
