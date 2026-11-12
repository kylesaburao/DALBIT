//! The owners' and bounds' checks on each placer's own rows and pieces (`check_owners`, `check_bounds`,
//! `seoul_landscape_checks.py:50`, `:82`; L): `site.no_overlap_owners`, `site.piece_reach` and `site.within_bounds`;
//! and the footings' clearance over the whole section, `site.over_footings` (W). A part is its plan outline, the
//! convex hull of its corners (`rd.corners`), tested against each owner's raw outline at grade (`Site.owners`).

use geom::pymath::radians;
use geom::lattice::MILLI;
use geom::{Vec2, Vec3};
use seoul_core::rows::Part;
use poly::convex::{convex_hull, overlap};
use poly::locate::dist_pt_poly;
use seoul_core::rows::geometry::corners;

use crate::checks::geo::HALF_STEP;
use crate::checks::outcome::{SiteOutcome, listed};
use crate::checks::subject::Subject;
use crate::consts::checks::{BOUNDS_EPS, OWNER_GROW};
use crate::error::SiteError;
use crate::pieces::kinds::TREE;
use crate::primaries::view::OwnerKind;

/// How far the output lattice's rounding may move a part's corner (the Python checks its parts before the page rounds
/// them, `geom::lattice`): half a step on the centre, half of half a step on each side of its size, and, for each
/// angle off zero, the corner's radius times half a step of a degree. b5's ruling: the check runs on page-precision
/// geometry, so this bound joins the Python's grow; it is derived from the lattice, no new number.
#[must_use]
pub fn lattice_slack(p: &Part, corners: &[Vec3]) -> f64 {
    #[allow(clippy::cast_precision_loss)]
    let half = HALF_STEP / MILLI as f64;
    let c = p.centre_f64();
    let r = corners
        .iter()
        .map(|q| (*q - Vec3::new(c[0], c[1], c[2])).length())
        .fold(0.0, f64::max);
    let turned = p.angles.iter().filter(|(_, (poly, _, _))| poly.iter()|a| a.0 != 0).count();
    #[allow(clippy::cast_precision_loss)]
    let turn = turned as f64 * r * radians(half);
    half + half * HALF_STEP + turn
}

/// Each of the element's parts: its plan outline, its least corner z and its lattice slack ([`lattice_slack`]).
fn outlines(s: &Subject) -> Result<Vec<(Vec<Vec2>, f64, f64)>, SiteError> {
    let mut out = Vec::new();
    for p in &s.own()?.rows.parts {
        let c = corners(p);
        let z0 = c.iter().map(|q| q.z).fold(f64::INFINITY, f64::min);
        let plan: Vec<Vec2> = c.iter().map(|q| Vec2::new(q.x, q.y)).collect();
        out.push((convex_hull(&plan)?, z0, lattice_slack(p, &c)));
    }
    Ok(out)
}|q| q.z).fold(f64::INFINITY, f64::min);
        let plan: Vec<Vec2> = c.iter().map(|q| Vec2::new(q.x, q.y)).collect();
        out.push((convex_hull(&plan)?, z0));
    }
    Ok(out)
}

/// `site.no_overlap_owners`: no part overlaps another owner's outline or the drum; Below's openings meet only the parts
/// at the street (a head's roof, above `L(L_FRAME)`, may span one).
pub fn no_overlap_owners(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let owners = v.owners();
    let top = s.frame_top();
    let mut bad: Vec<(usize, String)> = Vec::new();
    for (i, (poly, z0, slack)) in outlines(s)?.iter().enumerate() {
        let grow = OWNER_GROW - slack;
        for o in &owners {
            let below = matches!(o.kind, OwnerKind::Ramp | OwnerKind::Shaft(_));
            if overlap(poly, &o.poly, grow) && !(below && *z0 > top) {
                bad.push((i + 1, format!("{:?}", o.kind)));
            }
        }
        if poly.iter().any(|p| (*p - v.root).length() < v.drum_r + grow) {
            bad.push((i + 1, "the drum".to_owned()));
        }
    }
    let named = if bad.is_empty() {
        String::new()
    } else {
        format!(": {} parts, {}", bad.len(), listed(&bad))
    };
    Ok(vec![s.outcome(
        "no_overlap_owners",
        bad.is_empty(),
        &format!(
            "no part overlaps another owner's outline (the drum r {:.0}, portal columns, foundations, the district's \
             roads, the Bamboo Prism's slot and setback); edges keep a {} joint{named}",
            v.drum_r, v.joint
        ),
    )?])
}

/// `site.piece_reach`: every piece keeps its reach (a tree its crown, any other the grate's half width) off every
/// owner's outline and the drum.
pub fn piece_reach(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let street = &v.facts.district.street;
    let owners = v.owners();
    let mut near = Vec::new();
    for p in &s.own()?.facts.pieces {
        let at = Vec2::new(p.at[0], p.at[1]);
        let reach = if p.kind == TREE {
            street.tree_crown
        } else {
            street.grate_w / 2.0
        };
        let hit = owners.iter().find(|o| dist_pt_poly(at, &o.poly) < reach);
        if hit.is_some() || (at - v.root).length() < v.drum_r + reach {
            let what = hit.map_or_else(|| "the drum".to_owned(), |o| format!("{:?}", o.kind));
            near.push((p.kind.clone(), at.x.round(), at.y.round(), what));
        }
    }
    let named = if near.is_empty() {
        String::new()
    } else {
        format!(": {}", listed(&near))
    };
    Ok(vec![s.outcome(
        "piece_reach",
        near.is_empty(),
        &format!(
            "every piece keeps its reach (a tree its crown, {}) off every owner's outline{named}",
            street.tree_crown
        ),
    )?])
}

/// `site.within_bounds`: every part's corners and every piece lie on the grounds (`Site.inside`).
pub fn within_bounds(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let bad: Vec<usize> = outlines(s)?
        .iter()
        .enumerate()
        .filter(|(_, (poly, _))| poly.iter().any(|q| !v.inside(*q, -BOUNDS_EPS)))
        .map(|(i, _)| i + 1)
        .collect();
    let pb = s
        .own()?
        .facts
        .pieces
        .iter()
        .filter(|p| !v.inside(Vec2::new(p.at[0], p.at[1]), 0.0))
        .count();
    let [x0, y0, x1, y1] = v.frame().bounds;
    let east = v.frame().east.map_or_else(String::new, |e| {
        format!(
            " and the ground's run east x {:.0}..{:.0}, y {:.0}..{:.0}",
            e[0], e[2], e[1], e[3]
        )
    });
    let named = if bad.is_empty() && pb == 0 {
        String::new()
    } else {
        format!(" (outside: parts {}, pieces {pb})", listed(&bad))
    };
    Ok(vec![s.outcome(
        "within_bounds",
        bad.is_empty() && pb == 0,
        &format!("every part and piece inside the site x {x0:.0}..{x1:.0}, y {y0:.0}..{y1:.0}{east}{named}"),
    )?])
}

/// `site.over_footings`: the site's lowest part stands over the portal footings' tops.
pub fn over_footings(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let low = s
        .lowest()
        .ok_or_else(|| SiteError::Name("the site has no part".to_owned()))?;
    let top = s.view.facts.archive.footing_top;
    Ok(vec![s.outcome(
        "over_footings",
        low > top,
        &format!(
            "the site's lowest part z {low:.2} stands {:.2} over the portal footings' tops (z {top:.2}): the paving \
             passes over them",
            low - top
        ),
    )?])
}
