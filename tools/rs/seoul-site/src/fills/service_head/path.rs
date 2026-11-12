//! A service head's or landing's path (`seoul_landscape.py:796`, `to_plaza`; `:807`, `clear_path`): a path `D path`
//! wide cut back clear of the other owners by a joint, and ended on the ring plaza's paving rather than crossing it.
//! A path cut back, or with nothing a path wide left, is a recorded give-up.

use geom::Vec2;
use geom::pymath::{degrees, dist};
use poly::Rect;
use poly::disc::disc_span;
use poly::fit::clip_all;

use crate::consts::base::{D_PATH, D_PLAZA_R};
use crate::consts::geom::MIN_PIECE;
use crate::error::SiteError;
use crate::facts::Lost;
use crate::fills::out::Out;
use crate::fills::path::{PathSpec, Paving, class, path};

/// `b`, or where a path `D path` wide from `a` toward `b` first meets the ring plaza (its edge and a joint).
#[must_use]
pub fn to_plaza(root: Vec2, joint: f64, a: Vec2, b: Vec2) -> Vec2 {
    let ln = dist(a, b);
    let u = Vec2::new((b.x - a.x) / ln, (b.y - a.y) / ln);
    match disc_span(root, D_PLAZA_R + joint, a, u, -D_PATH / 2.0, D_PATH / 2.0) {
        Some((t0, _)) if 0.0 < t0 && t0 < ln => Vec2::new(a.x + u.x * t0, a.y + u.y * t0),
        _ => b,
    }
}

/// What a clear path reads.
#[derive(Clone, Copy, Debug)]
pub struct Clear<'a> {
    /// The paving.
    pub pv: &'a Paving,
    /// The site's blocks, which the path's pieces are cut round.
    pub blocks: &'a [&'a [Vec2]],
    /// The other owners, which the path is cut back clear of.
    pub owners: &'a [&'a [Vec2]],
}

/// A path named `name` from `a` to `b` into `o`, cut back clear of the owners: its rect, or `None` when nothing a
/// path wide is left. A cut back or a loss is pushed to `lost`.
pub fn clear_path(
    o: &mut Out,
    c: &Clear<'_>,
    name: &str,
    (a, b): (Vec2, Vec2),
    lost: &mut Vec<Lost>,
) -> Result<Option<Rect>, SiteError> {
    let (w, ln, j) = (D_PATH, dist(a, b), c.pv.joint);
    let yaw = degrees((b.y - a.y).atan2(b.x - a.x));
    let whole = Rect::new(Vec2::new((a.x + b.x) / 2.0, (a.y + b.y) / 2.0), ln / 2.0, w / 2.0, yaw);
    let r = match clip_all(&whole, c.owners, j, MIN_PIECE) {
        Some(r) if r.hv >= w / 2.0 - j / 2.0 => r,
        _ => {
            lost.push(Lost {
                name: name.to_owned(),
                why: "another owner's outline lies across it".to_owned(),
            });
            return Ok(None);
        }
    };
    if r.hu < ln / 2.0 - j / 2.0 {
        lost.push(Lost {
            name: name.to_owned(),
            why: format!("cut back {:.2} clear of another owner's outline", ln - 2.0 * r.hu),
        });
    }
    let u = Vec2::new((b.x - a.x) / ln, (b.y - a.y) / ln);
    let (p, q) = (r.centre - u * r.hu, r.centre + u * r.hu);
    path(o, c.pv, c.blocks, &PathSpec::new(name, p, q, w, class::PATH))
}
