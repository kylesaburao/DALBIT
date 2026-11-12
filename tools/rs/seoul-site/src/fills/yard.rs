//! `site.yard.main` (layer 3, package S6): the loading yard's pour panels, markings, bays, bollards and guard booth
//! (`yard`, `booth`; `seoul_landscape.py:710`). A bollard or lamp within its reach of an owner's outline or a site block
//! (the SiteView's `blocks` and `owners()`, the outlines the keep-outs carry) isn't placed: the Python's plan rule
//! (`dist_pt_poly`), never a test against placed rows.

pub mod booth;

use geom::Vec2;
use geom::pymath::degrees;
use graph::{BuildInputs, Node, NodeId, SourceId};
use poly::Rect;
use seoul_core::finishes::{FinishSet, Swatches};
use seoul_core::sources::kit_number_from;
use seoul_core::{ElementId, ElementOut};

use crate::consts::base::kit_reads::COPLANAR_SET_PATH;
use crate::consts::base::layer::{L_BAY, L_MARK};
use crate::consts::base::{D_BAY, D_BAY_D, D_BAYS, D_BOOTH, D_FRAME, D_MARK, D_MARK_IN, D_TILE_T, D_YARD_PANEL};
use crate::consts::landscape::YARD_PLACEMENT;
use crate::error::SiteError;
use crate::facts::{FillFacts, Surface};
use crate::fills::out::{Course, Out, finish_keys};
use crate::fills::path::Paving;
use crate::fills::walk::towers_of;
use crate::names::ids;
use crate::names::kinds::{Layer, YARD};
use crate::names::rows::finish::{F_BRASS, F_BRONZE, F_DARK, F_GLASS, F_MARK, F_YARD, F_YARD_BED, LOCKED_NO_SHADOW};
use crate::names::rows::{family, role};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::pieces::ground::keep_of;
use crate::pieces::kinds::{BOLLARD, LAMP};
use crate::primaries::view::SiteView;

/// The finishes the yard and its booth write (the booth's sign colour among them).
pub const FINISHES: [&str; 7] = [F_YARD_BED, F_YARD, F_MARK, F_DARK, F_BRONZE, F_GLASS, F_BRASS];

/// A yaw-0 rect.
fn rect(x: f64, y: f64, hu: f64, hv: f64) -> Rect {
    Rect::new(Vec2::new(x, y), hu, hv, 0.0)
}

/// The yard into `o`: Concrete pour panels on a Charcoal bed, white lines round its edge and the truck bays along its
/// north edge, bollards along that edge either side of the bays, lamps at its corners (each piece kept off `keep`) and
/// the guard booth in its south-west corner.
pub fn yard(o: &mut Out, pv: &Paving, v: &SiteView, keep: &[&[Vec2]]) -> Result<(), SiteError> {
    let meta = o.house_meta(role::YARD, YARD_PLACEMENT)?;
    let [x0, y0, x1, y1] = v.yard();
    let (tt, j, fam) = (D_TILE_T, pv.joint, family::YARD);
    let bed = rect((x0 + x1) / 2.0, (y0 + y1) / 2.0, (x1 - x0) / 2.0, (y1 - y0) / 2.0);
    o.part(&bed, &Course::new(pv.road_z, -tt, F_YARD_BED, fam, meta).base())?;
    let (nx, ny) = (((x1 - x0) / D_YARD_PANEL).ceil(), ((y1 - y0) / D_YARD_PANEL).ceil());
    let (pw, ph) = ((x1 - x0) / nx, (y1 - y0) / ny);
    let panel = Course::new(-tt, 0.0, F_YARD, fam, meta).surface(Surface::Pave);
    for i in 0..nx as usize {
        for k in 0..ny as usize {
            let (fi, fk) = (i as f64, k as f64);
            let r = rect(
                x0 + (fi + 0.5) * pw,
                y0 + (fk + 0.5) * ph,
                (pw - j) / 2.0,
                (ph - j) / 2.0,
            );
            o.part(&r, &panel)?;
        }
    }
    let (m, k) = (D_MARK, D_MARK_IN);
    let (xa, ya, xb, yb) = (x0 + k, y0 + k, x1 - k, y1 - k);
    let (xm, ym, hx, hy) = ((xa + xb) / 2.0, (ya + yb) / 2.0, (xb - xa) / 2.0, (yb - ya) / 2.0);
    let mark = Course::new(0.0, pv.layer(L_MARK), F_MARK, fam, meta).flags(LOCKED_NO_SHADOW);
    for r in [
        rect(xm, ya, hx + m / 2.0, m / 2.0),
        rect(xm, yb, hx + m / 2.0, m / 2.0),
        rect(xa, ym, m / 2.0, hy - m / 2.0),
        rect(xb, ym, m / 2.0, hy - m / 2.0),
    ] {
        o.part(&r, &mark)?;
    }
    let xm = (x0 + x1) / 2.0;
    let bay = Course::new(0.0, pv.layer(L_BAY), F_MARK, fam, meta).flags(LOCKED_NO_SHADOW);
    for i in 0..=D_BAYS as usize {
        let x = xm + (i as f64 - D_BAYS / 2.0) * D_BAY;
        o.part(&rect(x, yb - m / 2.0 - D_BAY_D / 2.0, m / 2.0, D_BAY_D / 2.0), &bay)?;
    }
    let clear = D_BAY * D_BAYS / 2.0 + pv.grid;
    let bollard = v.facts.district.street.bollard_r + D_FRAME;
    for x in poly::spans::frange(x0 + pv.grid, x1 - pv.grid, pv.grid) {
        if (x - xm).abs() > clear {
            o.put(BOLLARD, [x, y1 - k / 2.0, 0.0], 0.0, 0, bollard, keep)?;
        }
    }
    for (x, y) in [(x0 + k, y0 + k), (x1 - k, y0 + k), (x0 + k, y1 - k), (x1 - k, y1 - k)] {
        let yaw = degrees(((y0 + y1) / 2.0 - y).atan2(xm - x));
        o.put(LAMP, [x, y, 0.0], yaw, 0, D_FRAME, keep)?;
    }
    let [bw, bd, _, _] = D_BOOTH;
    booth::booth(o, x0 + k + m + bw / 2.0, y0 + k + m + bd / 2.0)
}

/// The yard from the Site's view, `set` Kit's `COPLANAR_SET`.
pub fn yard_out(
    v: &SiteView,
    key: &str,
    set: f64,
    swatches: &impl Swatches,
) -> Result<ElementOut<FillFacts>, SiteError> {
    let owners = v.owners();
    let mut o = Out::new(ElementId::of(ids::SECTION, YARD, key)?);
    yard(&mut o, &Paving::new(&v.facts.district, set), v, &keep_of(v, &owners))?;
    o.finish(FillFacts::default(), swatches, &v.facts.district)
}

/// `seoul.site.yard.<key>` (`key` `names::ids::MAIN`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(YARD, key)
}

/// The build: the Site's view, Kit's `COPLANAR_SET` and the declared finishes' swatches, then [`yard_out`].
pub fn build(
    inputs: &BuildInputs,
    towers: &[seoul_core::facts::tower_key::TowerKey],
    key: &str,
) -> BuildResult<FillFacts> {
    let v = SiteView::from_inputs(inputs, Layer::Fill, towers)?;
    let set = kit_number_from(inputs, &COPLANAR_SET_PATH)?;
    let swatches = FinishSet::from_inputs(inputs, &finish_keys(&FINISHES)?)?;
    Ok(yard_out(&v, key, set, &swatches)?)
}

/// `seoul.site.yard.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill)
        .nodes(reads)?
        .nodes(extra)?
        .sources(consts)
        .finishes(&finish_keys(&FINISHES)?)?;
    let (owned, towers) = (key.to_owned(), towers_of(reads));
    element_node(ctx, YARD, key, inputs, move |i| build(i, &towers, &owned))
}
