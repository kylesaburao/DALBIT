//! `site.frames.main` (layer 3, package S6): the dark-stone kerbs round the ramp's trench, Below's openings and the
//! heads, in kerb lengths cut clear where an owner crosses, and the ramp's guard rail (`frames`, `kerb_lengths`,
//! `rail`).

pub mod kerb;
pub mod rail;

use geom::Vec2;
use geom::pymath::dist;
use graph::{BuildInputs, Node, NodeId, SourceId};
use poly::convex::overlap;
use poly::fit::clip_all;
use seoul_core::finishes::{FinishSet, Swatches};
use seoul_core::sources::kit_number_from;
use seoul_core::{ElementId, ElementOut};

use crate::consts::base::kit_reads::COPLANAR_SET_PATH;
use crate::consts::base::layer::L_FRAME;
use crate::consts::base::{D_FRAME, D_KERB_STEP};
use crate::consts::geom::MIN_PIECE;
use crate::consts::landscape::{RAMP_NAME, RAMP_SIDES, SHAFT_SIDES, SITE_PLACEMENT};
use crate::error::SiteError;
use crate::facts::{FillFacts, KerbFrame, PlanRect, Surface};
use crate::fills::frames::kerb::{kerb_lengths, rect_of, strip};
use crate::fills::out::{Course, Out, finish_keys, rect_tuple};
use crate::fills::path::Paving;
use crate::fills::walk::towers_of;
use crate::names::ids::{self, HEADS};
use crate::names::kinds::{FRAMES, Layer};
use crate::names::rows::finish::{F_BRASS, F_BRONZE, F_DARK, S5};
use crate::names::rows::{family, role};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::view::{SiteView, grow_rect, rect_poly};

/// The finishes the kerbs and the rail write.
pub const FINISHES: [&str; 3] = [F_DARK, F_BRASS, F_BRONZE];

/// One kerb job: the owner it frames, its box, the sides kerbed and whether a rail runs along them.
struct Job {
    name: String,
    rect: PlanRect,
    sides: Vec<u8>,
    railed: bool,
}

/// The jobs in the Python's order: the ramp's trench (its long sides and north end, railed), each of Below's openings
/// on the site with no head, each head.
fn jobs(v: &SiteView) -> Vec<Job> {
    let mut out = vec![Job {
        name: format!("{S5}{RAMP_NAME}"),
        rect: v.ramp,
        sides: RAMP_SIDES.to_vec(),
        railed: true,
    }];
    for (b, n) in &v.shafts {
        if !HEADS.iter().any(|h| h.name == *n) {
            out.push(Job {
                name: format!("{S5}{n}"),
                rect: *b,
                sides: SHAFT_SIDES.to_vec(),
                railed: false,
            });
        }
    }
    for h in &v.heads {
        out.push(Job {
            name: h.opening_name.name.to_owned(),
            rect: h.rect,
            sides: h.walls.clone(),
            railed: false,
        });
    }
    out
}

/// The kerbs into `o`, each strip whole where no owner crosses it, else in `kerb_step` lengths each cut clear
/// (`clip_all` by a joint, against the owners and, for a head, the ramp's kerb); a length over the drum isn't laid, but
/// its rail is. Returns the strips laid.
pub fn frames(o: &mut Out, pv: &Paving, v: &SiteView) -> Result<Vec<KerbFrame>, SiteError> {
    let owners = v.owners();
    let meta = o.house_meta(role::KERB, SITE_PLACEMENT)?;
    let (f, g) = (D_FRAME, v.joint);
    let ramp_kerb = rect_poly(&grow_rect(&v.ramp, f));
    let kerb = Course::new(-pv.tile_t, pv.layer(L_FRAME), F_DARK, family::KERBS, meta)
        .surface(Surface::Over)
        .base();
    let mut laid = Vec::new();
    for job in jobs(v) {
        let mut keep_off: Vec<&[Vec2]> = owners.iter().map(|w| w.poly.as_slice()).collect();
        if !job.name.starts_with(S5) {
            keep_off.push(&ramp_kerb);
        }
        for &side in &job.sides {
            let s = strip(job.rect, side, f, g);
            let whole = rect_of(s);
            let pieces: Vec<Option<poly::Rect>> = if !keep_off.iter().any(|p| overlap(&whole.corners(), p, g)) {
                vec![Some(whole)]
            } else {
                kerb_lengths(s, D_KERB_STEP)
                    .iter()
                    .map(|q| clip_all(q, &keep_off, g, MIN_PIECE))
                    .collect()
            };
            for r in pieces.iter().flatten() {
                if dist(r.centre, v.root) < v.drum_r + r.hu.max(r.hv) {
                    continue;
                }
                o.part(r, &kerb)?;
                laid.push(KerbFrame {
                    owner: job.name.clone(),
                    side,
                    rect: rect_tuple(r),
                });
            }
            if job.railed {
                for r in pieces.iter().flatten() {
                    rail::rail(o, pv, r, side, meta)?;
                }
            }
        }
    }
    Ok(laid)
}

/// The kerbs from the Site's view, `set` Kit's `COPLANAR_SET`: their strips in the facts' `frames`.
pub fn frames_out(
    v: &SiteView,
    key: &str,
    set: f64,
    swatches: &impl Swatches,
) -> Result<ElementOut<FillFacts>, SiteError> {
    let mut o = Out::new(ElementId::of(ids::SECTION, FRAMES, key)?);
    let laid = frames(&mut o, &Paving::new(&v.facts.district, set), v)?;
    o.finish(
        FillFacts {
            frames: laid,
            ..FillFacts::default()
        },
        swatches,
        &v.facts.district,
    )
}

/// `seoul.site.frames.<key>` (`key` `names::ids::MAIN`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(FRAMES, key)
}

/// The build: the Site's view, Kit's `COPLANAR_SET` and the declared finishes' swatches, then [`frames_out`].
pub fn build(
    inputs: &BuildInputs,
    towers: &[seoul_core::facts::tower_key::TowerKey],
    key: &str,
) -> BuildResult<FillFacts> {
    let v = SiteView::from_inputs(inputs, Layer::Fill, towers)?;
    let set = kit_number_from(inputs, &COPLANAR_SET_PATH)?;
    let swatches = FinishSet::from_inputs(inputs, &finish_keys(&FINISHES)?)?;
    Ok(frames_out(&v, key, set, &swatches)?)
}

/// `seoul.site.frames.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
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
    element_node(ctx, FRAMES, key, inputs, move |i| build(i, &towers, &owned))
}
