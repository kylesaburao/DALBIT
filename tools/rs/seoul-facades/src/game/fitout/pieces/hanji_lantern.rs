//! The hanji lantern (`Hall.luau` `lantern`, L5, and its frame `Hall.lantern`): four oak posts and three rings of
//! rails, the paper lit inside with the house's `Lantern` light, an oak lid and foot, and, hanging, two fine cables up
//! to its soffit; standing, the same body on its foot with no cables. All decor; the paper and the cables cast no
//! shadow. The house letters its paper (a sign the piece's output has no place for); this piece leaves it plain.

use cache::FingerprintBuilder;
use geom::Vec3;
use kit::Kit;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;

use super::lights::{KitLight, hang, square};
use super::{DECOR, Frame, HALF, Layer, PROP, PieceOut, PieceValues};
use crate::Result;
use crate::study::PieceTag;

/// The light kind in the paper (`Kit.Light.Lantern`).
const KIND: &str = "Lantern";
/// `Kit.Detail.LANTERN_*`.
const WIDTH: [&str; 2] = ["Detail", "LANTERN_W"];
const HEIGHT: [&str; 2] = ["Detail", "LANTERN_H"];
const POST: [&str; 2] = ["Detail", "LANTERN_POST"];
const SPLIT: [&str; 2] = ["Detail", "LANTERN_SPLIT"];
const CAP_T: [&str; 2] = ["Detail", "LANTERN_CAP_T"];
const CABLE_R: [&str; 2] = ["Detail", "LANTERN_CABLE_R"];
/// The two sides of the middle, each way.
const SIDES: [f64; 2] = [-1.0, 1.0];
/// A cable's diameter over its radius.
const DIAMETER: f64 = 2.0;

/// The hanji lantern's values (`Kit.Detail.LANTERN_*`), studs, and its light.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct HanjiLanternValues {
    /// `LANTERN_W`: the house lantern's width, square in plan.
    pub width: f64,
    /// `LANTERN_H`: the house lantern's height, its posts' length.
    pub height: f64,
    /// `LANTERN_POST`: the posts' and rails' section.
    pub post: f64,
    /// `LANTERN_SPLIT`: the middle rail's height over the posts' foot, at the house height.
    pub split: f64,
    /// `LANTERN_CAP_T`: the lid's and the foot plate's thickness.
    pub cap_t: f64,
    /// `LANTERN_CABLE_R`: a hanging cable's radius.
    pub cable_r: f64,
    /// The paper's light.
    pub light: KitLight,
}

impl HanjiLanternValues {
    /// Reads them from `kit`, adding their text's fingerprints to `print`.
    pub(super) fn read(
        kit: &Kit,
        mut print: FingerprintBuilder,
    ) -> std::result::Result<(Self, FingerprintBuilder), kit::KitError> {
        for path in &[WIDTH, HEIGHT, POST, SPLIT, CAP_T, CABLE_R] {
            print = print.fingerprint(&kit.fingerprint(path)?);
        }
        let (light, print) = KitLight::read(kit, KIND, print)?;
        let values = Self {
            width: kit.number(&WIDTH)?,
            height: kit.number(&HEIGHT)?,
            post: kit.number(&POST)?,
            split: kit.number(&SPLIT)?,
            cap_t: kit.number(&CAP_T)?,
            cable_r: kit.number(&CABLE_R)?,
            light,
        };
        Ok((values, print))
    }
}

/// The hanji lantern's finishes.
#[derive(Clone, Debug, PartialEq)]
pub struct HanjiLanternFinish {
    /// The posts, rails, lid and foot (the house's `Oak`).
    pub frame: FinishKey,
    /// The paper (the house's `Kit.Finish.LanternPaper`).
    pub paper: FinishKey,
    /// The hanging cables (the house's `Stainless`).
    pub cable: FinishKey,
}

/// How a hanji lantern stands.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum HanjiHang {
    /// On its foot plate on the frame's floor, with no cables.
    Standing,
    /// Hung with its foot plate's underside `foot` over the frame's floor, on two cables up to `soffit` over it.
    Hanging {
        /// The foot plate's underside, over the floor.
        foot: f64,
        /// The cables' top, over the floor.
        soffit: f64,
    },
}

/// A hanji lantern (`Hall.luau` `lantern`) on the frame's origin, `width` square and its posts `height` tall (the
/// house's are [`HanjiLanternValues::width`] and [`HanjiLanternValues::height`]), standing or hanging (`hang`): four
/// [`HanjiLanternValues::post`] posts at the corners, their outer faces on the width; three rings of four rails of
/// the posts' section between them, in the posts' faces, at the bottom, at [`HanjiLanternValues::split`] (scaled with
/// the height) and at the top; the paper filling the frame between the bottom and top rails, carrying the `Lantern`
/// light; an oak lid and foot plate `width` square and [`HanjiLanternValues::cap_t`] thick; hanging, two cables of
/// [`HanjiLanternValues::cable_r`] from two opposite corners up to the soffit. Hanging, 21 parts; standing, 19.
pub fn hanji_lantern(
    frame: &Frame,
    width: f64,
    height: f64,
    hang_by: HanjiHang,
    finish: &HanjiLanternFinish,
    v: &PieceValues,
    source: PieceTag,
) -> Result<PieceOut> {
    let h = &v.hanji_lantern;
    let mut lay = Layer::new(frame, source, v);
    let p = h.post;
    let z0 = match hang_by {
        HanjiHang::Standing => h.cap_t,
        HanjiHang::Hanging { foot, .. } => foot + h.cap_t,
    };
    let z1 = z0 + height;
    let o = (width - p) * HALF;
    let oak = &finish.frame;
    for sx in SIDES {
        for sy in SIDES {
            let (x, y) = (sx * o, sy * o);
            lay.add(
                Vec3::new(x - p * HALF, y - p * HALF, z0),
                Vec3::new(x + p * HALF, y + p * HALF, z1),
                oak,
                DECOR,
            )?;
        }
    }
    // Each rail stops on the posts' sides, in its face's upright plane (the house's `abut` ends).
    let (a, r) = (o - p * HALF, p * HALF);
    let middle = z0 + h.split * height / h.height;
    for zl in [z0 + r, middle, z1 - r] {
        for s in SIDES {
            let c = s * o;
            lay.add(Vec3::new(-a, c - r, zl - r), Vec3::new(a, c + r, zl + r), oak, DECOR)?;
            lay.add(Vec3::new(c - r, -a, zl - r), Vec3::new(c + r, a, zl + r), oak, DECOR)?;
        }
    }
    let paper = lay.add(Vec3::new(-o, -o, z0 + p), Vec3::new(o, o, z1 - p), &finish.paper, PROP)?;
    hang(&mut lay, &h.light, paper);
    square(&mut lay, width, z1, z1 + h.cap_t, oak, DECOR)?;
    square(&mut lay, width, z0 - h.cap_t, z0, oak, DECOR)?;
    if let HanjiHang::Hanging { soffit, .. } = hang_by {
        let z_cable = z1 + h.cap_t;
        let d = DIAMETER * h.cable_r;
        for s in SIDES {
            let c = s * o;
            lay.solid(
                Shape::Cyl,
                Vec3::new(c, c, (z_cable + soffit) * HALF),
                [Vec3::Z, Vec3::X, Vec3::Y],
                [soffit - z_cable, d, d],
                &finish.cable,
                PROP,
            )?;
        }
    }
    Ok(lay.finish())
}
