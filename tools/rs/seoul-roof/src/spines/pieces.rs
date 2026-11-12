//! A spine's plumb-cut pieces (`seoul_roof_spines.end_pieces`, `bay_pieces`): the spring end's plate and heel, and each
//! bay's flange, chords, oak and gusset halves, each with what it is made of.

use seoul_core::rows::names::{FLAG_DECOR, FLAG_STRUCTURAL};

use crate::spines::consts::{CHORD_H, END_PLATE_T, EPS, JOINT_W};
use crate::spines::layout::{Bay, Spine};

/// The steel's and the oak's flags (`STEEL_FLAGS`, `OAK_FLAGS`: structural).
pub const STEEL_FLAGS: &str = "s";
/// The brass trim's flags (`TRIM_FLAGS`: decor).
pub const TRIM_FLAGS: &str = "d";
const _: () =
    assert!(STEEL_FLAGS.as_bytes()[0] == FLAG_STRUCTURAL as u8 && TRIM_FLAGS.as_bytes()[0] == FLAG_DECOR as u8);

/// What a piece is made of: its finish and flags.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Stuff {
    /// The bronze steel (`P:Fin`, structural).
    Steel,
    /// The pale oak (`P:Oak`, structural).
    Oak,
    /// The brass trim (`P:Brass`, decor).
    Brass,
}

/// One plumb-cut piece: plan `t0..t1` along the spine, `v0..v1` across, `z0..z1` plumb about the centre line.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Piece {
    /// Its Meta component.
    pub component: &'static str,
    /// Its finish and flags.
    pub stuff: Stuff,
    /// From.
    pub t0: f64,
    /// To.
    pub t1: f64,
    /// Across from.
    pub v0: f64,
    /// Across to.
    pub v1: f64,
    /// Down from the centre line.
    pub z0: f64,
    /// Up to.
    pub z1: f64,
}

/// The spring end's pieces: the end plate, then the heel where the roof's edge lies further in (`end_pieces`).
#[must_use]
pub fn end_pieces(sp: &Spine) -> Vec<Piece> {
    use crate::names::rows::component::{SPINE_END_PLATE, SPINE_HEEL};
    let s = sp.section;
    let mut out = vec![Piece {
        component: SPINE_END_PLATE,
        stuff: Stuff::Steel,
        t0: 0.0,
        t1: END_PLATE_T,
        v0: -s.wh,
        v1: s.wh,
        z0: -s.hh,
        z1: s.hh,
    }];
    if sp.t_first > END_PLATE_T + EPS {
        out.push(Piece {
            component: SPINE_HEEL,
            t0: END_PLATE_T,
            t1: sp.t_first,
            ..out[0]
        });
    }
    out
}

/// A bay's plumb-cut layers (`bay_pieces`): the flange and the chords end to end, the oak short of its joint bands,
/// and the halves of the gussets at its inner panel points.
#[must_use]
pub fn bay_pieces(sp: &Spine, bay: &Bay) -> Vec<Piece> {
    use crate::names::rows::component::{
        SPINE_CHORD_BOTTOM, SPINE_CHORD_TOP, SPINE_FLANGE, SPINE_GUSSET, SPINE_OAK_SIDE, SPINE_OAK_SOFFIT,
    };
    let s = sp.section;
    let a = bay.ta + if bay.inner_a { JOINT_W / 2.0 } else { 0.0 };
    let b = bay.tb - if bay.inner_b { JOINT_W / 2.0 } else { 0.0 };
    let piece = |component, stuff, t0, t1, v0, v1, z0, z1| Piece {
        component,
        stuff,
        t0,
        t1,
        v0,
        v1,
        z0,
        z1,
    };
    let (ta, tb) = (bay.ta, bay.tb);
    let mut out = vec![
        piece(SPINE_FLANGE, Stuff::Steel, ta, tb, -s.wh, s.wh, s.ht, s.hh),
        piece(SPINE_CHORD_TOP, Stuff::Steel, ta, tb, -s.wc, s.wc, s.ht - CHORD_H, s.ht),
        piece(
            SPINE_CHORD_BOTTOM,
            Stuff::Steel,
            ta,
            tb,
            -s.wc,
            s.wc,
            -s.ht,
            -s.ht + CHORD_H,
        ),
        piece(SPINE_OAK_SIDE, Stuff::Oak, a, b, s.wt, s.wh, -s.ht, s.ht),
        piece(SPINE_OAK_SIDE, Stuff::Oak, a, b, -s.wh, -s.wt, -s.ht, s.ht),
        piece(SPINE_OAK_SOFFIT, Stuff::Oak, a, b, -s.wh, s.wh, -s.hh, -s.ht),
    ];
    for (inner, t0, t1) in [(bay.inner_a, ta, a), (bay.inner_b, b, tb)] {
        if inner {
            for (v0, v1) in [(s.wc, s.wh), (-s.wh, -s.wc)] {
                out.push(piece(SPINE_GUSSET, Stuff::Steel, t0, t1, v0, v1, -s.ht, s.ht));
            }
        }
    }
    out
}
