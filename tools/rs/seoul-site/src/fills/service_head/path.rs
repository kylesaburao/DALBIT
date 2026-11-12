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

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]
    use super::*;
    use crate::consts::base::{D_FRAME, D_TILE_T};
    use crate::facts::FillFacts;
    use crate::names::ids::SECTION;
    use crate::names::kinds::SERVICE_HEAD;
    use seoul_core::ElementId;

    #[test]
    fn a_path_toward_the_plaza_ends_at_its_edge() {
        let root = Vec2::ZERO;
        let a = Vec2::new(0.0, -400.0);
        let end = to_plaza(root, 0.1, a, Vec2::new(0.0, 0.0));
        assert!((end.y - -(D_PLAZA_R + 0.1)).abs() < 0.2);
        let away = Vec2::new(0.0, -500.0);
        assert_eq!(to_plaza(root, 0.1, a, away), away);
    }

    #[test]
    fn a_path_across_an_owner_is_cut_back_or_lost() {
        let pv = Paving {
            joint: 0.1,
            grid: 8.0,
            band: 1.0,
            band_every: 2,
            road_z: -3.0,
            set: 0.05,
            tile_t: D_TILE_T,
            frame: D_FRAME,
            min_piece: MIN_PIECE,
        };
        let block = [
            Vec2::new(30.0, -20.0),
            Vec2::new(40.0, -20.0),
            Vec2::new(40.0, 20.0),
            Vec2::new(30.0, 20.0),
        ];
        let owners: [&[Vec2]; 1] = [&block];
        let c = Clear {
            pv: &pv,
            blocks: &[],
            owners: &owners,
        };
        let mut o = Out::new(ElementId::of(SECTION, SERVICE_HEAD, "ne_stair").unwrap());
        let mut lost = Vec::new();
        let r = clear_path(&mut o, &c, "x path", (Vec2::ZERO, Vec2::new(35.0, 0.0)), &mut lost).unwrap();
        assert!(r.is_some_and(|r| r.hu < 17.5));
        assert_eq!(lost.len(), 1);
        let inside = (Vec2::new(35.0, -15.0), Vec2::new(35.0, 15.0));
        assert!(clear_path(&mut o, &c, "y path", inside, &mut lost).unwrap().is_none());
        assert_eq!(lost.len(), 2);
        assert_eq!(
            o.finish(
                FillFacts::default(),
                &crate::fills::out::swatches(),
                &crate::fills::out::district()
            )
            .unwrap()
            .facts
            .paths
            .len(),
            1
        );
    }
}
