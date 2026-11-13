//! The stair's nosings ([`DetailClass::Nosing`]): on each step's front edge, the edge over the next step down (a tread,
//! a landing or the tower's deck board one riser, `K.STAIR_RISER`, or less over a tread, a landing or a foot stone) that
//! no step above sits on, a metal nosing as the park's are (`garden_fit::fittings::NOSING`: its depth along the run and
//! its height), its face the coplanar set proud of the riser and its top the set proud of the step, sunk into the step,
//! in the column rings' metal. It runs along the edge as far as the step below does, the set inside both steps' ends,
//! and stops the set short of every row and guard shoe on the step (a guard's glass, a shoe, the lift's glass), by
//! `strips::cut`.

use super::{Around, Bounds, Ctx, DetailClass, DetailPart, around, axis_of, near, of_solid, solid_of};
use crate::Result;
use crate::game::garden_fit::fittings::NOSING;
use crate::game::hall::keys::{ClassId, Group};
use crate::game::park::solids::Local;
use crate::game::strips::cut;

/// The steps that take a nosing.
const STEPS: [ClassId; 3] = [ClassId::Tread, ClassId::Landing, ClassId::Board];
/// The steps a nosing's step may stand over: the steps and the foot stones.
const UNDER: [ClassId; 4] = [ClassId::Tread, ClassId::Landing, ClassId::Board, ClassId::TowerPad];
/// The table's riser.
const STAIR_RISER: &str = "STAIR_RISER";
/// J's x, up and z axes.
const X: usize = 0;
const UP: usize = 1;
const Z: usize = 2;

/// Every step's nosing (module doc), kept clear of the guard shoes `shoes` too.
pub fn nosings(ctx: &Ctx<'_>, shoes: &[Local]) -> Result<Vec<DetailPart>> {
    let (tol, set) = (ctx.coplanar.tol, ctx.coplanar.set);
    let riser = ctx.t.k(STAIR_RISER)?;
    let finish = ctx.finish(ClassId::ColumnRing)?;
    let [depth, height] = NOSING;
    let tower = |row: usize| ctx.t.pieces[row].key.group() == Some(Group::Tower);
    let steps: Vec<(usize, Bounds)> = ctx
        .built
        .iter()
        .filter(|(row, _)| UNDER.contains(&ctx.t.pieces[*row].class) && tower(*row))
        .map(|(row, l)| (*row, Bounds::of(l)))
        .collect();
    let mut all = around(ctx);
    all.extend(shoes.iter().map(|l| Around::of(None, l, set)));
    let mut out = Vec::new();
    for (row, h) in steps
        .iter()
        .filter(|(row, _)| STEPS.contains(&ctx.t.pieces[*row].class))
    {
        let top = h.hi[UP];
        for axis in [X, Z] {
            let across = X + Z - axis;
            for (edge, out_dir) in [(h.lo[axis], -1.0), (h.hi[axis], 1.0)] {
                // The steps one riser or less down that run on past the edge: the edge is a front over each.
                let below: Vec<&Bounds> = steps
                    .iter()
                    .filter(|(r, s)| {
                        let drop = top - s.hi[UP];
                        let past = if out_dir > 0.0 {
                            s.hi[axis] > edge + tol && s.lo[axis] <= edge + tol
                        } else {
                            s.lo[axis] < edge - tol && s.hi[axis] >= edge - tol
                        };
                        let along = h.hi[across].min(s.hi[across]) - h.lo[across].max(s.lo[across]);
                        r != row && drop > tol && drop <= riser + tol && past && along > tol
                    })
                    .map(|(_, s)| s)
                    .collect();
                // A step whose foot is this one's top and that runs over the edge sits on it: its back, not a front.
                let sat_on = steps.iter().any(|(r, s)| {
                    let along = h.hi[across].min(s.hi[across]) - h.lo[across].max(s.lo[across]);
                    r != row
                        && (s.lo[UP] - top).abs() <= tol
                        && s.lo[axis] < edge - tol
                        && s.hi[axis] > edge + tol
                        && along > tol
                });
                if sat_on {
                    continue;
                }
                for s in below {
                    let mut b = Bounds {
                        lo: [0.0; 3],
                        hi: [0.0; 3],
                    };
                    let (a, c) = (edge + out_dir * set, edge - out_dir * depth);
                    (b.lo[axis], b.hi[axis]) = (a.min(c), a.max(c));
                    (b.lo[across], b.hi[across]) = (
                        h.lo[across].max(s.lo[across]) + set,
                        h.hi[across].min(s.hi[across]) - set,
                    );
                    (b.lo[UP], b.hi[UP]) = (top + set - height, top + set);
                    let keeps = near(&all, &b, set, |o: &Around| {
                        o.row != Some(*row) && o.bounds.hi[UP] > b.lo[UP] + tol
                    });
                    for piece in cut(&solid_of(&b.local()), axis_of(across), depth, &keeps, tol) {
                        out.push(DetailPart {
                            class: DetailClass::Nosing,
                            hosts: vec![*row],
                            local: of_solid(&piece),
                            finish: finish.clone(),
                        });
                    }
                }
            }
        }
    }
    Ok(out)
}
