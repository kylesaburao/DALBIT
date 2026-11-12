//! A court's benches and planters ([`furnish`]): in each part, on each side of the door's aisle, a band's width of
//! paving between the aisle and the court's edge; a planter at the band's end away from the walk and a bench at its
//! end by the walk, each in the band's middle and as far in from the part's end as from the band's sides, its length
//! along the axis and its front to the aisle. A piece within its reach (its half length and a joint) of an owner's
//! outline or a block isn't placed ([`Out::put`]); a band too narrow for a planter, or a part too short for its pieces,
//! gets none, a recorded give-up ([`Lost`]).

use geom::Vec2;
use geom::pymath::degrees;

use crate::consts::court::{COURT_SEED, COURT_SEED_STRIDE};
use crate::error::SiteError;
use crate::facts::{Lost, StreetDims};
use crate::fills::entrance_court::axis::{Court, CourtPart};
use crate::fills::out::Out;
use crate::pieces::kinds::{BENCH, PLANTER};

/// What a court is furnished with: the StreetKit's dimensions, the joint, the outlines the pieces keep off, the court's
/// name (for its give-ups) and its tower's index (its planters' seeds).
#[derive(Clone, Copy, Debug)]
pub struct Furnish<'a> {
    /// The StreetKit dimensions.
    pub street: &'a StreetDims,
    /// `JOINT`.
    pub joint: f64,
    /// The owners' outlines and the blocks (`pieces::ground::keep_of`).
    pub keep: &'a [&'a [Vec2]],
    /// The court's name.
    pub name: &'a str,
    /// Its tower's index in `TOWER_NAMES` order.
    pub tower: usize,
}

/// One piece's place: `(s, t)` and the way it faces.
fn place(court: &Court, s: f64, t: f64) -> ([f64; 3], f64) {
    let p = court.axis.world(s, t);
    let front = court.axis.e * -s.signum();
    ([p.x, p.y, 0.0], degrees(front.y.atan2(front.x)))
}

/// The court's pieces into `o` (module doc), and its give-ups.
pub fn furnish(o: &mut Out, court: &Court, f: &Furnish<'_>) -> Result<Vec<Lost>, SiteError> {
    let st = f.street;
    let mut lost = Vec::new();
    let tower = u64::try_from(f.tower).map_err(|e| SiteError::Name(e.to_string()))?;
    let mut seed = COURT_SEED + tower * COURT_SEED_STRIDE;
    for (k, part) in court.parts.iter().enumerate() {
        for edge in [court.span.1, court.span.0] {
            let band = edge.abs() - court.aisle;
            let s = edge.signum() * (court.aisle + band / 2.0);
            let inset = band / 2.0;
            let what = format!("{} part {} side {s:+.1}", f.name, k + 1);
            if band < st.planter_w + 2.0 * f.joint {
                lost.push(Lost {
                    name: what,
                    why: format!("its band {band:.1} is narrower than a planter and two joints"),
                });
                continue;
            }
            let (walk_end, far_end, d) = ends(part);
            if part.len() < 2.0 * inset + st.planter_l + st.bench_l + f.joint {
                lost.push(Lost {
                    name: what,
                    why: format!("the part's length {:.1} won't take a planter and a bench", part.len()),
                });
                continue;
            }
            let (at, yaw) = place(court, s, far_end - d * (inset + st.planter_l / 2.0));
            o.put(PLANTER, at, yaw, seed, st.planter_l / 2.0 + f.joint, f.keep)?;
            seed += 1;
            let (at, yaw) = place(court, s, walk_end + d * (inset + st.bench_l / 2.0));
            o.put(BENCH, at, yaw, 0, st.bench_l / 2.0 + f.joint, f.keep)?;
        }
    }
    Ok(lost)
}

/// A part's walk end, its far end and the way from the first to the second along `t` (1 or -1).
fn ends(part: &CourtPart) -> (f64, f64, f64) {
    if part.walk_at_t1 {
        (part.t1, part.t0, -1.0)
    } else {
        (part.t0, part.t1, 1.0)
    }
}
