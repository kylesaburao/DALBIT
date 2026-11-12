//! Ports `stadiumBay` (html lines 207 to 241): where a tower's collar meets the stadium. The drum face is the main face
//! of the outline turned most toward the stadium's root; along it, the stretch the envelope takes in front of the face
//! sets the returns at the nearest piers clear of it, and the junction bay is the whole pier bays round today's
//! passage, joint block and the rig's portal columns. The collar's ring is the outline 25 proud with the drum face's
//! returns and open run.

use super::{GRID_SIDES, SiteData, SiteEnv};
use crate::names::StudyTower;
use crate::study::jsmath::{js_hypot, js_round};
use crate::study::poly::{Edge, EdgeTag, Offset, Poly, Pt, edges, fpt, offset};
use crate::{FacadeError, Result};

/// The table named when an outline has no main face for `stadiumBay` to take.
const FACES_TABLE: &str = "stadiumBay: the outline's main faces";
/// The stadium's portal columns table (`STADIUM.columns`).
const COLUMNS_TABLE: &str = "STADIUM.columns";
/// The stadium's joints table (`STADIUM.joints`).
const JOINTS_TABLE: &str = "STADIUM.joints";
/// How far the collar stands proud, which the bay's ring follows (html line 233, `offset(poly, 25)`).
const PROUD: f64 = 25.0;
/// How far the returns reach back to the shaft (html line 236, `fpt(f, ur0, -30)`).
const RETURN_BACK: f64 = -30.0;
/// The depth searched for the envelope in front of the face: the lifted eave's reach (html line 216, `d <= 47`).
const REACH: f64 = 47.0;
/// The first depth searched (html line 216, `d = 1`).
const REACH_FROM: f64 = 1.0;
/// The depth step (html line 216, `d += 2`).
const REACH_STEP: f64 = 2.0;
/// The step along the face (html line 216, `u += 1`).
const ALONG_STEP: f64 = 1.0;
/// The top of the heights searched: the eave's lifted top (html line 218, `146`).
const SEARCH_TOP: f64 = 146.0;
/// A main side's bay length (html line 221, `f.L / 75`).
const BAY: f64 = 75.0;
/// The fewest bays (html line 221, `Math.max(1, ...)`).
const MIN_BAYS: f64 = 1.0;
/// A pier's half width (html lines 222, 223 and 231 to 233, `+ 10`).
const PIER_HALF: f64 = 10.0;
/// The eave return's own reach (html line 221, `RET = 16`).
const RET: f64 = 16.0;
/// The clearance round a joint block's corner (html line 226, `v - 4`).
const JOINT_CLEAR: f64 = 4.0;
/// The clearance round a rig column's corner, its fixture's (html line 228, `v - 10`).
const COLUMN_CLEAR: f64 = 10.0;
/// The bay face's tags in the ring, replacing its one main edge (html line 239).
const BAY_TAGS: [EdgeTag; 5] = [
    EdgeTag::Main,
    EdgeTag::Return,
    EdgeTag::Open,
    EdgeTag::Return,
    EdgeTag::Main,
];

/// `stadiumBay(key, poly)`'s result: the drum face, its bays, the stretch the envelope takes, the returns, the
/// junction bay and the collar's ring (bay counts and indices are the study's numbers, kept as floats).
#[derive(Clone, Debug, PartialEq)]
pub struct StadiumBay {
    /// The drum face's edge index in `poly` (`i`).
    pub i: usize,
    /// The face's pier bays (`n`).
    pub n: f64,
    /// The pier the near return stands at (`j0`).
    pub j0: f64,
    /// The pier the far return stands at (`j1`).
    pub j1: f64,
    /// The junction bay's near jamb pier (`ja`).
    pub ja: f64,
    /// The junction bay's far jamb pier (`jb`).
    pub jb: f64,
    /// The start of the stretch the envelope takes (`h0`; infinity when none).
    pub h0: f64,
    /// Its end (`h1`; minus infinity when none).
    pub h1: f64,
    /// The near return's position along the face (`ur0`).
    pub ur0: f64,
    /// The far return's (`ur1`).
    pub ur1: f64,
    /// The junction bay's start (`r0`).
    pub r0: f64,
    /// Its end (`r1`).
    pub r1: f64,
    /// The collar's ring: [`StadiumBay::o`] with the face's returns and open run (`ring`).
    pub ring: Poly,
    /// The collar's outline, `poly` 25 proud (`O`).
    pub o: Poly,
}

/// `stadiumBay(key, poly)`: where a tower's collar on `poly` meets the stadium.
pub fn stadium_bay(data: &SiteData, key: StudyTower, poly: &Poly) -> Result<StadiumBay> {
    let env = SiteEnv::new(data, key)?;
    let g = &data.stadium;
    let fs = edges(poly);
    let rl = env.local(g.root);
    let mut face: Option<&Edge> = None;
    let mut best = f64::NEG_INFINITY;
    for e in &fs {
        let m = fpt(e, e.l / GRID_SIDES, 0.0);
        let (dx, dz) = (rl[0] - m[0], rl[1] - m[1]);
        let q = (e.n[0] * dx + e.n[1] * dz) / js_hypot(&[dx, dz]);
        if e.tag == EdgeTag::Main && q > best {
            best = q;
            face = Some(e);
        }
    }
    let f = face.ok_or_else(|| FacadeError::UnknownKey {
        table: FACES_TABLE,
        key: EdgeTag::Main.letter().to_string(),
    })?;
    let u_of = |p: Pt| (p[0] - f.a[0]) * f.e[0] + (p[1] - f.a[1]) * f.e[1];
    let (mut h0, mut h1) = (f64::INFINITY, f64::NEG_INFINITY);
    let mut u = 0.0;
    while u <= f.l {
        let mut d = REACH_FROM;
        while d <= REACH {
            let p = fpt(f, u, d);
            if env.hits(p[0], p[1], 0.0, SEARCH_TOP)? {
                h0 = h0.min(u);
                h1 = h1.max(u);
                break;
            }
            d += REACH_STEP;
        }
        u += ALONG_STEP;
    }
    let n = MIN_BAYS.max(js_round(f.l / BAY));
    let at = |j: f64| f.l * j / n;
    let (mut j0, mut j1) = (0.0, n);
    let mut j = 0.0;
    while j <= n {
        if at(j) + PIER_HALF + RET <= h0 {
            j0 = j;
        }
        j += 1.0;
    }
    let mut j = n;
    while j >= 0.0 {
        if at(j) - PIER_HALF - RET >= h1 {
            j1 = j;
        }
        j -= 1.0;
    }
    let (mut q0, mut q1) = (f64::INFINITY, f64::NEG_INFINITY);
    let joints = g.joints.get(key.as_str()).ok_or_else(|| FacadeError::UnknownKey {
        table: JOINTS_TABLE,
        key: key.as_str().to_owned(),
    })?;
    for pp in joints {
        let v = u_of(env.local(*pp));
        q0 = q0.min(v - JOINT_CLEAR);
        q1 = q1.max(v + JOINT_CLEAR);
    }
    let columns = g.columns.get(key.as_str()).ok_or_else(|| FacadeError::UnknownKey {
        table: COLUMNS_TABLE,
        key: key.as_str().to_owned(),
    })?;
    for cc in columns {
        for pp in [[cc[0], cc[2]], [cc[0], cc[3]], [cc[1], cc[2]], [cc[1], cc[3]]] {
            let v = u_of(env.local(pp));
            q0 = q0.min(v - COLUMN_CLEAR);
            q1 = q1.max(v + COLUMN_CLEAR);
        }
    }
    let (mut ja, mut jb) = (j0 + 1.0, j1 - 1.0);
    let mut j = j0 + 1.0;
    while j < j1 {
        if at(j) + PIER_HALF <= q0 {
            ja = j;
        }
        j += 1.0;
    }
    let mut j = j1 - 1.0;
    while j > j0 {
        if at(j) - PIER_HALF >= q1 {
            jb = j;
        }
        j -= 1.0;
    }
    let (ur0, ur1) = (at(j0) + PIER_HALF, at(j1) - PIER_HALF);
    let o = offset(poly, Offset::Uniform(PROUD));
    let mut ring = Poly::default();
    for (i, p) in o.pts.iter().enumerate() {
        ring.pts.push(*p);
        if i == f.i {
            ring.pts.extend([
                fpt(f, ur0, PROUD),
                fpt(f, ur0, RETURN_BACK),
                fpt(f, ur1, RETURN_BACK),
                fpt(f, ur1, PROUD),
            ]);
            ring.tags.extend(BAY_TAGS);
        } else {
            ring.tags.push(o.tag(i));
        }
    }
    Ok(StadiumBay {
        i: f.i,
        n,
        j0,
        j1,
        ja,
        jb,
        h0,
        h1,
        ur0,
        ur1,
        r0: at(ja) + PIER_HALF,
        r1: at(jb) - PIER_HALF,
        ring,
        o,
    })
}
