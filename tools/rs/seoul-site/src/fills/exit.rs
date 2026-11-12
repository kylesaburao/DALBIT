//! `site.exit.<nnn>` (layer 3, package S5): one exit's paving (`exits`, `seoul_landscape.py:218`): a stone threshold
//! slab at the drum's face with a brass line, its route paved across the plaza to the edge in a dark-stone band (an
//! overlay) with brass edges and a joint every grid step, and two bollards outside the band by the plaza's edge. Every
//! piece is cut clear of the towers' footprints under the kerb along them (S4's `tower_cut`) and clear of the site's
//! blocks under the kerb round them (`fit_all`, `D["frame"]`). A bollard within its reach of an owner or block isn't
//! placed (`put`'s rule).

use geom::Vec2;
use geom::pymath::degrees;
use graph::{BuildInputs, Node, NodeId, SourceId};
use poly::Rect;
use poly::fit::fit_all;
use poly::spans::frange;
use seoul_core::ElementId;
use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishSet;
use seoul_core::sources::kit_number_from;

use crate::consts::base::kit_reads::BRASS_LINE_PATH;
use crate::consts::base::layer::{L_EXIT, L_EXIT_LINE, L_THRESHOLD, L_THRESHOLD_LINE};
use crate::consts::base::{D_BOLLARD_OFF, D_EXIT_BAND_OUT, D_PLAZA_R, D_THRESHOLD};
use crate::error::SiteError;
use crate::facts::{Exit, FillFacts, Surface};
use crate::fills::cut::tower_cut;
use crate::fills::out::{Course, Out, finish_keys};
use crate::fills::path::Paving;
use crate::fills::walk::towers_of;
use crate::names::ids;
use crate::names::kinds::{EXIT, Layer};
use crate::names::rows::finish::{F_BAND, F_BRASS, F_DARK, F_SLAB, LOCKED, LOCKED_NO_SHADOW};
use crate::names::rows::{EXIT_COMPONENT, EXIT_PLACEMENT, PIECE_KINDS, family};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::view::SiteView;

/// The bollard's piece kind (`BOLLARD`, `seoul_landscape_base.py:106`).
pub const BOLLARD: &str = PIECE_KINDS[4];

/// The finishes an exit lays.
pub const FINISHES: [&str; 4] = [F_DARK, F_BRASS, F_BAND, F_SLAB];

/// `seoul.site.exit.<key>` (`key` `names::ids::exit_key`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(EXIT, key)
}

/// The exit whose route's serial is `key` (`operations.exit_route.<key>`).
pub fn exit_of<'a>(view: &'a SiteView, key: &str) -> Result<&'a Exit, SiteError> {
    view.facts
        .archive
        .exits
        .iter()
        .find(|e| e.route_id.rsplit('.').next() == Some(key))
        .ok_or_else(|| SiteError::Name(format!("no exit route {key}")))
}

/// One strip along the exit's bearing (`exits`' `along`): from radius `ra` to `rb`, `off` across its centre line and
/// `hw` either side, in `course`; each piece cut clear of the footprints and the blocks.
struct Along<'a> {
    view: &'a SiteView,
    pv: &'a Paving,
    ang: f64,
    meta: u32,
}

impl Along<'_> {
    fn lay(&self, o: &mut Out, r: (f64, f64), across: (f64, f64), course: Course<'_>) -> Result<(), SiteError> {
        let ((ra, rb), (off, hw)) = (r, across);
        let (nx, ny) = (-self.ang.sin(), self.ang.cos());
        let at = self.view.at(self.ang, (ra + rb) / 2.0);
        let rect = Rect::new(
            Vec2::new(at.x + nx * off, at.y + ny * off),
            (rb - ra) / 2.0,
            hw,
            degrees(self.ang),
        );
        let parts: Vec<&[Vec2]> = self.view.solid_parts.iter().map(Vec::as_slice).collect();
        let blocks: Vec<&[Vec2]> = self.view.blocks.iter().map(Vec::as_slice).collect();
        let cut = tower_cut(Some(&rect), &parts, self.pv.joint);
        let c = Course {
            meta: self.meta,
            base: course.surface.is_some(),
            ..course
        };
        for q in fit_all(&cut, &blocks, self.pv.joint, self.pv.frame, self.pv.min_piece) {
            o.part(&q, &c)?;
        }
        Ok(())
    }
}

/// The exit `exit`'s paving and bollards; `brass_w` is Kit.Detail's `BRASS_LINE` (`exits`' body for one exit).
pub fn exit(o: &mut Out, view: &SiteView, pv: &Paving, exit: &Exit, brass_w: f64) -> Result<(), SiteError> {
    let (j, grid) = (pv.joint, pv.grid);
    let (r0, r1) = (view.drum_r + j, D_PLAZA_R);
    let (th, gw) = (D_THRESHOLD, D_EXIT_BAND_OUT);
    let meta = o.meta(&exit.route_id, &exit.group, EXIT_COMPONENT, EXIT_PLACEMENT)?;
    let ang = exit.angle;
    let half = exit.width / 2.0;
    let yaw = degrees(ang);
    let (nx, ny) = (-ang.sin(), ang.cos());
    let along = Along { view, pv, ang, meta };
    let course = |z0, z1, finish| Course::new(z0, z1, finish, family::EXITS, meta);
    let (l_exit, l_line) = (pv.layer(L_EXIT), pv.layer(L_EXIT_LINE));
    along.lay(
        o,
        (r0, r1),
        (0.0, half),
        course(-pv.tile_t, l_exit, F_DARK).surface(Surface::Over),
    )?;
    let mut owners: Vec<&[Vec2]> = view.blocks.iter().map(Vec::as_slice).collect();
    let owner_polys = view.owners();
    owners.extend(owner_polys.iter().map(|w| w.poly.as_slice()));
    let reach = view.facts.district.street.bollard_r + pv.frame;
    for sg in [-1.0, 1.0] {
        let line = course(l_exit, l_line, F_BRASS).flags(LOCKED_NO_SHADOW);
        along.lay(o, (r0 + th, r1), (sg * (half - brass_w / 2.0), brass_w / 2.0), line)?;
        let b = view.at(ang, r1 - grid / 2.0);
        let bo = sg * (half + D_BOLLARD_OFF);
        o.put(BOLLARD, [b.x + nx * bo, b.y + ny * bo, 0.0], yaw, 0, reach, &owners)?;
    }
    for rr in frange(r0 + th + grid, r1 - grid / 2.0, grid) {
        let band = course(l_exit, l_line, F_BAND).flags(LOCKED_NO_SHADOW);
        along.lay(o, (rr - j, rr + j), (0.0, half - brass_w), band)?;
    }
    let l_th = pv.layer(L_THRESHOLD);
    let slab = course(l_exit, l_th, F_SLAB).flags(LOCKED).surface(Surface::Over);
    along.lay(o, (r0, r0 + th), (0.0, half + gw), slab)?;
    let line = course(l_th, pv.layer(L_THRESHOLD_LINE), F_BRASS).flags(LOCKED_NO_SHADOW);
    along.lay(o, (r0 + th - brass_w, r0 + th), (0.0, half + gw), line)
}

/// The build of exit `key`.
pub fn build(i: &BuildInputs, towers: &[TowerKey], key: &str) -> BuildResult<FillFacts> {
    let view = SiteView::from_inputs(i, Layer::Fill, towers)?;
    let pv = Paving::new(&view.facts.district, kit_number_from(i, &COPLANAR_SET_PATH)?);
    let brass_w = kit_number_from(i, &BRASS_LINE_PATH)?;
    let e = exit_of(&view, key)?;
    let mut o = Out::new(ElementId::of(ids::SECTION, EXIT, key).map_err(SiteError::from)?);
    exit(&mut o, &view, &pv, e, brass_w)?;
    let swatches = FinishSet::from_inputs(i, &finish_keys(&FINISHES)?)?;
    Ok(o.finish(FillFacts::default(), &swatches, &view.facts.district)?)
}

/// `seoul.site.exit.<key>`: the primaries (`fills::primaries`), `extra`, then `consts` (Kit's `COPLANAR_SET` and
/// `BRASS_LINE` among them).
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let towers = towers_of(reads);
    let k = key.to_owned();
    let inputs = Inputs::new(Layer::Fill)
        .nodes(reads)?
        .nodes(extra)?
        .sources(consts)
        .finishes(&finish_keys(&FINISHES)?)?;
    element_node(ctx, EXIT, key, inputs, move |i| build(i, &towers, &k))
}
