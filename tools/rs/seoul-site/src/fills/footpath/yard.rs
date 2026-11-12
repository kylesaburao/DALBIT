//! The yard's link (`yard_link`, `seoul_landscape.py:646`): the path to the east tower's south walk at the x nearest the
//! yard's middle where its pad lies on that walk (`lower_spans`): north from the yard's north edge where that x lies
//! along it, else (the walk east of it) east from its east edge along its north edge, then north, a pad at the corner;
//! else a recorded give-up. Its x (`yard_link_x`) is where the service heads' paths meet it: the yard's middle when
//! the link is lost.

use geom::Vec2;
use poly::band::{lower_spans, nearest_in};

use crate::consts::base::{D_PAD, D_PATH};
use crate::consts::landscape::YARD_LINK;
use crate::error::SiteError;
use crate::facts::{Lost, PathLine};
use crate::fills::footpath::{Ground, tower_link};
use crate::fills::out::Out;
use crate::fills::path::class;
use crate::fills::walk::walk_prefix;
use crate::primaries::view::poly_center;

/// The yard link's leg east along the yard's north edge: [`YARD_LINK`] and this.
pub const EAST_SUFFIX: &str = "_east";

/// The yard's link, laid on `lane` (the walks' paths): its x and the link it couldn't place.
pub fn yard_link(o: &mut Out, g: &Ground<'_>, lane: &[PathLine]) -> Result<(f64, Option<Lost>), SiteError> {
    let v = g.view;
    let j = g.pv.joint;
    let [yx0, _, yx1, yy1] = v.yard();
    let middle = (yx0 + yx1) / 2.0;
    let (mut fi, mut best) = (None, f64::NEG_INFINITY);
    for (i, f) in v.foundations.iter().enumerate() {
        let x = poly_center(f).x;
        if fi.is_none() || x > best {
            (fi, best) = (Some(i), x);
        }
    }
    let fi = fi.ok_or_else(|| SiteError::Name("no footprints".to_owned()))?;
    let needle = v.foundations[fi].as_slice();
    let prefix = walk_prefix(fi);
    let segs: Vec<(Vec2, Vec2)> = lane
        .iter()
        .filter(|p| p.name.starts_with(&prefix))
        .map(|p| (p.a, p.b))
        .collect();
    let x = nearest_in(&lower_spans(needle, &segs, j), middle, D_PATH / 2.0 + D_PAD);
    let Some(x) = x.filter(|&x| x >= yx0 + D_PATH / 2.0) else {
        let lost = Lost {
            name: YARD_LINK.to_owned(),
            why: format!("no walk on the east tower's south side east of the yard's west edge x {yx0:.1}"),
        };
        return Ok((middle, Some(lost)));
    };
    if x <= yx1 - D_PATH / 2.0 {
        let lost = tower_link(o, g, YARD_LINK, (x, yy1 + j), needle, false)?;
        return Ok((x, lost));
    }
    let yc = yy1 - D_PATH / 2.0;
    let east = format!("{YARD_LINK}{EAST_SUFFIX}");
    g.path(
        o,
        &east,
        (Vec2::new(yx1 + j, yc), Vec2::new(x + D_PATH / 2.0, yc)),
        D_PATH,
        class::PATH,
    )?;
    g.pad(o, Vec2::new(x, yc), D_PATH + 2.0 * D_PAD, YARD_LINK)?;
    let lost = tower_link(o, g, YARD_LINK, (x, yc), needle, false)?;
    Ok((x, lost))
}
