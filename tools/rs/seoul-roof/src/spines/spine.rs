//! One spine as an element (`roof.spine.<T>`, `_write_spine`): its layout from its curve, its rows bay by bay (the
//! spring end's plate and heel, then each bay's layers, its diagonal and, at its inner end, the vertical and the bolt
//! caps), the `structure` keep-outs of those rows and the facts its checks and the fills read.

use geom::Vec2;
use graph::NodeId;
use seoul_core::consts::roof_dims::RoofDims;
use seoul_core::facts::SpineCurve;
use serde::{Deserialize, Serialize};

use crate::element::ElementOut;
use crate::names::keepout::structure_keep_outs;
use crate::names::rows::component::{SPINE_BOLT_CAP, SPINE_DIAGONAL, SPINE_VERTICAL};
use crate::names::rows::{spine_id, spine_model};
use crate::spines::consts::{END_BAY, SPINE_MODEL_BAYS, SpineRules};
use crate::spines::error::Result;
use crate::spines::layout::{Spine, layout};
use crate::spines::pieces::{Stuff, bay_pieces, end_pieces};
use crate::spines::solids::piece_solids;
use crate::spines::web::{bolt_points, diagonal_solids, nodes, vertical_solids, work_points};
use crate::spines::write::{Out, PieceRows};

/// What a spine exports: its layout, its web's work points, the bays too short for a diagonal (`spine-web-short`)
/// and the rows each piece wrote.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct SpineFacts {
    /// The layout.
    pub layout: Spine,
    /// The web's work points, one a panel point.
    pub work_points: Vec<Vec2>,
    /// The bays whose diagonal wasn't written, too short between its cuts.
    pub short_bays: Vec<u32>,
    /// The rows by piece, in write order.
    pub pieces: Vec<PieceRows>,
}

/// The spine of `curve` (module doc), its element `id`.
pub fn spine(id: &NodeId, curve: &SpineCurve, root: Vec2, rules: &SpineRules) -> Result<ElementOut<SpineFacts>> {
    let sp = layout(curve, root, RoofDims::SPINE_CLAD, rules)?;
    let points = work_points(&sp, rules)?;
    let ns = nodes(&sp);
    let mut o = Out::new(id)?;
    let first = o.model(&spine_model(sp.tower, 1))?;
    let end_source = spine_id(sp.tower, END_BAY);
    for pc in end_pieces(&sp) {
        for sol in piece_solids(&sp, &pc, rules.coplanar_tol) {
            o.solid((END_BAY, pc.component), &end_source, &sol, pc.stuff, &first)?;
        }
    }
    let mut short_bays = Vec::new();
    for (k, bay) in sp.bays.iter().enumerate() {
        let chunk = u32::try_from(k / SPINE_MODEL_BAYS + 1).unwrap_or(u32::MAX);
        let model = o.model(&spine_model(sp.tower, chunk))?;
        let src = spine_id(sp.tower, bay.index);
        for pc in bay_pieces(&sp, bay) {
            for sol in piece_solids(&sp, &pc, rules.coplanar_tol) {
                o.solid((bay.index, pc.component), &src, &sol, pc.stuff, &model)?;
            }
        }
        match diagonal_solids(&sp, bay, &points, &ns, rules) {
            Some(sols) => {
                for sol in sols {
                    o.solid((bay.index, SPINE_DIAGONAL), &src, &sol, Stuff::Steel, &model)?;
                }
            }
            None => short_bays.push(bay.index),
        }
        if let (true, Some(next)) = (bay.inner_b, sp.bays.get(k + 1)) {
            for sol in vertical_solids(&sp, bay.tb, rules) {
                o.solid((bay.index, SPINE_VERTICAL), &src, &sol, Stuff::Steel, &model)?;
            }
            for (base, out) in bolt_points(&sp, bay.tb, (bay, next)) {
                let size = (RoofDims::BOLT_CAP_D, RoofDims::BOLT_CAP_H);
                o.cap((bay.index, SPINE_BOLT_CAP), &src, base, out, size, Stuff::Brass, &model)?;
            }
        }
    }
    let (rows, pieces) = o.finish();
    let keep_outs = structure_keep_outs(id, &rows)?;
    Ok(ElementOut {
        rows,
        keep_outs,
        facts: SpineFacts {
            layout: sp,
            work_points: points,
            short_bays,
            pieces,
        },
        layout: (),
    })
}
