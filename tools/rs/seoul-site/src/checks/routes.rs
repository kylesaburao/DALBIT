//! The routes' and recorded give-ups' checks (`seoul_landscape_checks.run`, `check_routes`, `check_widths`,
//! `check_links`, `check_promenade`, `seoul_landscape_checks.py:33` to `:319`), each on the element that produced what
//! it reads (C): `site.exit_route_plaza` and `site.exit_route_tower` on each exit (over every placer's overlay tops,
//! as the Python's `Index` of `Out.surfaces`); `site.path_widths` on each path fill; `site.links_built` on each
//! footpath group; `site.heads_on_site` on each head; `site.heads_door_face` and `site.north_promenade` on the frame.

use geom::Vec2;
use poly::locate::dist_poly_poly;
use poly::spans::frange;

use crate::checks::outcome::{SiteOutcome, listed};
use crate::checks::subject::Subject;
use crate::consts::base::{D_PATH, D_PLAZA_R, D_PRIMARY};
use crate::consts::checks::{ROUTE_START, ROUTE_STEP};
use crate::error::SiteError;
use crate::facts::Surface;
use crate::fills::exit::exit_of;
use crate::fills::path::class;
use crate::names::ids::HEADS;
use crate::primaries::view::SiteView;

/// Exit `key`'s paving check: across the plaza to its edge, or up to the tower's face it lands on (`tower` says
/// which check asks); no outcome from the other.
fn exit_route(s: &Subject, id: &str, tower: bool) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let e = exit_of(v, s.element.key())?;
    let land = v.frame().exit_lands.iter().find(|(r, _, _)| *r == e.route_id);
    if land.is_some() != tower {
        return Ok(Vec::new());
    }
    let reach = land.map_or(D_PLAZA_R, |l| l.2) - v.joint;
    let over = s.tops(|t| t == Surface::Over)?;
    let mut ok = true;
    for r in frange(v.drum_r + ROUTE_START, reach, ROUTE_STEP) {
        ok &= over.covered(v.at(e.angle, r), 0.0)?;
    }
    let msg = match land {
        Some((_, t, r)) => format!(
            "{} paved from its threshold up to {}'s face (r {r:.1}), {:.1} wide; INFO: it lands on the tower, its \
             lobby's entrance",
            e.route_id,
            t.key(),
            e.width
        ),
        None => format!(
            "{} paved from its threshold across the plaza to its edge (r {D_PLAZA_R}), {:.1} wide",
            e.route_id, e.width
        ),
    };
    Ok(vec![s.outcome(id, ok, &msg)?])
}

/// `site.exit_route_plaza`: an exit that lands on no tower is paved across the plaza.
pub fn exit_route_plaza(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    exit_route(s, "exit_route_plaza", false)
}

/// `site.exit_route_tower`: an exit that lands on a tower is paved up to its face.
pub fn exit_route_tower(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    exit_route(s, "exit_route_tower", true)
}

/// `site.path_widths`: the element's primary routes and other paths are at least their class's width.
pub fn path_widths(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let paths = &s.own()?.facts.paths;
    let mut bad = Vec::new();
    for p in paths {
        let least = match p.class.as_str() {
            c if c == class::PRIMARY => D_PRIMARY,
            c if c == class::PATH => D_PATH,
            c => return Err(SiteError::Name(format!("path {} has no width class {c}", p.name))),
        };
        if p.width < least {
            bad.push((p.name.clone(), p.width));
        }
    }
    let n1 = paths.iter().filter(|p| p.class == class::PRIMARY).count();
    let named = if bad.is_empty() {
        String::new()
    } else {
        format!(": {}", listed(&bad))
    };
    Ok(vec![s.outcome(
        "path_widths",
        bad.is_empty(),
        &format!(
            "primary routes at least {D_PRIMARY} wide ({n1} runs), other paths at least {D_PATH} ({} runs){named}",
            paths.len() - n1
        ),
    )?])
}

/// `site.links_built`: every link the footpath group lays to a tower's walk is built (none recorded lost).
pub fn links_built(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let lost: Vec<String> = s
        .own()?
        .facts
        .lost
        .iter()
        .map(|l| format!("{}: {}", l.name, l.why))
        .collect();
    let named = if lost.is_empty() {
        String::new()
    } else {
        format!("; not built: {}", listed(&lost))
    };
    Ok(vec![s.outcome(
        "links_built",
        lost.is_empty(),
        &format!(
            "every link to a tower's walk is built (off the boulevard's links, the north promenade and the yard){named}"
        ),
    )?])
}

/// `site.heads_on_site`: the head's opening lies on the site outside the other owners; a lost head is an INFO note,
/// as the Python's line (`seoul_landscape_checks.py:33`).
pub fn heads_on_site(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let key = s.element.key();
    let name = HEADS.iter().find(|h| h.key == key).map_or(key, |h| h.name);
    let built = v.heads.iter().any(|h| h.opening_name.key == key);
    let note = if built {
        String::new()
    } else {
        format!("; INFO: {name} lies inside a tower's footprint or off the site, so its head isn't built")
    };
    Ok(vec![s.outcome(
        "heads_on_site",
        true,
        &format!("every service head's opening lies on the site, outside the other owners{note}"),
    )?])
}

/// `site.heads_door_face`: every head's door opens on a face clear of the other owners (`HeadFit::door`).
pub fn heads_door_face(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let lost: Vec<&str> = s
        .view
        .frame()
        .heads
        .iter()
        .filter(|h| h.door.is_none())
        .map(|h| h.key.as_str())
        .collect();
    let named = if lost.is_empty() {
        String::new()
    } else {
        format!("; no door: {}", listed(&lost))
    };
    Ok(vec![s.outcome(
        "heads_door_face",
        lost.is_empty(),
        &format!(
            "every service head's door opens on a face clear of the other owners (Below's face, or the walled face \
             nearest the yard){named}"
        ),
    )?])
}

/// The north promenade's least distance to the north tower's footprint, each part (`Site.sky_clear`,
/// `seoul_landscape_base.py:246`).
#[must_use]
pub fn sky_clear(v: &SiteView, parts: &[Vec<Vec2>]) -> f64 {
    let f = v.frame();
    let line = [
        Vec2::new(f.north_run[0], f.north_walk),
        Vec2::new(f.north_run[1], f.north_walk),
    ];
    parts
        .iter()
        .map(|p| dist_poly_poly(p, &line))
        .fold(f64::INFINITY, f64::min)
}

/// `site.north_promenade`: the north promenade's line keeps the setback off the north tower's footprint.
pub fn north_promenade(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let setback = v.facts.district.setback;
    let clear = sky_clear(v, crate::checks::geo::parts_of(v, v.sides.north)?);
    Ok(vec![s.outcome(
        "north_promenade",
        clear >= setback,
        &format!(
            "the north promenade at y {:.1}: {clear:.1} off the north tower ({})'s footprint (at least the setback \
             {setback})",
            v.frame().north_walk,
            v.sides.north.key()
        ),
    )?])
}
