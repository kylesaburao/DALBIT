//! The glazed closure across each tower joint (brief 64 item 30.1, the accepted drawing's STADIUM view): in the
//! Stadium's glazing line, between the joint's oak end posts, from the brass threshold's top to the head bar's
//! underside. Three doored openings (the exit before the bearing, the gallery, the exit after it), each EXIT_CLEAR wide
//! on its record's axis, with oak posts, a transom at EXIT_HEAD ([`CLOSURE_TRANSOM_H`]) and glazing above, a
//! mullion on each bay line in it. Between the openings the glass is one sheet (a piece per facet, no mullions), as
//! the accepted drawing draws it. The doors are [`super::leaves`]'.
//!
//! Everything is laid as the doored exits' `_frame` is (`seoul_stadium_entrances._run`): per facet of the drum's
//! `RING_FACETS`-gon between the glazing's faces, each piece ending on its run's end lines and meeting its neighbour
//! on a bay line. So by construction nothing passes the outer face `FIN_R0`, where b6's passage and the housed rig
//! columns' casings start. The joint's frame is kept out by the same construction: its end posts are the exits' outer
//! posts and stay as they are, and the head bar and threshold are left whole, with every piece standing between them.
//! The transom glass over an exit stops under its sign panel and runs on beside it.
//!
//! The glass is [`super::spec::CLOSURE_GLASS`], a placeholder for brief 65's black glass.

use geom::pymath::{degrees, radians};
use geom::{Vec2, Vec3};
use seoul_core::Frames;
use seoul_core::consts::stadium::{BAY_DEG, GLAZING_R, OPENING_FRAME, RING_PHASE};
use seoul_core::rows::Ref;
use seoul_core::rows::writer::{ElementWriter, PartSpec};

use super::DoorsError;
use super::spec::{
    CLOSURE_GLASS, CLOSURE_TRANSOM_H, FIN, GLAZED, JOINT_HEAD, Joint, LENGTH_EPS, MULLION_W, OAK, Opening, PANE_T,
    Posts, QUARTER_TURN, SIGN_H, SIGN_W, SLAB_TOP, SOLID, THRESHOLD_PROUD, half_facet, mullion_inset, r_in, r_out,
};
use crate::parts::{Placed, prism};

/// A line `(nx, ny, d)`: the archive points p with n . p = d.
pub type Line = (f64, f64, f64);

/// `_archive`: the point at (t, r) on axis theta, archive metres.
#[must_use]
pub fn archive(theta: f64, t: f64, r: f64) -> Vec2 {
    let a = radians(theta);
    Vec2::new(r * a.cos() - t * a.sin(), r * a.sin() + t * a.cos())
}

/// `_across`: the line c metres across axis theta, parallel to it.
#[must_use]
pub fn across(theta: f64, c: f64) -> Line {
    let a = radians(theta);
    (-a.sin(), a.cos(), c)
}

/// `_chord`: facet k's chord line at this apothem.
fn chord(k: i64, apothem: f64) -> Line {
    // a facet index is a few hundred at most, so the cast is exact
    #[allow(clippy::cast_precision_loss)]
    let mu = radians(RING_PHASE + (k as f64 + 0.5) * BAY_DEG);
    (mu.cos(), mu.sin(), apothem)
}

/// `_meet`: where two lines cross.
#[must_use]
pub fn meet(p: Line, q: Line) -> Vec2 {
    let det = p.0 * q.1 - p.1 * q.0;
    Vec2::new((p.2 * q.1 - p.1 * q.2) / det, (p.0 * q.2 - p.2 * q.0) / det)
}

/// `_facet`: the facet holding the glazing line's point t across axis theta.
fn facet(theta: f64, t: f64) -> i64 {
    // the floor of a few hundred, so the cast is exact
    #[allow(clippy::cast_possible_truncation)]
    let k = ((theta + degrees((t / GLAZING_R).asin()) - RING_PHASE) / BAY_DEG).floor() as i64;
    k
}

/// `Cut`: a run's end or a bay line inside it.
struct Cut {
    /// Where it crosses the glazing line, metres across the axis.
    t: f64,
    /// The line a piece after it starts on.
    start: Line,
    /// The line a piece before it ends on.
    end: Line,
    /// The bay line's bearing (none for an end).
    deg: Option<f64>,
}

/// `_cuts`: the run a..b across axis theta cut at every bay line inside it, pieces stopping gap short of each; its
/// ends the lines across the axis at a and b, or `ends`.
fn cuts(theta: f64, a: f64, b: f64, gap: f64, ends: Option<(Line, Line)>) -> Vec<Cut> {
    let reach = (degrees((a.abs().max(b.abs()) / GLAZING_R).min(1.0).asin()) / BAY_DEG).ceil();
    // a reach of a few bays, so the cast is exact
    #[allow(clippy::cast_possible_truncation)]
    let reach = reach as i64;
    let (first, last) = ends.unwrap_or((across(theta, a), across(theta, b)));
    let mut out = vec![Cut {
        t: a,
        start: first,
        end: first,
        deg: None,
    }];
    for j in -reach..=reach {
        #[allow(clippy::cast_precision_loss)]
        let jf = j as f64;
        let t = GLAZING_R * radians(jf * BAY_DEG).sin();
        if a + LENGTH_EPS < t && t < b - LENGTH_EPS {
            let deg = theta + jf * BAY_DEG;
            out.push(Cut {
                t,
                start: across(deg, gap),
                end: across(deg, -gap),
                deg: Some(deg),
            });
        }
    }
    out.push(Cut {
        t: b,
        start: last,
        end: last,
        deg: None,
    });
    out
}

/// `FULL` (`seoul_stadium_entrances.py:492`): a member's depth, the glazing's faces.
#[must_use]
pub fn full() -> (f64, f64) {
    (r_in(), r_out())
}

/// `PANE` (`:493`): glass's depth on the glazing line.
#[must_use]
pub fn pane() -> (f64, f64) {
    (GLAZING_R - PANE_T / 2.0, GLAZING_R + PANE_T / 2.0)
}

/// The writer the closure and the leaves write through (`Out`): the element's writer, the frames, and the current
/// model and Meta row.
pub struct Out<'a> {
    /// The element's writer.
    pub w: &'a mut ElementWriter,
    /// The frames.
    pub ctx: &'a Frames,
    /// The model parts go into.
    pub model: Ref,
    /// Their Meta row.
    pub meta: u32,
}

impl Out<'_> {
    /// Writes a placed part with a finish and flags; its local index.
    fn place(&mut self, p: &Placed, finish: &str, flags: &str) -> Result<u32, DoorsError> {
        Ok(self.w.part(&PartSpec {
            shape: p.shape,
            centre: p.centre,
            size: p.size,
            angles: p.angles,
            finish,
            meta: self.meta,
            flags,
            model: self.model.clone(),
        })?)
    }

    /// `Out.box`: a box t0..t1 across and r0..r1 out on axis theta, z0..z1 up (metres), its local x across the axis.
    #[allow(clippy::too_many_arguments)]
    pub fn box_at(
        &mut self,
        theta: f64,
        (t0, t1): (f64, f64),
        (r0, r1): (f64, f64),
        (z0, z1): (f64, f64),
        finish: &str,
        flags: &str,
    ) -> Result<u32, DoorsError> {
        let ctx = self.ctx;
        let m = archive(theta, (t0 + t1) / 2.0, (r0 + r1) / 2.0);
        let c = ctx.xy(m.x, m.y);
        let placed = Placed {
            shape: seoul_core::rows::Shape::Box,
            centre: Vec3::new(c.x, c.y, ctx.z((z0 + z1) / 2.0)),
            size: Vec3::new(ctx.studs(t1 - t0), ctx.studs(r1 - r0), ctx.studs(z1 - z0)),
            angles: [ctx.yaw(theta + QUARTER_TURN), 0.0, 0.0],
        };
        self.place(&placed, finish, flags)
    }

    /// `Out.prism`: a convex archive-metre quad with a parallel pair, z0..z1, as box and wedge rows.
    fn prism(&mut self, quad: [Vec2; 4], (z0, z1): (f64, f64), finish: &str, flags: &str) -> Result<(), DoorsError> {
        let ctx = self.ctx;
        let plan = quad.map(|p| ctx.xy(p.x, p.y));
        for p in prism(&plan, ctx.z(z0), ctx.z(z1))? {
            self.place(&p, finish, flags)?;
        }
        Ok(())
    }
}

/// A run's look: its depth (inner, outer vertex radii), its finish and flags, and whether glass stops short of each
/// bay line inside it for a mullion there.
#[derive(Clone, Copy, Debug)]
pub struct Look<'s> {
    /// The depth.
    pub depth: (f64, f64),
    /// The finish.
    pub finish: &'s str,
    /// The flags.
    pub flags: &'s str,
    /// Mullions on the bay lines.
    pub mullions: bool,
}

/// An oak member at the glazing's full depth.
#[must_use]
pub fn oak() -> Look<'static> {
    Look {
        depth: full(),
        finish: OAK,
        flags: SOLID,
        mullions: false,
    }
}

/// A glass pane on the glazing line, with or without mullions.
#[must_use]
pub fn glass(mullions: bool) -> Look<'static> {
    Look {
        depth: pane(),
        finish: CLOSURE_GLASS,
        flags: GLAZED,
        mullions,
    }
}

/// `_run`: a member a..b across axis theta in the glazing line, per facet, z0..z1; with mullions, glass stops short of
/// each bay line inside the run and a mullion stands on it.
pub fn run(
    o: &mut Out<'_>,
    theta: f64,
    (a, b): (f64, f64),
    z: (f64, f64),
    look: Look<'_>,
    ends: Option<(Line, Line)>,
) -> Result<(), DoorsError> {
    let cuts = cuts(theta, a, b, if look.mullions { MULLION_W / 2.0 } else { 0.0 }, ends);
    let cos_h = half_facet().cos();
    for pair in cuts.windows(2) {
        let (c0, c1) = (&pair[0], &pair[1]);
        let k = facet(theta, (c0.t + c1.t) / 2.0);
        let (lo, hi) = (chord(k, look.depth.0 * cos_h), chord(k, look.depth.1 * cos_h));
        let quad = [
            meet(lo, c0.start),
            meet(hi, c0.start),
            meet(hi, c1.end),
            meet(lo, c1.end),
        ];
        o.prism(quad, z, look.finish, look.flags)?;
    }
    if look.mullions {
        for deg in cuts.iter().filter_map(|c| c.deg) {
            let half = MULLION_W / 2.0;
            o.box_at(deg, (-half, half), (r_in(), r_out() - mullion_inset()), z, FIN, SOLID)?;
        }
    }
    Ok(())
}

/// The closure's foot (the threshold's top) and head (the head bar's underside).
fn span_z() -> (f64, f64) {
    (SLAB_TOP + THRESHOLD_PROUD, JOINT_HEAD - OPENING_FRAME)
}

/// An opening's frame: its posts, the transom at its door head and the glass above it (round the exit's sign panel).
pub fn frame(o: &mut Out<'_>, op: &Opening) -> Result<(), DoorsError> {
    let (h, f) = (op.clear / 2.0, OPENING_FRAME);
    let (foot, head) = span_z();
    if op.posts != Posts::Ccw {
        run(o, op.theta, (-h - f, -h), (foot, head), oak(), None)?;
    }
    if op.posts != Posts::Cw {
        run(o, op.theta, (h, h + f), (foot, head), oak(), None)?;
    }
    let transom = (op.door_head, op.door_head + CLOSURE_TRANSOM_H);
    run(o, op.theta, (-h, h), transom, oak(), None)?;
    if op.signed {
        let sign = head - SIGN_H;
        run(o, op.theta, (-h, h), (transom.1, sign), glass(true), None)?;
        run(o, op.theta, (-h, -SIGN_W / 2.0), (sign, head), glass(false), None)?;
        run(o, op.theta, (SIGN_W / 2.0, h), (sign, head), glass(false), None)?;
    } else {
        run(o, op.theta, (-h, h), (transom.1, head), glass(true), None)?;
    }
    Ok(())
}

/// The glass between two neighbouring openings of a joint: from the CW opening's CCW post to the CCW opening's CW
/// post, on the joint's axis, the ends those posts' outer faces.
pub fn infill(o: &mut Out<'_>, joint: &Joint, cw: &Opening, ccw: &Opening) -> Result<(), DoorsError> {
    let theta = joint.gallery.deg;
    let f = OPENING_FRAME;
    let (start, end) = (
        across(cw.theta, cw.clear / 2.0 + f),
        across(ccw.theta, -ccw.clear / 2.0 - f),
    );
    let t_at = |axis: f64, c: f64| GLAZING_R * ((c / GLAZING_R).asin() + radians(axis - theta)).sin();
    let (a, b) = (
        t_at(cw.theta, cw.clear / 2.0 + f),
        t_at(ccw.theta, -ccw.clear / 2.0 - f),
    );
    run(o, theta, (a, b), span_z(), glass(false), Some((start, end)))
}
