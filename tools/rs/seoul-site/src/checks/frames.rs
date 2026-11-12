//! `site.kerbs` (`check_frames`, `seoul_landscape_checks.py:289`; C, on `site.frames.main`): the ramp's trench kerbed on
//! both long sides and its north end, each of Below's openings without a head kerbed all round, each head on its
//! walled sides; a wanted side whose kerb would lie inside another owner or the ramp's kerb isn't wanted.

use std::collections::BTreeSet;

use geom::Vec2;
use poly::locate::in_poly;

use crate::checks::outcome::{SiteOutcome, listed};
use crate::checks::subject::Subject;
use crate::consts::base::D_FRAME;
use crate::consts::landscape::{RAMP_NAME, RAMP_SIDES, SHAFT_SIDES};
use crate::error::SiteError;
use crate::facts::PlanRect;
use crate::names::ids::HEADS;
use crate::names::rows::finish::S5;
use crate::primaries::view::{grow_rect, rect_poly};

/// `site.kerbs`.
pub fn kerbs(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let ramp = format!("{S5}{RAMP_NAME}");
    let mut boxes: Vec<(String, PlanRect)> = vec![(ramp.clone(), v.ramp)];
    let mut want: Vec<(String, u8)> = RAMP_SIDES.iter().map(|&side| (ramp.clone(), side)).collect();
    for (b, n) in &v.shafts {
        let name = format!("{S5}{n}");
        boxes.push((name.clone(), *b));
        if !HEADS.iter().any(|h| h.name == *n) {
            want.extend(SHAFT_SIDES.iter().map(|&side| (name.clone(), side)));
        }
    }
    for h in &v.heads {
        let name = h.opening_name.name.to_owned();
        boxes.push((name.clone(), h.rect));
        want.extend(h.walls.iter().map(|&side| (name.clone(), side)));
    }
    let have: BTreeSet<(&str, u8)> = s
        .own()?
        .facts
        .frames
        .iter()
        .map(|f| (f.owner.as_str(), f.side))
        .collect();
    let mut owners: Vec<Vec<Vec2>> = v.owners().into_iter().map(|o| o.poly).collect();
    owners.push(rect_poly(&grow_rect(&v.ramp, D_FRAME)));
    let inside = |name: &str, side: u8| -> bool {
        let Some((_, [x0, y0, x1, y1])) = boxes.iter().rev().find(|(n, _)| n == name) else {
            return false;
        };
        let f = D_FRAME / 2.0;
        let p = match side {
            0 => Vec2::new(x0 - f, (y0 + y1) / 2.0),
            1 => Vec2::new((x0 + x1) / 2.0, y0 - f),
            2 => Vec2::new(x1 + f, (y0 + y1) / 2.0),
            _ => Vec2::new((x0 + x1) / 2.0, y1 + f),
        };
        owners.iter().any(|q| in_poly(p, q))
    };
    let absent: Vec<&(String, u8)> = want
        .iter()
        .filter(|(n, side)| !have.contains(&(n.as_str(), *side)))
        .collect();
    let inner: Vec<&(String, u8)> = absent.iter().copied().filter(|(n, side)| inside(n, *side)).collect();
    let missed: Vec<&(String, u8)> = absent.iter().copied().filter(|w| !inner.contains(w)).collect();
    let named = if missed.is_empty() {
        String::new()
    } else {
        format!("; missing {}", listed(&missed))
    };
    Ok(vec![s.outcome(
        "kerbs",
        missed.is_empty(),
        &format!(
            "kerbs round the ramp's trench, Below's {} openings and the {} heads ({} sides; {} more lie inside another \
             owner: {}){named}",
            v.shafts.len() - v.heads.len(),
            v.heads.len(),
            want.len() - inner.len(),
            inner.len(),
            listed(&inner)
        ),
    )?])
}
