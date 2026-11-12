//! `site.forecourt.<n>` (layer 3, package S5): a boulevard walk's strip from where the district's walk ends short of a
//! tower's corner (the frame's `forecourt`) to the entry plaza, paved as a primary route at z 0 like the walk it carries
//! on, a joint off the district's walk end and roadway and off the entry plaza (`forecourt`, `seoul_landscape.py:568`);
//! nothing when the walk runs to the paving's end.

use geom::Vec2;
use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::ElementId;
use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishSet;
use seoul_core::sources::kit_number_from;

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::fills::out::{Out, finish_keys};
use crate::fills::path::{PathSpec, Paving, class, path};
use crate::fills::walk::towers_of;
use crate::names::ids;
use crate::names::kinds::{FORECOURT, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::view::SiteView;

/// A strip's path name: this and its number (`forecourt1`, `forecourt2`).
pub const NAME: &str = "forecourt";

/// The finishes the strips lay (`fills::path`'s).
pub const FINISHES: [&str; 4] = crate::fills::path::FINISHES;

/// `seoul.site.forecourt.<key>` (`key` `names::ids::forecourt_key`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(FORECOURT, key)
}

/// Strip `n` (1 the south walk's, 2 the north's), when the frame gives it (`forecourt`'s body for one strip).
pub fn forecourt(o: &mut Out, view: &SiteView, pv: &Paving, n: u32) -> Result<(), SiteError> {
    let k = usize::try_from(n.saturating_sub(1)).map_err(|e| SiteError::Name(e.to_string()))?;
    let Some(&Some([x0, y0, x1, y1])) = view.frame().forecourt.get(k) else {
        return Ok(());
    };
    let j = pv.joint;
    let (ya, yb) = if k == 0 { (y0, y1 - j / 2.0) } else { (y0 + j / 2.0, y1) };
    let ym = (ya + yb) / 2.0;
    let name = format!("{NAME}{n}");
    let blocks: Vec<&[Vec2]> = view.blocks.iter().map(Vec::as_slice).collect();
    let spec = PathSpec::new(
        &name,
        Vec2::new(x0 + j / 2.0, ym),
        Vec2::new(x1 - j / 2.0, ym),
        yb - ya,
        class::PRIMARY,
    );
    path(o, pv, &blocks, &spec)?;
    Ok(())
}

/// The build of strip `n`.
pub fn build(i: &BuildInputs, towers: &[TowerKey], n: u32) -> BuildResult<FillFacts> {
    let view = SiteView::from_inputs(i, Layer::Fill, towers)?;
    let pv = Paving::new(&view.facts.district, kit_number_from(i, &COPLANAR_SET_PATH)?);
    let mut o = Out::new(ElementId::of(ids::SECTION, FORECOURT, &ids::forecourt_key(n)).map_err(SiteError::from)?);
    forecourt(&mut o, &view, &pv, n)?;
    let swatches = FinishSet::from_inputs(i, &finish_keys(&FINISHES)?)?;
    Ok(o.finish(FillFacts::default(), &swatches, &view.facts.district)?)
}

/// `seoul.site.forecourt.<key>`: the primaries (`fills::primaries`), `extra`, then `consts` (Kit's `COPLANAR_SET`
/// among them).
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let n: u32 = key
        .parse()
        .map_err(|_| SiteError::Name(format!("no forecourt keyed {key}")))?;
    let towers = towers_of(reads);
    let inputs = Inputs::new(Layer::Fill)
        .nodes(reads)?
        .nodes(extra)?
        .sources(consts)
        .finishes(&finish_keys(&FINISHES)?)?;
    element_node(ctx, FORECOURT, key, inputs, move |i| build(i, &towers, n))
}
