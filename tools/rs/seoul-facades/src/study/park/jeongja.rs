//! The jeongja tea pavilion (html lines 1198 to 1211): the stone plinth, the oak floor, posts and centre block, then the
//! octagonal roof over the posts' tops: its oak ceiling, the giwa eave ring with its light line, the tapered giwa
//! pyramid and the finial.

use super::data::Park;
use super::{GROUND, PS, PY, box_w, g_x, g_z, gbox, site};
use crate::Result;
use crate::names::Mat;
use crate::study::Tower;
use crate::study::pieces::eave_prof;
use crate::study::poly::{EdgeTag, Offset, Poly, chamfer_rect, offset};
use crate::study::prism::PrismOpt;
use crate::study::ring::Profile;
use crate::study::rng::Lcg;

/// A post's half width (html line 1202, `p[0] - 0.55`).
const POST_HALF: f64 = 0.55;
/// The centre block's half width and height (html line 1203).
const BLOCK_HALF: f64 = 1.6;
const BLOCK_H: f64 = 1.1;

/// The roof's plan: a chamfered square of this side, chamfered by this share, unturned (html line 1204).
const ROOF_SIDE: f64 = 13.5;
const ROOF_CHAMFER: f64 = 0.14;
const ROOF_TURN: f64 = 0.0;
/// The roof outline's tags, set by the study after it moves the square (html line 1205).
const ROOF_TAGS: [EdgeTag; 8] = [
    EdgeTag::Main,
    EdgeTag::Chamfer,
    EdgeTag::Main,
    EdgeTag::Chamfer,
    EdgeTag::Main,
    EdgeTag::Chamfer,
    EdgeTag::Main,
    EdgeTag::Chamfer,
];
/// The oak ceiling's inset inside the outline (html line 1206, `offset(ro, -1.2)`).
const CEILING_INSET: f64 = -1.2;
/// The apex's share of the outline about the centre (html line 1206, `* 0.06`).
const APEX_SHARE: f64 = 0.06;
/// The oak ceiling's thickness below the roof's base (html line 1207, `ry - 1`).
const CEILING_T: f64 = 1.0;

/// The eave's profile (html line 1208, `eaveProf(2.6, 0.9, 1.5, 1.2, 1)`): its reach, thickness, corner lift, the extra
/// reach at full lift and its reach in; the light line's profile (line 1209) reads the same reach, thickness, lift and
/// extra.
const EAVE_REACH: f64 = 2.6;
const EAVE_T: f64 = 0.9;
const EAVE_LIFT: f64 = 1.5;
const EAVE_EXTRA: f64 = 1.2;
const EAVE_IN: f64 = 1.0;
/// The corner lift's length along each main edge (html lines 1208 and 1209).
const LIFT_LEN: f64 = 5.0;
/// The light line's section (html line 1209): its depth back from the eave's face, its projection past it and its
/// thickness.
const LINE_BACK: f64 = 0.5;
const LINE_PROUD: f64 = 0.15;
const LINE_T: f64 = 0.3;
/// The pyramid's foot and top above the roof's base (html line 1210).
const PYRAMID_FOOT: f64 = 0.9;
const PYRAMID_TOP: f64 = 5.2;
/// The finial's height above the roof's base, and its size (html line 1211).
const FINIAL_Y: f64 = 5.8;
const FINIAL: [f64; 3] = [0.8, 1.6, 0.8];

/// The jeongja (html lines 1199 to 1211).
pub(super) fn jeongja(t: &mut Tower, rng: &mut Lcg, g: &Park) -> Result<()> {
    let pv = &g.pav;
    let (pc, pz) = (pv.centre, pv.heights);
    let (p, f) = (pv.plinth, pv.floor);
    gbox(t, site::PLINTH, Mat::Stone, p[0], p[1], p[2], p[3], GROUND, pz[0])?;
    gbox(t, site::FLOOR, Mat::Oak, f[0], f[1], f[2], f[3], pz[0], pz[1])?;
    for q in &pv.posts {
        let (x0, y0, x1, y1) = (q[0] - POST_HALF, q[1] - POST_HALF, q[0] + POST_HALF, q[1] + POST_HALF);
        gbox(t, site::POSTS, Mat::Oak, x0, y0, x1, y1, pz[1], pz[1] + pz[2])?;
    }
    let (x0, y0, x1, y1) = (
        pc[0] - BLOCK_HALF,
        pc[1] - BLOCK_HALF,
        pc[0] + BLOCK_HALF,
        pc[1] + BLOCK_HALF,
    );
    gbox(t, site::CENTRE_BLOCK, Mat::Oak, x0, y0, x1, y1, pz[1], pz[1] + BLOCK_H)?;

    let ry = PY + (pz[1] + pz[2]) * PS;
    let (cx, cz) = (g_x(pc[1]), g_z(pc[0]));
    let ro = Poly {
        pts: chamfer_rect(ROOF_SIDE, ROOF_SIDE, ROOF_CHAMFER, ROOF_TURN)
            .pts
            .iter()
            .map(|q| [q[0] + cx, q[1] + cz])
            .collect(),
        tags: ROOF_TAGS.to_vec(),
    };
    let rin = offset(&ro, Offset::Uniform(CEILING_INSET));
    let apex = Poly {
        pts: ro
            .pts
            .iter()
            .map(|q| [cx + (q[0] - cx) * APEX_SHARE, cz + (q[1] - cz) * APEX_SHARE])
            .collect(),
        tags: Vec::new(),
    };
    t.cursor.set_site(site::ROOF_CEILING);
    t.prism(rng, Mat::Oak, &rin, &rin, ry - CEILING_T, ry, PrismOpt::default())?;
    t.cursor.set_site(site::EAVE);
    let eave = eave_prof(EAVE_REACH, EAVE_T, EAVE_LIFT, EAVE_EXTRA, EAVE_IN);
    t.ring(Mat::Giwa, &ro, ry, &eave, LIFT_LEN)?;
    t.cursor.set_site(site::EAVE_LINE);
    let line: Profile = Box::new(|f| {
        let (o, y) = (EAVE_REACH + EAVE_EXTRA * f, EAVE_T + EAVE_LIFT * f);
        [
            [o - LINE_BACK, y],
            [o + LINE_PROUD, y],
            [o + LINE_PROUD, y + LINE_T],
            [o - LINE_BACK, y + LINE_T],
        ]
    });
    t.ring(Mat::Line, &ro, ry, &line, LIFT_LEN)?;
    t.cursor.set_site(site::ROOF);
    t.prism(
        rng,
        Mat::Giwa,
        &ro,
        &apex,
        ry + PYRAMID_FOOT,
        ry + PYRAMID_TOP,
        PrismOpt::default(),
    )?;
    let [w, h, d] = FINIAL;
    box_w(t, site::FINIAL, Mat::Oak, cx, ry + FINIAL_Y, cz, w, h, d)
}
