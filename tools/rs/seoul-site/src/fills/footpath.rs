//! `site.footpath.<path>` (layer 3, package S5): a footpath group of `footpaths` (`seoul_landscape.py:581`), each laid in
//! the Python's call order within the group:
//!
//! - `south`: the plaza south to the service road's walk ([`south`], on [`axis_x`]);
//! - `north`: the plaza north to the promenade, the promenade, its pads and its links down to the north and east
//!   towers' walks ([`north::north`]);
//! - `link1`, `link2`: each boulevard walk's leg and primary link to the plaza on its line ([`links`]: `link_line`'s
//!   exact rule), on to that side's tower's walk, or from the forecourt where no link fits;
//! - `yard`: the yard to the east tower's south walk ([`yard::yard_link`], which sets `yard_link_x`), reading the walks.
//!
//! A link that can't be placed is a recorded give-up ([`Lost`]). [`tower_link`], [`axis_x`] and [`plaza_reach`] are
//! the groups' shared rules. The walk's width is the caller's (`D["walk"]` in Stage A).

pub mod links;
pub mod north;
pub mod yard;

use geom::Vec2;
use geom::pymath::degrees;
use graph::{BuildInputs, Node, NodeId, SourceId};
use poly::band::{band_overlap_xrange, edge_hit};
use seoul_core::ElementId;
use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishSet;
use seoul_core::sources::kit_number_from;

use crate::consts::base::{D_PAD, D_PATH, D_PLAZA_R, D_PRIMARY, D_WALK};
use crate::error::SiteError;
use crate::facts::{FillFacts, Lost};
use crate::fills::out::{Out, finish_keys};
use crate::fills::path::{PathSpec, Paving, class, pad, path};
use crate::fills::walk::towers_of;
use crate::names::ids::{self, FOOTPATHS, YARD_PATH};
use crate::names::kinds::{FOOTPATH, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::view::{SiteView, poly_center};

/// The south primary's name and group key.
pub const SOUTH: &str = FOOTPATHS[0];
/// The north group's key.
pub const NORTH: &str = FOOTPATHS[1];

/// The finishes the groups lay (`fills::path`'s).
pub const FINISHES: [&str; 4] = crate::fills::path::FINISHES;

/// `seoul.site.footpath.<key>` (`key` one of `names::ids::FOOTPATHS`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(FOOTPATH, key)
}

/// What a group lays with: the view, the paving, the blocks its paths are cut round and the walk's width.
pub struct Ground<'a> {
    /// The view.
    pub view: &'a SiteView,
    /// The paving.
    pub pv: &'a Paving,
    /// The site's blocks (`Site.blocks`).
    pub blocks: Vec<&'a [Vec2]>,
    /// The walk's width round each tower.
    pub walk_w: f64,
}

impl<'a> Ground<'a> {
    /// The ground of `view`, with walks `walk_w` wide.
    #[must_use]
    pub fn new(view: &'a SiteView, pv: &'a Paving, walk_w: f64) -> Self {
        Self {
            view,
            pv,
            blocks: view.blocks.iter().map(Vec::as_slice).collect(),
            walk_w,
        }
    }

    /// A path from `a` to `b`, `width` wide, of `class`, flush.
    pub fn path(
        &self,
        o: &mut Out,
        name: &str,
        ab: (Vec2, Vec2),
        width: f64,
        cls: &'static str,
    ) -> Result<(), SiteError> {
        path(o, self.pv, &self.blocks, &PathSpec::new(name, ab.0, ab.1, width, cls))?;
        Ok(())
    }

    /// A square junction pad `side` wide at `at`, yaw 0.
    pub fn pad(&self, o: &mut Out, at: Vec2, side: f64, name: &str) -> Result<(), SiteError> {
        pad(o, self.pv, at, (side, side), 0.0, name)?;
        Ok(())
    }
}

/// A path north or south along `x` from `y_from` to the middle of the tower's walk on that side (`upper`: its upper
/// side), under a pad turned to the walk, as long as the crossing and across the walk only (`tower_link`,
/// `seoul_landscape.py:332`); a recorded give-up when the line misses the foundation.
pub fn tower_link(
    o: &mut Out,
    g: &Ground<'_>,
    name: &str,
    line: (f64, f64),
    found: &[Vec2],
    upper: bool,
) -> Result<Option<Lost>, SiteError> {
    let (x, y_from) = line;
    let Some((ye, e)) = edge_hit(found, x, upper) else {
        return Ok(Some(Lost {
            name: name.to_owned(),
            why: format!("its line x {x:.1} misses its foundation"),
        }));
    };
    let mut nrm = if (e.y > 0.0) != upper {
        Vec2::new(e.y, -e.x)
    } else {
        Vec2::new(-e.y, e.x)
    };
    if (nrm.y > 0.0) != upper {
        nrm = -nrm;
    }
    let (w, j) = (g.walk_w, g.pv.joint);
    let cosphi = nrm.y.abs();
    let ty = ye + (w / 2.0 + j) / cosphi * if upper { 1.0 } else { -1.0 };
    g.path(o, name, (Vec2::new(x, y_from), Vec2::new(x, ty)), D_PATH, class::PATH)?;
    let along = D_PATH / cosphi + w * (1.0 - cosphi * cosphi).max(0.0).sqrt() / cosphi + 2.0 * D_PAD;
    pad(o, g.pv, Vec2::new(x, ty), (along, w), degrees(e.y.atan2(e.x)), name)?;
    Ok(None)
}

/// Where a primary path north or south from the plaza between `y0` and `y1` runs: on the axis, or, where a tower's
/// footprint and its walk stand in the way, beside the walk with a joint on the side away from the tower's centre
/// (`axis_x`, `seoul_landscape.py:669`).
#[must_use]
pub fn axis_x(g: &Ground<'_>, y0: f64, y1: f64) -> f64 {
    let half = D_PRIMARY / 2.0;
    let clear = g.walk_w + 2.0 * g.pv.joint;
    let cx = g.view.root.x;
    let mut x = cx;
    for poly in &g.view.foundations {
        let Some((s0, s1)) = band_overlap_xrange(poly, y0, y1) else {
            continue;
        };
        if !(s0 - clear - half < x && x < s1 + clear + half) {
            continue;
        }
        x = if poly_center(poly).x < cx {
            s1 + clear + half
        } else {
            s0 - clear - half
        };
    }
    x
}

/// How far north or south of the root a primary path along `x` starts: where both its edges are past the plaza's edge
/// and a joint (`plaza_reach`).
#[must_use]
pub fn plaza_reach(g: &Ground<'_>, x: f64) -> f64 {
    let r = D_PLAZA_R + g.pv.joint;
    let near = ((x - g.view.root.x).abs() - D_PRIMARY / 2.0).max(0.0);
    (r * r - near * near).max(0.0).sqrt()
}

/// The south primary: the plaza south to the service road's walk (`footpaths`' first path).
pub fn south(o: &mut Out, g: &Ground<'_>) -> Result<(), SiteError> {
    let v = g.view;
    let low = v
        .facts
        .block
        .service_road
        .legs
        .iter()
        .map(|p| p.y)
        .reduce(f64::min)
        .ok_or_else(|| SiteError::Name("the service road has no legs".to_owned()))?;
    let south_walk = low + v.frame().reach;
    let x = axis_x(g, south_walk, v.root.y);
    let ab = (
        Vec2::new(x, v.root.y - plaza_reach(g, x)),
        Vec2::new(x, south_walk + g.pv.joint),
    );
    g.path(o, SOUTH, ab, D_PRIMARY, class::PRIMARY)
}

/// The build of group `key`: `walks` are the walks' outputs (read by `yard`).
pub fn build(i: &BuildInputs, towers: &[TowerKey], key: &str, walks: &[NodeId]) -> BuildResult<FillFacts> {
    let view = SiteView::from_inputs(i, Layer::Fill, towers)?;
    let pv = Paving::new(&view.facts.district, kit_number_from(i, &COPLANAR_SET_PATH)?);
    let g = Ground::new(&view, &pv, D_WALK);
    let mut o = Out::new(ElementId::of(ids::SECTION, FOOTPATH, key).map_err(SiteError::from)?);
    let mut facts = FillFacts::default();
    match key {
        SOUTH => south(&mut o, &g)?,
        NORTH => facts.lost.extend(north::north(&mut o, &g)?),
        YARD_PATH => {
            let mut lane = Vec::new();
            for id in walks {
                let out: crate::ElementOut<FillFacts> = i.get(&ids::link(Layer::Fill, id)?)?;
                lane.extend(out.facts.paths);
            }
            let (x, lost) = yard::yard_link(&mut o, &g, &lane)?;
            facts.yard_link_x = Some(x);
            facts.lost.extend(lost);
        }
        _ => {
            let k = links::LINKS
                .iter()
                .position(|&l| l == key)
                .ok_or_else(|| SiteError::Name(format!("no footpath group {key}")))?;
            facts.lost.extend(links::link(&mut o, &g, k)?);
        }
    }
    let swatches = FinishSet::from_inputs(i, &finish_keys(&FINISHES)?)?;
    Ok(o.finish(facts, &swatches, &view.facts.district)?)
}

/// `seoul.site.footpath.<key>`: the primaries (`fills::primaries`), `extra` (the walks, for `yard`), then `consts`
/// (Kit's `COPLANAR_SET` among them).
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let towers = towers_of(reads);
    let (k, walks) = (key.to_owned(), extra.to_vec());
    let inputs = Inputs::new(Layer::Fill)
        .nodes(reads)?
        .nodes(extra)?
        .sources(consts)
        .finishes(&finish_keys(&FINISHES)?)?;
    element_node(ctx, FOOTPATH, key, inputs, move |i| build(i, &towers, &k, &walks))
}
