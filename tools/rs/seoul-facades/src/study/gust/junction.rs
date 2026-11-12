//! GUST's junction storey and its roof (html lines 835 to 859), then the collar round block 0 and the seal on the top
//! block's face that looks most toward +z (860 to 862). The storey runs from just over block 2 to the junction head
//! `JT`, and its levels follow `JT`.

use super::blocks::{COLLAR_BLOCK, JT, JUNCTION_UNDER, Planned, TOP_BLOCK};
use super::{EAVE_LIFT_LEN, HALVE, NO_TURN, SOLID, at, face_box, turned_box};
use crate::names::{Mat, StudyTower};
use crate::study::Tower;
use crate::study::jsmath::{js_hypot, js_round};
use crate::study::pieces::{collar, collar_seat, eave_prof, lip_prof, seal};
use crate::study::poly::{Edge, EdgeTag, Poly, edges};
use crate::study::ring::Profile;
use crate::study::rng::Lcg;
use crate::study::site::{SiteData, StadiumBay};
use crate::{FacadeError, Result};

/// The junction storey's warm glow starts one stud over the block below (html lines 836, 838 and 850, `2001`).
const JUNCTION_FOOT: f64 = 2001.0;
/// The roof slab's thickness over the head (html line 839, `JT + 8`).
const ROOF_SLAB: f64 = 8.0;
/// The roof's eave and lip: drop below the head, projection, thickness, corner lift, extra projection and reach
/// inside (html lines 840 and 841, `JT - 2`, `14, 10, 12, 10, 2`).
const ROOF_EAVE_DROP: f64 = 2.0;
const ROOF_EAVE_P: f64 = 14.0;
const ROOF_EAVE_T: f64 = 10.0;
const ROOF_EAVE_LIFT: f64 = 12.0;
const ROOF_EAVE_EXTRA: f64 = 10.0;
const ROOF_EAVE_INN: f64 = 2.0;
/// The roof's posts round the block below's outline: least count, pitch, end margin, drop of their centre below the
/// storey's middle, depth, width, foot (they rise to the head) and thickness (html lines 843 and 844).
const POST_MIN: f64 = 1.0;
const POST_PITCH: f64 = 60.0;
const POST_END: f64 = 3.0;
const POST_DROP: f64 = 0.5;
const POST_D: f64 = -5.0;
const POST_W: f64 = 3.0;
const POST_FOOT: f64 = 2002.0;
const POST_T: f64 = 3.0;
/// The floor between the storey's two levels: its band's drop below the middle, depth out and height, then its light
/// line's drop, outer depth and height, the line set on the band's face (html lines 846 and 847).
const FLOOR_DROP: f64 = 1.5;
const FLOOR_OUT: f64 = 3.6;
const FLOOR_H: f64 = 3.0;
const FLOOR_LINE_DROP: f64 = 0.4;
const FLOOR_LINE_OUT: f64 = 4.2;
const FLOOR_LINE_H: f64 = 0.8;
/// The floor rings' profiles start flush with the face and at the ring's level (html lines 846 and 847, `0`).
const FLUSH: f64 = 0.0;
/// The floor rings have no corner lift (html lines 846 and 847, `0`).
const NO_LIFT: f64 = 0.0;
/// The junction's mullions: least count, pitch, depth, width and thickness; they stand the storey's height about its
/// middle (html lines 849 and 850).
const MULLION_MIN: f64 = 1.0;
const MULLION_PITCH: f64 = 32.0;
const MULLION_D: f64 = 0.6;
const MULLION_W: f64 = 2.4;
const MULLION_T: f64 = 3.4;
/// The X bracing on each main face of the junction: bays per face, a bay's middle, the bars' inset from a bay's
/// width and the foot their rise starts from (html lines 852 and 853, `JT - 2005`).
const X_BAYS: f64 = 2.0;
const X_BAY_MID: f64 = 0.5;
const X_INSET: f64 = 10.0;
const X_FOOT: f64 = 2005.0;
/// The bronze bars: depth, width and thickness (html lines 854 and 855).
const X_BAR_D: f64 = 1.4;
const X_BAR_W: f64 = 2.4;
const X_BAR_T: f64 = 2.4;
/// The light lines on them: depth, width, length short of the bar and thickness (html lines 856 and 857).
const X_LINE_D: f64 = 3.0;
const X_LINE_W: f64 = 1.2;
const X_LINE_LESS: f64 = 4.0;
const X_LINE_T: f64 = 0.8;
/// The seal: its centre level, depth out and size (html line 862).
const SEAL_Y: f64 = 2850.0;
const SEAL_D: f64 = 2.0;
const SEAL_S: f64 = 80.0;

/// The table named when the top block's outline has no main face for the seal (html line 861).
const SEAL_FACES: &str = "buildGust: the top block's main faces";

/// The sites: the html line of each drawing call.
const SITE_JUNCTION: u32 = 836;
const SITE_ROOF: u32 = 839;
const SITE_ROOF_EAVE: u32 = 840;
const SITE_ROOF_LIP: u32 = 841;
const SITE_POSTS: u32 = 844;
const SITE_FLOOR: u32 = 846;
const SITE_FLOOR_LINE: u32 = 847;
const SITE_MULLIONS: u32 = 850;
const SITE_X_BAR_A: u32 = 854;
const SITE_X_BAR_B: u32 = 855;
const SITE_X_LINE_A: u32 = 856;
const SITE_X_LINE_B: u32 = 857;
const SITE_COLLAR: u32 = 860;
const SITE_SEAL: u32 = 862;
const SITE_SEAT: u32 = 863;

/// The junction storey on `junction`, its roof over block [`JUNCTION_UNDER`], the collar and the seal (html lines 836
/// to 862).
pub(super) fn build(
    t: &mut Tower,
    rng: &mut Lcg,
    data: &SiteData,
    blocks: &[Planned],
    junction: &Poly,
) -> Result<StadiumBay> {
    at(t, SITE_JUNCTION);
    t.prism(rng, Mat::Warm, junction, junction, JUNCTION_FOOT, JT, SOLID)?;
    let r3 = &blocks[JUNCTION_UNDER].poly;
    let jm = (JUNCTION_FOOT + JT) / HALVE;
    at(t, SITE_ROOF);
    t.prism(rng, Mat::Giwa, r3, r3, JT, JT + ROOF_SLAB, SOLID)?;
    let eave = eave_prof(ROOF_EAVE_P, ROOF_EAVE_T, ROOF_EAVE_LIFT, ROOF_EAVE_EXTRA, ROOF_EAVE_INN);
    at(t, SITE_ROOF_EAVE);
    t.ring(Mat::Giwa, r3, JT - ROOF_EAVE_DROP, &eave, EAVE_LIFT_LEN)?;
    let lip = lip_prof(ROOF_EAVE_P, ROOF_EAVE_T, ROOF_EAVE_LIFT, ROOF_EAVE_EXTRA);
    at(t, SITE_ROOF_LIP);
    t.ring(Mat::Line, r3, JT - ROOF_EAVE_DROP, &lip, EAVE_LIFT_LEN)?;
    for f in &edges(r3) {
        let n = POST_MIN.max(js_round(f.l / POST_PITCH));
        let mut j = 0.0;
        while j <= n {
            at(t, SITE_POSTS);
            let u = (f.l - POST_END).min(POST_END.max(f.l * j / n));
            let c = [u, jm - POST_DROP, POST_D];
            face_box(t, Mat::SigBronze, f, c, [POST_W, JT - POST_FOOT, POST_T])?;
            j += 1.0;
        }
    }
    let floor: Profile = Box::new(|_| {
        [
            [FLUSH, FLUSH],
            [FLOOR_OUT, FLUSH],
            [FLOOR_OUT, FLOOR_H],
            [FLUSH, FLOOR_H],
        ]
    });
    at(t, SITE_FLOOR);
    t.ring(Mat::Bronze, junction, jm - FLOOR_DROP, &floor, NO_LIFT)?;
    let (o0, o1, h) = (FLOOR_OUT, FLOOR_LINE_OUT, FLOOR_LINE_H);
    let floor_line: Profile = Box::new(move |_| [[o0, FLUSH], [o1, FLUSH], [o1, h], [o0, h]]);
    at(t, SITE_FLOOR_LINE);
    t.ring(Mat::Line, junction, jm - FLOOR_LINE_DROP, &floor_line, NO_LIFT)?;
    for f in &edges(junction) {
        junction_face(t, f, jm)?;
    }
    at(t, SITE_COLLAR);
    let base = &blocks[COLLAR_BLOCK];
    let bay = collar(t, rng, data, &base.poly, StudyTower::Gust, base.b.rec)?;
    let sf = seal_face(&blocks[TOP_BLOCK].poly)?;
    at(t, SITE_SEAL);
    seal(t, &sf, sf.l / HALVE, SEAL_Y, SEAL_D, SEAL_S)?;
    at(t, SITE_SEAT);
    t.collar_seat = Some(collar_seat(
        t,
        rng,
        data,
        &base.poly,
        StudyTower::Gust,
        base.b.rec,
        &bay,
    )?);
    Ok(bay)
}

/// One face of the junction storey, about its middle `jm`: its mullions, and on a main face two bays of X bracing with
/// light lines (html lines 849 to 858).
fn junction_face(t: &mut Tower, f: &Edge, jm: f64) -> Result<()> {
    let n = MULLION_MIN.max(js_round(f.l / MULLION_PITCH));
    let mut j = 0.0;
    while j <= n {
        at(t, SITE_MULLIONS);
        let s = [MULLION_W, JT - JUNCTION_FOOT, MULLION_T];
        face_box(t, Mat::Bronze, f, [f.l * j / n, jm, MULLION_D], s)?;
        j += 1.0;
    }
    if f.tag != EdgeTag::Main {
        return Ok(());
    }
    let mut j = 0.0;
    while j < X_BAYS {
        let (wb, hx) = (f.l / X_BAYS - X_INSET, JT - X_FOOT);
        let a = wb.atan2(hx);
        let len = js_hypot(&[wb, hx]);
        let u = f.l * (j + X_BAY_MID) / X_BAYS;
        let (bar, line) = ([X_BAR_W, len, X_BAR_T], [X_LINE_W, len - X_LINE_LESS, X_LINE_T]);
        let (lean, back) = ([NO_TURN, a, NO_TURN], [NO_TURN, -a, NO_TURN]);
        at(t, SITE_X_BAR_A);
        turned_box(t, Mat::Bronze, f, [u, jm, X_BAR_D], bar, lean)?;
        at(t, SITE_X_BAR_B);
        turned_box(t, Mat::Bronze, f, [u, jm, X_BAR_D], bar, back)?;
        at(t, SITE_X_LINE_A);
        turned_box(t, Mat::Line, f, [u, jm, X_LINE_D], line, lean)?;
        at(t, SITE_X_LINE_B);
        turned_box(t, Mat::Line, f, [u, jm, X_LINE_D], line, back)?;
        j += 1.0;
    }
    Ok(())
}

/// The seal's face (html line 861): of `poly`'s main faces, the first whose outward normal has the greatest z (the
/// study's stable descending sort, then its first). An outline with no main face, where the study's `sf` would be
/// undefined, is an error naming [`SEAL_FACES`].
fn seal_face(poly: &Poly) -> Result<Edge> {
    edges(poly)
        .into_iter()
        .filter(|f| f.tag == EdgeTag::Main)
        .fold(None, |best: Option<Edge>, f| match best {
            Some(b) if f.n[1] <= b.n[1] => Some(b),
            _ => Some(f),
        })
        .ok_or_else(|| FacadeError::UnknownKey {
            table: SEAL_FACES,
            key: String::new(),
        })
}
