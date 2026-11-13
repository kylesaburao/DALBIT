//! The oak raft with its hangers (`Raft.luau` `raft`) and its hidden light (`Raft.raftLights`): a fascia round an
//! oak slat underside, each slat with a brass cap at each end, the glow diffuser over the slats, the top panel, and
//! a hanger near each corner up to the soffit, each with a turnbuckle and its two lock nuts; under the diffuser, an
//! invisible carrier with the raft's `RaftDown` light. The house's cut-outs (openings round a column) are not ported:
//! a piece's raft hangs clear of the columns.

use cache::FingerprintBuilder;
use geom::Vec3;
use kit::Kit;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;

use super::lights::{KitLight, hang};
use super::{DECOR, Frame, HALF, Layer, PieceOut, PieceValues, SOLID};
use crate::Result;
use crate::study::PieceTag;

/// The light kind on the carrier (`Kit.Light.RaftDown`).
const KIND: &str = "RaftDown";
/// `Kit.Plan.RAFT_T` and `SLAT_PITCH`.
const RAFT_T: [&str; 2] = ["Plan", "RAFT_T"];
const SLAT_PITCH: [&str; 2] = ["Plan", "SLAT_PITCH"];
/// `Kit.Detail`'s raft values.
const FASCIA_T: [&str; 2] = ["Detail", "FASCIA_T"];
const SLAT_D: [&str; 2] = ["Detail", "RAFT_SLAT_D"];
const TOP_PANEL_T: [&str; 2] = ["Detail", "TOP_PANEL_T"];
const DIFFUSER_T: [&str; 2] = ["Detail", "DIFFUSER_T"];
const HANGER: [&str; 2] = ["Detail", "HANGER"];
const HANGER_INSET: [&str; 2] = ["Detail", "HANGER_INSET"];
const SLAT_CAP: [&str; 2] = ["Detail", "SLAT_CAP"];
const TURNBUCKLE_R: [&str; 2] = ["Detail", "TURNBUCKLE_R"];
const TURNBUCKLE_L: [&str; 2] = ["Detail", "TURNBUCKLE_L"];
const TURNBUCKLE_RISE: [&str; 2] = ["Detail", "TURNBUCKLE_RISE"];
const TURNBUCKLE_NUT: [&str; 2] = ["Detail", "TURNBUCKLE_NUT"];
const TURNBUCKLE_NUT_H: [&str; 2] = ["Detail", "TURNBUCKLE_NUT_H"];
const CARRIER_T: [&str; 2] = ["Detail", "CARRIER_T"];
/// A slat is half its pitch wide (`Raft.luau`'s `SLAT_W`); a slat's two caps; a radius's diameter.
const TWO: f64 = 2.0;

/// The raft's values (`Kit.Plan` and `Kit.Detail`), studs, and its light.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RaftValues {
    /// `Plan.RAFT_T`: the raft's depth, underside to top.
    pub raft_t: f64,
    /// `Plan.SLAT_PITCH`: the slats' pitch, from the raft's end; a slat is half of it wide.
    pub slat_pitch: f64,
    /// `FASCIA_T`: the fascia's thickness.
    pub fascia_t: f64,
    /// `RAFT_SLAT_D`: the slats' depth over the underside.
    pub slat_d: f64,
    /// `TOP_PANEL_T`: the top panel's thickness.
    pub top_panel_t: f64,
    /// `DIFFUSER_T`: the glow diffuser's thickness.
    pub diffuser_t: f64,
    /// `HANGER`: a hanger rod's section.
    pub hanger: f64,
    /// `HANGER_INSET`: a hanger in from its corner, each way.
    pub hanger_inset: f64,
    /// `SLAT_CAP`: a brass cap's length at each slat end.
    pub slat_cap: f64,
    /// `TURNBUCKLE_R`: a turnbuckle's radius.
    pub turnbuckle_r: f64,
    /// `TURNBUCKLE_L`: its length.
    pub turnbuckle_l: f64,
    /// `TURNBUCKLE_RISE`: its middle over the raft's top.
    pub turnbuckle_rise: f64,
    /// `TURNBUCKLE_NUT`: a lock nut's side.
    pub nut: f64,
    /// `TURNBUCKLE_NUT_H`: its height.
    pub nut_h: f64,
    /// `CARRIER_T`: the hidden light carrier's thickness.
    pub carrier_t: f64,
    /// The carrier's light.
    pub light: KitLight,
}

impl RaftValues {
    /// Reads them from `kit`, adding their text's fingerprints to `print`.
    pub(super) fn read(
        kit: &Kit,
        mut print: FingerprintBuilder,
    ) -> std::result::Result<(Self, FingerprintBuilder), kit::KitError> {
        let paths = [
            RAFT_T,
            SLAT_PITCH,
            FASCIA_T,
            SLAT_D,
            TOP_PANEL_T,
            DIFFUSER_T,
            HANGER,
            HANGER_INSET,
            SLAT_CAP,
            TURNBUCKLE_R,
            TURNBUCKLE_L,
            TURNBUCKLE_RISE,
            TURNBUCKLE_NUT,
            TURNBUCKLE_NUT_H,
            CARRIER_T,
        ];
        for path in &paths {
            print = print.fingerprint(&kit.fingerprint(path)?);
        }
        let (light, print) = KitLight::read(kit, KIND, print)?;
        let values = Self {
            raft_t: kit.number(&RAFT_T)?,
            slat_pitch: kit.number(&SLAT_PITCH)?,
            fascia_t: kit.number(&FASCIA_T)?,
            slat_d: kit.number(&SLAT_D)?,
            top_panel_t: kit.number(&TOP_PANEL_T)?,
            diffuser_t: kit.number(&DIFFUSER_T)?,
            hanger: kit.number(&HANGER)?,
            hanger_inset: kit.number(&HANGER_INSET)?,
            slat_cap: kit.number(&SLAT_CAP)?,
            turnbuckle_r: kit.number(&TURNBUCKLE_R)?,
            turnbuckle_l: kit.number(&TURNBUCKLE_L)?,
            turnbuckle_rise: kit.number(&TURNBUCKLE_RISE)?,
            nut: kit.number(&TURNBUCKLE_NUT)?,
            nut_h: kit.number(&TURNBUCKLE_NUT_H)?,
            carrier_t: kit.number(&CARRIER_T)?,
            light,
        };
        Ok((values, print))
    }

    /// The local x of the slats' centres on a raft `length` long centred on the origin: from its end at every
    /// [`RaftValues::slat_pitch`], each whose whole slat lies inside the fascia (`Raft.luau`'s `slatCentres`).
    pub fn slat_centres(&self, length: f64) -> Vec<f64> {
        let w = self.slat_pitch / TWO;
        let origin = -length * HALF;
        let (lo, hi) = (origin + self.fascia_t, -origin - self.fascia_t);
        let mut i = ((lo + w * HALF - origin) / self.slat_pitch).ceil();
        let mut out = Vec::new();
        loop {
            let c = origin + i * self.slat_pitch;
            if c + w * HALF > hi {
                return out;
            }
            out.push(c);
            i += 1.0;
        }
    }
}

/// The raft's finishes.
#[derive(Clone, Debug, PartialEq)]
pub struct RaftFinish {
    /// The fascia, slats and top panel (the house's `Oak`).
    pub oak: FinishKey,
    /// The slat caps and the turnbuckles (`Brass`).
    pub brass: FinishKey,
    /// The glow diffuser (`Glow`).
    pub glow: FinishKey,
    /// The hanger rods and lock nuts (`Grate`).
    pub hanger: FinishKey,
    /// The light's carrier (`Invisible`).
    pub carrier: FinishKey,
}

/// Where a raft hangs, over its frame's floor.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RaftHeights {
    /// The raft's underside (the house's `z`).
    pub underside: f64,
    /// The hangers' tops, at the soffit (the house's `zHang`).
    pub soffit: f64,
}

/// A raft (`Raft.luau` `raft`, then `raftLights`) `length` along local x and `depth` along local y, centred on the
/// frame's origin, at its `heights`:
/// - a fascia [`RaftValues::fascia_t`] thick round it, [`RaftValues::raft_t`] deep;
/// - inside it, slats along local y, half [`RaftValues::slat_pitch`] wide at that pitch from the raft's end
///   ([`RaftValues::slat_centres`]), [`RaftValues::slat_d`] deep, each with a brass cap [`RaftValues::slat_cap`] long
///   at each end when it is longer than its two caps;
/// - the glow diffuser on the slats and the top panel at the raft's top, over the inside;
/// - a hanger rod [`RaftValues::hanger`] across, [`RaftValues::hanger_inset`] in from each corner, from the top to
///   the soffit, its turnbuckle [`RaftValues::turnbuckle_rise`] over the top with a lock nut at each end;
/// - an invisible carrier [`RaftValues::carrier_t`] thick under the diffuser over the inside, its `RaftDown` light.
///
/// The fascia and top panel are solid; the rest is decor.
pub fn raft(
    frame: &Frame,
    length: f64,
    depth: f64,
    heights: RaftHeights,
    finish: &RaftFinish,
    v: &PieceValues,
    source: PieceTag,
) -> Result<PieceOut> {
    let r = &v.raft;
    let mut lay = Layer::new(frame, source, v);
    let (x0, x1, y0, y1) = (-length * HALF, length * HALF, -depth * HALF, depth * HALF);
    let f = r.fascia_t;
    let (i0, i1, j0, j1) = (x0 + f, x1 - f, y0 + f, y1 - f);
    let RaftHeights { underside: z, soffit } = heights;
    let top = z + r.raft_t;
    let oak = &finish.oak;
    let mut add = |lo: [f64; 3], hi: [f64; 3], finish: &FinishKey, flags| {
        lay.add(
            Vec3::new(lo[0], lo[1], lo[2]),
            Vec3::new(hi[0], hi[1], hi[2]),
            finish,
            flags,
        )
    };
    add([x0, y0, z], [x1, y0 + f, top], oak, SOLID)?;
    add([x0, y1 - f, z], [x1, y1, top], oak, SOLID)?;
    add([x0, j0, z], [x0 + f, j1, top], oak, SOLID)?;
    add([x1 - f, j0, z], [x1, j1, top], oak, SOLID)?;
    let zs = z + r.slat_d;
    let w = r.slat_pitch / TWO * HALF;
    let cap = if j1 - j0 > TWO * r.slat_cap { r.slat_cap } else { 0.0 };
    for c in r.slat_centres(length) {
        add([c - w, j0 + cap, z], [c + w, j1 - cap, zs], oak, DECOR)?;
        if cap > 0.0 {
            add([c - w, j0, z], [c + w, j0 + cap, zs], &finish.brass, DECOR)?;
            add([c - w, j1 - cap, z], [c + w, j1, zs], &finish.brass, DECOR)?;
        }
    }
    add([i0, j0, zs], [i1, j1, zs + r.diffuser_t], &finish.glow, DECOR)?;
    add([i0, j0, top - r.top_panel_t], [i1, j1, top], oak, SOLID)?;
    let hi = r.hanger_inset;
    let zt = top + r.turnbuckle_rise;
    let tl = r.turnbuckle_l * HALF;
    let nut = r.nut * HALF;
    for (hx, hy) in [
        (x0 + hi, y0 + hi),
        (x1 - hi, y0 + hi),
        (x0 + hi, y1 - hi),
        (x1 - hi, y1 - hi),
    ] {
        let upright = [Vec3::Z, Vec3::X, Vec3::Y];
        lay.solid(
            Shape::Cyl,
            Vec3::new(hx, hy, (top + soffit) * HALF),
            upright,
            [soffit - top, r.hanger, r.hanger],
            &finish.hanger,
            DECOR,
        )?;
        let d = TWO * r.turnbuckle_r;
        lay.solid(
            Shape::Cyl,
            Vec3::new(hx, hy, zt),
            upright,
            [TWO * tl, d, d],
            &finish.brass,
            DECOR,
        )?;
        for zn in [zt - tl - r.nut_h, zt + tl] {
            lay.add(
                Vec3::new(hx - nut, hy - nut, zn),
                Vec3::new(hx + nut, hy + nut, zn + r.nut_h),
                &finish.hanger,
                DECOR,
            )?;
        }
    }
    let carrier = lay.add(
        Vec3::new(i0, j0, zs - r.carrier_t),
        Vec3::new(i1, j1, zs),
        &finish.carrier,
        DECOR,
    )?;
    hang(&mut lay, &r.light, carrier);
    Ok(lay.finish())
}
