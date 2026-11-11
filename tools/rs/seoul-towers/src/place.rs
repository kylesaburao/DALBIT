//! A tower placed against the drum on its slid pad (`studio/context/seoul_towerkit_form.py` `clears_line`, `place`,
//! `bearing` and `place_on_pad`; answers 88, 109 and 112), and the archive pad it stands on
//! (`seoul_towers_loft.py` `archive_rings`, `archive_centre`, `archive_pad`). Plan studs; angles plan degrees.

use crate::form_query::Form;
use geom::Vec2;
use geom::pymath::{degrees, dist, hypot, radians};
use seoul_core::consts::stadium::ARRIVAL;
use seoul_core::frames::Frames;
use seoul_core::pyround;

use crate::drum_line::{angle_of, archive_dir, clearance, py_max, wrap};
use crate::error::{Result, TowersError};
use crate::joint_line::JointLine;
use crate::kit_form::{Meets, meeting_outlines};

/// `PLACE_TOL` (`seoul_towerkit_form.py`): studs, the bisection and the pad's fixed point stop this close.
/// Python: `seoul_towerkit_form.py:104`.
pub const PLACE_TOL: f64 = 1e-4;
/// `PLACE_ROUNDS` (`seoul_towerkit_form.py`): `place_on_pad`'s most bearing rounds.
/// Python: `seoul_towerkit_form.py:105`.
pub const PLACE_ROUNDS: usize = 5;
/// `JOINT_LINE_CLEAR` (`seoul_towerkit_form.py`): a collar may touch the joint line, never cross it. It is 0, so
/// `clears_line` is always `clearance(...) > 0` (`seoul_towers_drum_line.clears` is never reached).
/// Python: `seoul_towerkit_form.py:106`.
pub const JOINT_LINE_CLEAR: f64 = 0.0;
/// `ON_AXIS` (`seoul_towers_loft.py`): studs, a pad centre this close to the arrival axis is on it.
/// Python: `seoul_towers_loft.py:161`.
pub const ON_AXIS: f64 = 1e-6;
/// `PAD_SLIDE` (`seoul_towers_loft.py`, answer 112): studs, the front towers slide this far round the drum.
/// Python: `seoul_towers_loft.py:162`.
pub const PAD_SLIDE: f64 = 8.0;
/// `FACADE_DIGITS` (`seoul_towers_values.py`): the generated tables' places, which the archive rings round to.
/// Python: `seoul_towers_values.py:81`.
pub const FACADE_DIGITS: i32 = 3;
/// A bisection's halving.
const HALF: f64 = 2.0;

/// What `place` reads beside the form: the frame, the joint line, `COLLAR_PROUD` and `SET`.
#[derive(Clone, Copy, Debug)]
pub struct PlaceEnv<'a> {
    /// The plan frame (`ctx.root`, `ctx.xy`).
    pub ctx: &'a Frames,
    /// The drum's joint line (`meeting_line(ctx)`'s line).
    pub line: &'a JointLine,
    /// Kit's `SeoulTowerKit.COLLAR_PROUD`.
    pub collar_proud: f64,
    /// `seoul_towers_values.SET` (`2 * Kit.Detail.SEAM_W / 10`).
    pub set: f64,
}

/// `archive_centre(archive_rings(ctx, mass)[:1])`: the base ring's points in plan studs, each rounded to
/// [`FACADE_DIGITS`], then their vertex mean rounded. `base_m` is the loft's first ring (`rings_m[0]`), archive metres.
pub fn archive_centre(ctx: &Frames, base_m: &[[f64; 3]]) -> Result<Vec2> {
    if base_m.is_empty() {
        return Err(TowersError::value(
            "seoul_towers_loft.archive_centre: the base ring has no points",
        ));
    }
    let (mut sx, mut sy) = (0.0, 0.0);
    for p in base_m {
        let q = ctx.xy(p[0], p[1]);
        sx += pyround(q.x, FACADE_DIGITS);
        sy += pyround(q.y, FACADE_DIGITS);
    }
    // a ring's point count is small: the cast is exact
    #[allow(clippy::cast_precision_loss)]
    let n = base_m.len() as f64;
    Ok(Vec2::new(
        pyround(sx / n, FACADE_DIGITS),
        pyround(sy / n, FACADE_DIGITS),
    ))
}

/// `clears_line(poly, line, JOINT_LINE_CLEAR)`: strictly outside the line (a touch is clear, a crossing isn't).
fn clears_line(poly: &[Vec2], line: &[Vec2]) -> bool {
    clearance(poly, line) > JOINT_LINE_CLEAR
}

/// `place(ctx, form, bearing_deg, meets)`: the plan centre putting `form` (built about the origin, already turned)
/// against the joint line on `bearing_deg`: along the bearing outward, the least distance where every meeting outline
/// clears the line, by bisection to [`PLACE_TOL`], unrounded.
pub fn place(env: &PlaceEnv<'_>, form: &Form, bearing_deg: f64, meets: Meets) -> Result<Vec2> {
    let outlines = meeting_outlines(form, meets, env.collar_proud)?;
    let drum = &env.line.points;
    let root = env.ctx.root.plan();
    let (ex, ey) = (radians(bearing_deg).cos(), radians(bearing_deg).sin());
    let clear = |s: f64| {
        let (x, y) = (root.x + s * ex, root.y + s * ey);
        outlines.iter().all(|o| {
            let moved: Vec<Vec2> = o.iter().map(|p| Vec2::new(x + p.x, y + p.y)).collect();
            clears_line(&moved, drum)
        })
    };
    let line_reach = drum.iter().map(|&p| dist(p, root)).fold(f64::NEG_INFINITY, py_max);
    let form_reach = outlines
        .iter()
        .flatten()
        .map(|p| hypot(p.x, p.y))
        .fold(f64::NEG_INFINITY, py_max);
    let mut far = line_reach + form_reach + env.set;
    let mut near = 0.0;
    while far - near > PLACE_TOL {
        let mid = (near + far) / HALF;
        if clear(mid) {
            far = mid;
        } else {
            near = mid;
        }
    }
    Ok(Vec2::new(root.x + far * ex, root.y + far * ey))
}

/// `bearing(ctx, tower_key, radius)`: answer 112's slid pad bearing at `radius`: the archive pad's bearing turned
/// [`PAD_SLIDE`] studs of arc on `radius` away from the arrival axis; the pad's own bearing for a pad on the axis.
pub fn bearing(ctx: &Frames, pad: Vec2, radius: f64) -> Result<f64> {
    if radius <= 0.0 {
        return Err(TowersError::value(format!(
            "seoul_towerkit_form.bearing: radius {radius:?} is not positive"
        )));
    }
    let (px, py) = (pad.x - ctx.root.x, pad.y - ctx.root.y);
    let own = angle_of(ctx, pad);
    let arrival = radians(archive_dir(ctx, ARRIVAL.deg));
    let (ax, ay) = (arrival.cos(), arrival.sin());
    let along = px * ax + py * ay;
    let (ox, oy) = (px - along * ax, py - along * ay);
    if hypot(ox, oy) <= ON_AXIS {
        return Ok(own);
    }
    // an anticlockwise turn's direction at the pad, (-py, px)
    let sign = if -py * ox + px * oy > 0.0 { 1.0 } else { -1.0 };
    Ok(wrap(own + sign * degrees(PAD_SLIDE / radius)))
}

/// `place_on_pad(ctx, tower_key, build_form, meets)`: the tower placed on its slid pad, the slide's arc measured on
/// the placed radius: place on the pad's own bearing, then [`bearing`] at that radius and place again, until the
/// radius moves [`PLACE_TOL`] or less (at most [`PLACE_ROUNDS`] rounds). `build_form(bearing)` is the form about the
/// origin turned for that bearing. Returns (centre, bearing).
pub fn place_on_pad(
    env: &PlaceEnv<'_>,
    pad: Vec2,
    build_form: impl Fn(f64) -> Result<Form>,
    meets: Meets,
) -> Result<(Vec2, f64)> {
    let root = env.ctx.root.plan();
    let mut b = angle_of(env.ctx, pad);
    let mut radius = dist(place(env, &build_form(b)?, b, meets)?, root);
    for _ in 0..PLACE_ROUNDS {
        b = bearing(env.ctx, pad, radius)?;
        let centre = place(env, &build_form(b)?, b, meets)?;
        let moved = (dist(centre, root) - radius).abs();
        radius = dist(centre, root);
        if moved <= PLACE_TOL {
            return Ok((centre, b));
        }
    }
    Err(TowersError::value(format!(
        "seoul_towerkit_form.place_on_pad: the pad at {pad:?}'s radius still moved after {PLACE_ROUNDS} rounds"
    )))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::kit_form::chamfered;
    use seoul_core::facts::form::Block;

    fn frame() -> Frames {
        Frames {
            // the plan helpers read no height
            root: Vec2::new(0.0, 0.0).at_z(0.0),
            m_per_stud: 1.0,
            fall_z: 0.0,
        }
    }

    fn square_form(half: f64) -> Form {
        let sq = chamfered(Vec2::ZERO, 2.0 * half, 2.0 * half, 0.0, 0.0).unwrap();
        Form {
            blocks: vec![Block {
                bottom: sq.clone(),
                top: sq,
                z0: 0.0,
                z1: 1.0,
            }],
        }
    }

    #[test]
    fn a_square_stops_on_the_line() {
        let ctx = frame();
        let line = JointLine {
            points: vec![
                Vec2::new(-10.0, -10.0),
                Vec2::new(10.0, -10.0),
                Vec2::new(10.0, 10.0),
                Vec2::new(-10.0, 10.0),
            ],
        };
        let env = PlaceEnv {
            ctx: &ctx,
            line: &line,
            collar_proud: 1.0,
            set: 0.02,
        };
        let c = place(&env, &square_form(2.0), 0.0, Meets::Collar).unwrap();
        // the collar's half width is 3, so its inner face sits on x = 10 when the centre is at 13
        assert!(c.x > 13.0 && c.x - 13.0 <= PLACE_TOL);
        let c = place(&env, &square_form(2.0), 0.0, Meets::Shaft).unwrap();
        assert!(c.x > 12.0 && c.x - 12.0 <= PLACE_TOL);
    }

    #[test]
    fn the_slide_turns_away_from_the_arrival_axis() {
        let ctx = frame();
        // archive 270 (the arrival) is plan 180: a pad at plan bearing about 117 slides clockwise, away from it
        let pad = Vec2::new(-50.0, 100.0);
        let b = bearing(&ctx, pad, 100.0).unwrap();
        assert_eq!(b, angle_of(&ctx, pad) - degrees(PAD_SLIDE / 100.0));
        let on_axis = Vec2::new(-100.0, 0.0);
        assert_eq!(bearing(&ctx, on_axis, 100.0).unwrap(), angle_of(&ctx, on_axis));
        assert!(bearing(&ctx, pad, 0.0).is_err());
    }

    #[test]
    fn the_archive_centre_rounds_twice() {
        let ctx = Frames {
            // the plan helpers read no height
            root: Vec2::new(1700.0, -200.0).at_z(0.0),
            m_per_stud: 0.3,
            fall_z: 0.0,
        };
        let c = archive_centre(&ctx, &[[0.1, 0.1, 0.0], [0.2, 0.2, 0.0]]).unwrap();
        // python3 -I -c 'r=lambda v: round(v, 3); print(r((r(1700+0.1/0.3)+r(1700+0.2/0.3))/2))' prints 1700.5
        assert_eq!(c.x, 1700.5);
        assert!(archive_centre(&ctx, &[]).is_err());
    }
}
