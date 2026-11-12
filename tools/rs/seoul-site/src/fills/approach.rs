//! `site.approach.<opening>` (layer 3, package S6): the dark-stone landing before a door Below's head opens onto the
//! site, and its path (`approaches`; `seoul_landscape.py:969`). The landing is an overlay `D approach` square from the
//! door's face out, cut clear of the other owners and the ramp's trench. An east or west door whose way out faces the
//! yard's link beside its run gets a path on from its landing to it, under a pad there, as a head's north or south
//! door does (the link's run and x are `site.footpath.yard`'s).

use geom::Vec2;
use graph::{BuildInputs, Node, NodeId, SourceId};
use poly::Rect;
use poly::fit::clip_all;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::{FinishSet, Swatches};
use seoul_core::sources::kit_number_from;
use seoul_core::{ElementId, ElementOut};

use crate::consts::base::kit_reads::COPLANAR_SET_PATH;
use crate::consts::base::layer::L_PAD;
use crate::consts::base::{D_APPROACH, D_PAD, D_PATH};
use crate::consts::geom::MIN_PIECE;
use crate::consts::landscape::{APPROACH_PAD, PATH_SUFFIX, SITE_PLACEMENT, YARD_LINK};
use crate::error::SiteError;
use crate::facts::{Face, FillFacts, PathLine, Surface};
use crate::fills::out::{Course, Out, finish_keys};
use crate::fills::path::{Paving, pad};
use crate::fills::service_head::path::{Clear, clear_path};
use crate::fills::walk::towers_of;
use crate::names::ids::{self, OPENINGS};
use crate::names::kinds::{APPROACH, Layer};
use crate::names::rows::finish::F_DARK;
use crate::names::rows::{family, role};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::frame::doors::door_point;
use crate::primaries::view::SiteView;

/// The finishes the landing and its path write (`fills::path::FINISHES`, the dark stone among them).
pub const FINISHES: [&str; 4] = crate::fills::path::FINISHES;

/// What the landing reads from the yard's link: its paths in lay order and its x.
#[derive(Clone, Copy, Debug)]
pub struct Link<'a> {
    /// The paths `site.footpath.yard` laid.
    pub paths: &'a [PathLine],
    /// `yard_link_x`.
    pub x: Option<f64>,
}

/// The landing before the door of opening `key` from the Site's view, `set` Kit's `COPLANAR_SET`; an error when no
/// landing fits.
pub fn approach_out(
    v: &SiteView,
    key: &str,
    link: &Link<'_>,
    set: f64,
    swatches: &impl Swatches,
) -> Result<ElementOut<FillFacts>, SiteError> {
    let mut o = Out::new(ElementId::of(ids::SECTION, APPROACH, key)?);
    let name = OPENINGS
        .iter()
        .find(|n| n.key == key)
        .map(|n| n.name)
        .ok_or_else(|| SiteError::Name(format!("no opening keyed {key}")))?;
    let mut lost = Vec::new();
    let pv = Paving::new(&v.facts.district, set);
    let meta = o.house_meta(role::APPROACH, SITE_PLACEMENT)?;
    let all = v.owners();
    let owners: Vec<&[Vec2]> = all.iter().map(|w| w.poly.as_slice()).collect();
    let mut keep = owners.clone();
    keep.extend(v.long_blocks.iter().map(Vec::as_slice));
    let a = D_APPROACH;
    for (b, _, face) in v.doors.iter().filter(|(_, n, _)| *n == name) {
        let at = door_point(b, *face, v.joint + a / 2.0);
        let r = clip_all(&Rect::new(at, a / 2.0, a / 2.0, 0.0), &keep, v.joint, MIN_PIECE)
            .ok_or_else(|| SiteError::Name(format!("no room for a landing before {name}'s door")))?;
        let landing = Course::new(-pv.tile_t, pv.layer(L_PAD), F_DARK, family::KERBS, meta)
            .surface(Surface::Over)
            .base();
        o.part(&r, &landing)?;
        let y = r.centre.y;
        let beside = link
            .paths
            .iter()
            .filter(|p| p.name == YARD_LINK)
            .any(|p| p.a.y.min(p.b.y) <= y && y <= p.a.y.max(p.b.y));
        let Some(link_x) = link.x else { continue };
        if !matches!(face, Face::E | Face::W) || !beside {
            continue;
        }
        let out = if *face == Face::E { 1.0 } else { -1.0 };
        let edge = r.centre.x + out * (r.hu + v.joint);
        if (link_x - edge) * out > D_PATH / 2.0 {
            let blocks: Vec<&[Vec2]> = v.blocks.iter().map(Vec::as_slice).collect();
            let c = Clear {
                pv: &pv,
                blocks: &blocks,
                owners: &owners,
            };
            let ends = (Vec2::new(edge, y), Vec2::new(link_x, y));
            if clear_path(&mut o, &c, &format!("{name}{PATH_SUFFIX}"), ends, &mut lost)?.is_some() {
                let s = D_PATH + 2.0 * D_PAD;
                pad(&mut o, &pv, Vec2::new(link_x, y), (s, s), 0.0, APPROACH_PAD)?;
            }
        }
    }
    o.finish(
        FillFacts {
            lost,
            ..FillFacts::default()
        },
        swatches,
        &v.facts.district,
    )
}

/// `seoul.site.approach.<key>` (`key` the key of an opening whose door opens onto the site).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(APPROACH, key)
}

/// The build: the Site's view, `site.footpath.yard`'s paths and x, Kit's `COPLANAR_SET`, then [`approach_out`].
pub fn build(inputs: &BuildInputs, towers: &[TowerKey], key: &str) -> BuildResult<FillFacts> {
    let v = SiteView::from_inputs(inputs, Layer::Fill, towers)?;
    let id = crate::fills::footpath::id(ids::YARD_PATH)?;
    let yard: ElementOut<FillFacts> = inputs.get(&ids::link(Layer::Fill, &id)?)?;
    let link = Link {
        paths: &yard.facts.paths,
        x: yard.facts.yard_link_x,
    };
    let set = kit_number_from(inputs, &COPLANAR_SET_PATH)?;
    let swatches = FinishSet::from_inputs(inputs, &finish_keys(&FINISHES)?)?;
    Ok(approach_out(&v, key, &link, set, &swatches)?)
}

/// `seoul.site.approach.<key>`: the primaries (`fills::primaries`), `extra` (`site.footpath.yard`), then `consts`.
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
    element_node(ctx, APPROACH, key, inputs, move |i| build(i, &towers, &owned))
}
