//! Ports `collarStop` (html lines 502 to 533), the collar's drum face: its end piers with a light line down each one's
//! bay-side flank, the flanks carrying the order in low relief (plinth, slab and head courses, giwa, a light slot and
//! flat X accents with engaged piers), the junction bay's jamb piers and its head on the tower's glass line.

use crate::Result;
use crate::names::{Helper, Mat};
use crate::study::Tower;
use crate::study::fbox::fbox;
use crate::study::jsmath::js_hypot;
use crate::study::pieces::bars::vline;
use crate::study::pieces::collar::{BAY_MID, PIER, X_H, X_SHORT, X_Y};
use crate::study::poly::{Edge, fpt};
use crate::study::site::StadiumBay;

/// The relief's projection, inside the roof's slot off the face (html line 503, `RP = 1.5`).
const RP: f64 = 1.5;
/// The halving divisor (`RP / 2`, `(a + b) / 2`).
const HALF: f64 = 2.0;
/// The end piers' light line: its distance along the flank, foot, top and distance out (html line 507).
const END_LINE: [f64; 4] = [12.5, 12.0, 88.0, 0.7];
/// The flanks' distance in from the junction bay (html line 509, `bay.r0 - 20`).
const FLANK_GAP: f64 = 20.0;
/// A relief course's setback from the relief's half projection (html lines 511 and 512, `RP / 2 - 0.25`).
const COURSE_SET: f64 = 0.25;
/// A relief course's depth past the relief (html lines 511 and 512, `RP + 0.5`).
const COURSE_DEEP: f64 = 0.5;
/// The plinth and slab courses: centre height and height (html lines 511 and 512).
const COURSES: [[f64; 2]; 2] = [[6.0, 12.0], [99.0, 22.0]];
/// The head band's centre height and height (html lines 513 and 530).
const HEAD: [f64; 2] = [120.0, 20.0];
/// The head band's setback from the relief's half projection (html lines 513 and 530, `RP / 2 - 3`).
const HEAD_SET: f64 = 3.0;
/// The head band's depth past the relief (html lines 513 and 530, `RP + 6`).
const HEAD_DEEP: f64 = 6.0;
/// The giwa over the head: centre height, distance in, height and depth (html lines 514 and 531).
const HEAD_GIWA: [f64; 4] = [129.0, 2.05, 2.6, 7.9];
/// The light slot under the head: centre height, height and depth (html lines 515 and 532).
const HEAD_LINE: [f64; 3] = [112.0, 1.2, 0.5];
/// The light slot's distance out past the relief (html lines 515 and 532, `RP + 0.1`).
const HEAD_LINE_OUT: f64 = 0.1;
/// The flat X's bronze: distance out, width and depth (html lines 518 and 519).
const X_BRONZE: [f64; 3] = [0.6, 3.4, 1.0];
/// The flat X's light line: distance out, width, length short of the bronze's and depth (html lines 520 and 521).
const X_LINE: [f64; 4] = [1.4, 1.4, 6.0, 0.5];
/// A jamb pier's centre height and height (html line 526).
const JAMB: [f64; 2] = [65.0, 130.0];
/// A jamb pier's depth past the recess and the relief (html line 526, `RP - rec - 1`, `RP + rec + 1`).
const JAMB_DEEP: f64 = 1.0;
/// A jamb pier's light line: foot and top (html line 527).
const JAMB_LINE: [f64; 2] = [12.0, 110.0];
/// The jamb's light line's distance out past the relief (html line 527, `RP + 0.15`).
const JAMB_LINE_OUT: f64 = 0.15;

/// The relief's flat courses, head, giwa and light slot over `um`, `w` wide, set `back` behind the face (html lines 511
/// to 515 at 0; the bay's head, 530 to 532, at `-rec`; the bay's head draws no plinth or slab course).
fn head(t: &mut Tower, f: &Edge, um: f64, w: f64, back: f64) -> Result<()> {
    let [hy, hh] = HEAD;
    fbox(
        t,
        Mat::Stone,
        f,
        um,
        hy,
        back + RP / HALF - HEAD_SET,
        w,
        hh,
        RP + HEAD_DEEP,
        0.0,
        0.0,
        0.0,
    )?;
    let [gy, gin, gh, gt] = HEAD_GIWA;
    fbox(t, Mat::Giwa, f, um, gy, back - gin, w, gh, gt, 0.0, 0.0, 0.0)?;
    let [ly, lh, lt] = HEAD_LINE;
    fbox(
        t,
        Mat::Line,
        f,
        um,
        ly,
        back + RP + HEAD_LINE_OUT,
        w,
        lh,
        lt,
        0.0,
        0.0,
        0.0,
    )
}

/// `collarStop(T, f, bay, rec)`: the collar's drum face `f`, with the bay and the tower's recess `rec`.
pub fn collar_stop(t: &mut Tower, f: &Edge, bay: &StadiumBay, rec: f64) -> Result<()> {
    t.within(Helper::CollarStop, |t| {
        let n = bay.n;
        let [pier_y, pier_d, pier_w, pier_h, pier_t] = PIER;
        for (j, side, ur) in [(bay.j0, 1.0, bay.ur0), (bay.j1, -1.0, bay.ur1)] {
            fbox(
                t,
                Mat::Stone,
                f,
                f.l * j / n,
                pier_y,
                pier_d,
                pier_w,
                pier_h,
                pier_t,
                0.0,
                0.0,
                0.0,
            )?;
            // The flank as a face: from the return's foot, along the drum face's normal, facing along the face.
            let g = Edge {
                a: fpt(f, ur, 0.0),
                e: f.n,
                n: [f.e[0] * side, f.e[1] * side],
                ..*f
            };
            let [u, ya, yb, d] = END_LINE;
            vline(t, &g, u, ya, yb, d)?;
        }
        let flanks = [
            (bay.ur0, bay.r0 - FLANK_GAP, bay.j0, bay.ja),
            (bay.r1 + FLANK_GAP, bay.ur1, bay.jb, bay.j1),
        ];
        let course_d = RP / HALF - COURSE_SET;
        for (a, b, ja, jb) in flanks {
            let (um, w) = ((a + b) / HALF, b - a);
            for [y, h] in COURSES {
                fbox(t, Mat::Stone, f, um, y, course_d, w, h, RP + COURSE_DEEP, 0.0, 0.0, 0.0)?;
            }
            head(t, f, um, w, 0.0)?;
            let [xb_d, xb_w, xb_t] = X_BRONZE;
            let [xl_d, xl_w, xl_short, xl_t] = X_LINE;
            let mut j = ja;
            while j < jb {
                let wb = f.l / n - X_SHORT;
                let xm = f.l * (j + BAY_MID) / n;
                let (an, len) = (wb.atan2(X_H), js_hypot(&[wb, X_H]));
                fbox(t, Mat::Bronze, f, xm, X_Y, xb_d, xb_w, len, xb_t, 0.0, an, 0.0)?;
                fbox(t, Mat::Bronze, f, xm, X_Y, xb_d, xb_w, len, xb_t, 0.0, -an, 0.0)?;
                fbox(t, Mat::Line, f, xm, X_Y, xl_d, xl_w, len - xl_short, xl_t, 0.0, an, 0.0)?;
                fbox(
                    t,
                    Mat::Line,
                    f,
                    xm,
                    X_Y,
                    xl_d,
                    xl_w,
                    len - xl_short,
                    xl_t,
                    0.0,
                    -an,
                    0.0,
                )?;
                if j > ja {
                    let u = f.l * j / n;
                    fbox(
                        t,
                        Mat::Stone,
                        f,
                        u,
                        pier_y,
                        course_d,
                        pier_w,
                        pier_h,
                        RP + COURSE_DEEP,
                        0.0,
                        0.0,
                        0.0,
                    )?;
                }
                j += 1.0;
            }
        }
        let [jy, jh] = JAMB;
        let [line_a, line_b] = JAMB_LINE;
        for jj in [bay.ja, bay.jb] {
            let u = f.l * jj / n;
            let (d, th) = ((RP - rec - JAMB_DEEP) / HALF, RP + rec + JAMB_DEEP);
            fbox(t, Mat::Stone, f, u, jy, d, pier_w, jh, th, 0.0, 0.0, 0.0)?;
            vline(t, f, u, line_a, line_b, RP + JAMB_LINE_OUT)?;
        }
        head(t, f, (bay.r0 + bay.r1) / HALF, bay.r1 - bay.r0, -rec)
    })
}
