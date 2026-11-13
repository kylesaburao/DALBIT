//! `site.entrance_court.<T>` (layer 3, Stage B, package S9): the paved court before a tower's street door (b6's plan,
//! `docs/detail-notes/64/rust-facades.md` section 8 item 8), joined to the tower's walk, which the tower's links meet.
//!
//! - **Where.** On the door's axis, out of the tower ([`axis::layout`]): `COURT_W` wide, narrowed where an owner's
//!   outline or a block stands beside it (a joint off), from a joint past the walk's outer edge out `COURT_D`, ended
//!   short of an outline standing in the door's aisle. Where the walk stands off the plinth (the hull reaching past it,
//!   NEEDLE's fin feet), a second part runs from the plinth's face to a joint short of the walk. Neither part lies over
//!   the walk, an owner or a block.
//! - **Paving.** Each part is a primary path along the axis ([`path`]), flush, cut round the site's blocks; where the
//!   walk crosses the court at a slant, the band it crosses is paved to its edge ([`edge`]).
//! - **Pieces.** Benches and planters off the door's aisle ([`furnish`]).
//!
//! Inputs: the primaries (`fills::primaries`), the tower's walk (`site.walk.<T>`, whose paths are its strips), `consts`
//! (Kit's `COPLANAR_SET` among them), then the Towers' facts (`facts.towers`: the street door and the tower's centre).

pub mod axis;
pub mod edge;
pub mod furnish;

use geom::Vec2;
use geom::pymath::hypot;
use graph::{BuildInputs, Node, NodeId, SourceId};
use poly::Rect;
use seoul_core::ElementId;
use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishSet;
use seoul_core::sources::kit_number_from;

use crate::error::SiteError;
use crate::facts::{FillFacts, Lost, PathLine};
use crate::fills::out::{Out, finish_keys};
use crate::fills::path::{PathSpec, Paving, class, path};
use crate::fills::walk::{self, towers_of};
use crate::inputs::towers_facts::{self, Door, DoorKind, TowerFacts};
use crate::names::ids;
use crate::names::kinds::{ENTRANCE_COURT, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::pieces::ground::keep_of;
use crate::primaries::view::SiteView;
use axis::{Against, Court, layout};
use edge::walk_edge;
use furnish::{Furnish, furnish};

/// A court's path name: this, `_` and its tower's key (`court_needle`); the part between the plinth and the walk adds
/// [`INNER`].
pub const NAME: &str = "court";
/// The part between the plinth and the walk: its path name's tail.
pub const INNER: &str = "_inner";
/// The paving where the walk crosses the court at a slant ([`edge`]): its Meta placement's tail.
pub const EDGE: &str = "_edge";

/// The finishes a court lays (`fills::path`'s).
pub const FINISHES: [&str; 4] = crate::fills::path::FINISHES;

/// `seoul.site.entrance_court.<key>` (`key` `names::ids::tower_key`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(ENTRANCE_COURT, key)
}

/// Tower `t`'s court's path name.
#[must_use]
pub fn name(t: TowerKey) -> String {
    format!("{NAME}_{}", ids::tower_key(t))
}

/// A path's strip: the rect its line and width cover.
#[must_use]
pub fn strip(p: &PathLine) -> Vec<Vec2> {
    let (d, ln) = (p.b - p.a, hypot(p.b.x - p.a.x, p.b.y - p.a.y));
    let mid = (p.a + p.b) * 0.5;
    Rect::new(mid, ln / 2.0, p.width / 2.0, geom::pymath::degrees(d.y.atan2(d.x)))
        .corners()
        .to_vec()
}

/// The street door of `facts`' tower (its first, in b6's order).
pub fn street_door(facts: &TowerFacts) -> Result<&Door, SiteError> {
    facts
        .doors_of(DoorKind::Street)
        .next()
        .ok_or_else(|| SiteError::Name(format!("{} has no street door", facts.tower.key())))
}

/// A court as laid: its layout, the pieces paving its walk's edge, and the pieces it couldn't place.
#[derive(Clone, Debug, PartialEq)]
pub struct Laid {
    /// The layout.
    pub court: Court,
    /// The pieces paving the band the walk crosses ([`edge`]).
    pub edge: usize,
    /// The benches and planters it couldn't place.
    pub lost: Vec<Lost>,
}

/// Tower `t`'s court into `o`, against the view's owners and blocks and its walk's `paths`.
pub fn court(
    o: &mut Out,
    view: &SiteView,
    pv: &Paving,
    facts: &TowerFacts,
    walk_paths: &[PathLine],
) -> Result<Laid, SiteError> {
    let t = facts.tower;
    let fi = view
        .towers
        .iter()
        .position(|&k| k == t)
        .ok_or_else(|| SiteError::Name(format!("no footprint of {}", t.key())))?;
    let owners = view.owners();
    let keep = keep_of(view, &owners);
    let strips: Vec<Vec<Vec2>> = walk_paths.iter().map(strip).collect();
    let on = Against {
        own: &view.foundation_parts[fi],
        others: &keep,
        walk: &strips,
    };
    let c = layout(street_door(facts)?, facts.centre, &on, pv.joint, pv.min_piece)?;
    let blocks: Vec<&[Vec2]> = view.blocks.iter().map(Vec::as_slice).collect();
    let mid = (c.span.0 + c.span.1) / 2.0;
    let base = name(t);
    for part in &c.parts {
        let n = if part.walk_at_t1 {
            format!("{base}{INNER}")
        } else {
            base.clone()
        };
        let ab = (c.axis.world(mid, part.t0), c.axis.world(mid, part.t1));
        let spec = PathSpec::new(&n, ab.0, ab.1, c.span.1 - c.span.0, class::PRIMARY);
        path(o, pv, &blocks, &spec)?;
    }
    let edge = walk_edge(o, pv, &c, &strips, &format!("{base}{EDGE}"))?;
    let lost = furnish(
        o,
        &c,
        &Furnish {
            street: &view.facts.district.street,
            joint: pv.joint,
            keep: &keep,
            name: &base,
            tower: fi,
        },
    )?;
    Ok(Laid { court: c, edge, lost })
}

/// The build of tower `t`'s court: `walk_id` is its walk's node.
pub fn build(i: &BuildInputs, towers: &[TowerKey], t: TowerKey, walk_id: &NodeId) -> BuildResult<FillFacts> {
    let view = SiteView::from_inputs(i, Layer::Fill, towers)?;
    let pv = Paving::new(&view.facts.district, kit_number_from(i, &COPLANAR_SET_PATH)?);
    let all = towers_facts::from_inputs(i)?;
    let walk: crate::ElementOut<FillFacts> = i.get(&ids::link(Layer::Fill, walk_id)?)?;
    let mut o = Out::new(ElementId::of(ids::SECTION, ENTRANCE_COURT, ids::tower_key(t)).map_err(SiteError::from)?);
    let laid = court(&mut o, &view, &pv, all.tower(t)?, &walk.facts.paths)?;
    let facts = FillFacts {
        lost: laid.lost,
        ..FillFacts::default()
    };
    let swatches = FinishSet::from_inputs(i, &finish_keys(&FINISHES)?)?;
    Ok(o.finish(facts, &swatches, &view.facts.district)?)
}

/// `seoul.site.entrance_court.<key>`: the primaries (`fills::primaries`), the tower's walk, `consts` (Kit's
/// `COPLANAR_SET` among them), then the Towers' facts.
pub fn node(ctx: &NodeCtx, key: &str, reads: &[NodeId], consts: &[SourceId]) -> Result<Node, SiteError> {
    let t = TowerKey::from_key(key).ok_or_else(|| SiteError::Name(format!("no tower keyed {key}")))?;
    let towers = towers_of(reads);
    let walk_id = walk::id(key)?;
    let inputs = Inputs::new(Layer::Fill)
        .nodes(reads)?
        .node(&walk_id)?
        .sources(consts)
        .sources(&[towers_facts::source_id()?])
        .finishes(&finish_keys(&FINISHES)?)?;
    element_node(ctx, ENTRANCE_COURT, key, inputs, move |i| {
        build(i, &towers, t, &walk_id)
    })
}
