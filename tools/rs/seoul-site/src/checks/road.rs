//! The service road's checks (`seoul_site.check_road`, `seoul_site.py:307`), on `site.frame.main`:
//! `site.road_leg_setback` and `site.road_west_curb` (L), `site.road_t_room` (C). The road is the held District
//! block's, the setback the district's `SETBACK`.

use poly::locate::{dist_poly_poly, point_segment_distance};

use crate::checks::geo::{footprint_bounds, nearest};
use crate::checks::outcome::SiteOutcome;
use crate::checks::subject::Subject;
use crate::consts::site::BAMBOO_PRISM;
use crate::error::SiteError;

/// `site.road_leg_setback`: each leg's sidewalks' backs keep the setback off the development.
pub fn road_leg_setback(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let road = &v.facts.block.service_road;
    let reach = road.half + road.sidewalk;
    let setback = v.facts.district.setback;
    let mut out = Vec::new();
    for w in road.legs.windows(2) {
        let (a, b) = (w[0], w[1]);
        let (d, what) = nearest(
            v,
            |p| point_segment_distance(p, a, b) - reach,
            |poly| dist_poly_poly(poly, &[a, b]) - reach,
        );
        out.push(s.outcome(
            "road_leg_setback",
            d >= setback,
            &format!(
                "service road leg ({:.1}, {:.1}) to ({:.1}, {:.1}): its sidewalks' backs {d:.1} from the development \
                 ({what}), at least the setback {setback}",
                a.x, a.y, b.x, b.y
            ),
        )?);
    }
    Ok(out)
}

/// `site.road_west_curb`: the road's west curb keeps the setback east of the Bamboo Prism's slot.
pub fn road_west_curb(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let road = &v.facts.block.service_road;
    let setback = v.facts.district.setback;
    let first = road
        .legs
        .first()
        .ok_or_else(|| SiteError::Name("the service road has no legs".to_owned()))?;
    let gap = first.x - road.half - v.facts.archive.prism_slot[2];
    Ok(vec![s.outcome(
        "road_west_curb",
        gap >= setback,
        &format!("service road's west curb {gap:.1} east of the {BAMBOO_PRISM} slot (setback {setback})"),
    )?])
}

/// `site.road_t_room`: room for the south leg between the prism's slot and the south tower, each less the setback,
/// the half width and the sidewalk.
pub fn road_t_room(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let road = &v.facts.block.service_road;
    let south = footprint_bounds(v, v.sides.south)?;
    let reach = v.facts.district.setback + road.half + road.sidewalk;
    let room = (south[0] - reach) - (v.facts.archive.prism_slot[2] + reach);
    let name = v.sides.south.key();
    let short = if room >= 0.0 {
        String::new()
    } else {
        format!(": negative, so no south leg fits there ({name} or the road must move)")
    };
    Ok(vec![s.outcome(
        "road_t_room",
        room >= 0.0,
        &format!(
            "the T's room between the {BAMBOO_PRISM} slot and {name}'s footprint (west edge x {:.1}), each less the \
             setback, the half width and the sidewalk: {room:.1}{short}",
            south[0]
        ),
    )?])
}
