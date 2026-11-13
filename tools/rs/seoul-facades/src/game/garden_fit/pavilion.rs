//! The jeongja's fittings (the plan's G4, beside the rebuilt posts and roof of `game::park::jeongja`), as the Sky
//! Garden's pavilion has them (`SkyGarden.pavilion`, `studio/context/skygarden_plan.py`), on the study's floor, posts
//! and centre block, which stay as drawn:
//!
//! - a **lintel** ring under the ceiling on the posts' lines, with a **bracket** under it each way at each post;
//! - a **railing** round the floor on the posts' lines: a top, a middle and a low rail with balusters, open
//!   [`ENTRY`] wide in the middle of the side the stepping stones arrive at;
//! - four **lanterns** hung from the ceiling inside the posts, each a cord, two caps and a lit paper body with a
//!   `GardenLantern` light;
//! - a **tea set** on the centre block (the tea table, as drawn): a tray, a pot and a cup;
//! - four **cushions** round the block, each a Seat facing it, named [`TEA_CUSHIONS`] in order.
//!
//! Sizes are the Sky Garden's at the park's scale ([`PS`]); the rails collide, the rest is decor.

use geom::Vec3;

use super::{FLAGS, Fit, LANTERN_KIND, SOLID, TEA_CUSHIONS, THIN};
use crate::game::RowFlags;
use crate::game::layers::DetailLayer;
use crate::game::park::jeongja::Frame;
use crate::game::park::solids::Local;
use crate::game::park::{ParkBox, park_boxes};
use crate::names::Mat;
use crate::study::PieceTag;
use crate::study::park::{PS, site};

/// The lintel's width and height (`skygarden_plan.py`'s `BEAMS["w"]` and `BEAMS["h"]`).
pub const LINTEL: [f64; 2] = [0.7, 0.9];
/// A bracket's length along its beam, its height and its width (`BEAMS["bracket"]`'s reach, the plate ring's
/// `BEAMS["h2"]` and the bracket's width).
pub const BRACKET: [f64; 3] = [1.2, 0.6, 0.5];
/// The rails' tops over the floor: top, middle, low (`RAILING`'s `top`, `mid`, `low`).
pub const RAIL_TOPS: [f64; 3] = [2.2, 1.2, 0.4];
/// A rail's section (`RAILING["w"]`).
pub const RAIL_W: f64 = 0.3;
/// A baluster's section (`RAILING["baluster"]`).
pub const BALUSTER_W: f64 = 0.25;
/// The balusters' spacing: one and a half of the Sky Garden's (`RAILING["pitch"]`), one baluster the railing's
/// height at each, which keeps the jeongja within the part estimate.
pub const BALUSTER_PITCH: f64 = 1.35;
/// The entry's width, in studs as the Sky Garden's (`RAILING["entry"]`, `studio/Workspace.README.lua` section 24).
pub const ENTRY: f64 = 4.0;
/// A lantern: its body's width and height, a cap's height, the cord's drop from the ceiling and its inset from its
/// post along each ground axis (`skygarden_plan.py`'s `LANTERN`).
pub const LANTERN_W: f64 = 0.9;
pub const LANTERN_H: f64 = 1.3;
pub const LANTERN_CAP: f64 = 0.2;
pub const LANTERN_DROP: f64 = 2.2;
pub const LANTERN_INSET: f64 = 1.6;
/// The tea tray's length, thickness and width, the pot's width and height and the cup's, in studs: a set that sits
/// within the centre block's top.
pub const TRAY: [f64; 3] = [1.6, THIN, 1.0];
pub const POT: [f64; 2] = [0.7, 0.55];
pub const CUP: [f64; 2] = [0.35, 0.25];
/// A floor cushion's side and height, in the garden plan's studs (`skygarden_plan.py`'s `CUSHION`: the house's
/// `Plan.FLOOR_CUSHION` and `Plan.FLOOR_CUSHION_H`, which `tests/garden_constants.rs` reads there), and its gap from
/// the centre block (`CUSHION["gap"]`).
pub const CUSHION: [f64; 2] = [2.4, 0.5];
pub const CUSHION_GAP: f64 = 0.6;

/// A cushion: a Seat players sit on, seen, so it casts its shadow.
const CUSHION_FLAGS: RowFlags = RowFlags {
    collide: true,
    seat: true,
    shadow: true,
};
/// The ground axes (the study's x and z) and up.
const GROUND_AXES: [usize; 2] = [0, 2];

/// The study piece the jeongja's fittings detail, the cushions among them: its floor. Their element is the one at
/// its slot (`super::element_of`).
pub fn host(f: &Frame) -> PieceTag {
    f.floor.tag
}

/// The jeongja's fittings; none on a tower with no jeongja.
pub fn pavilion(fit: &mut Fit<'_>) -> crate::Result<()> {
    let Some(f) = Frame::of(fit.inputs.t) else {
        return Ok(());
    };
    let boxes = park_boxes(fit.inputs.t);
    let host = host(&f);
    let oak = fit.finish(Mat::Oak);
    let [cx, cz] = f.centre;
    let floor = f.floor.top();
    // The posts' centre lines and half width.
    let reach = |k: usize| {
        f.posts
            .iter()
            .map(|p| (p.centre()[k] - [cx, 0.0, cz][k]).abs())
            .fold(0.0, f64::max)
    };
    let (rx, rz) = (reach(0), reach(2));
    let Some(post) = f.posts.first() else { return Ok(()) };
    let hp = (post.hi[0] - post.lo[0]).min(post.hi[2] - post.lo[2]) / 2.0;
    let point = |k: usize, side: f64, along: f64, y: f64| {
        // On the side `side` of ground axis `k`, `along` the other axis from the centre.
        if k == 0 {
            Vec3::new(cx + side * rx, y, cz + along)
        } else {
            Vec3::new(cx + along, y, cz + side * rz)
        }
    };
    let span = |k: usize| if k == 0 { rz } else { rx };

    // The lintel ring under the ceiling, and a bracket under it each way at each post.
    let [lw, lh] = LINTEL.map(|v| v * PS);
    let under = f.ceiling.lo[1];
    for k in GROUND_AXES {
        // The sides of one axis run through the posts; the other axis's stop at the posts' inner faces.
        let half = if k == 0 { span(k) + hp } else { span(k) - hp };
        for side in [-1.0, 1.0] {
            let y = under - lh / 2.0;
            let beam = Local::bar(point(k, side, -half, y), point(k, side, half, y), [lw, lh]);
            if let Some(beam) = beam {
                fit.add(host, beam, oak.clone(), FLAGS, DetailLayer::Fitting)?;
            }
            let [bl, bh, bw] = BRACKET.map(|v| v * PS);
            for end in [-1.0, 1.0] {
                let from = end * (span(k) - hp);
                let y = under - lh - bh / 2.0;
                let bracket = Local::bar(point(k, side, from, y), point(k, side, from - end * bl, y), [bw, bh]);
                if let Some(bracket) = bracket {
                    fit.add(host, bracket, oak.clone(), FLAGS, DetailLayer::Fitting)?;
                }
            }
        }
    }

    // The railing: the entry is the side the stepping stones arrive at.
    let stones: Vec<&ParkBox> = boxes.iter().filter(|b| b.site() == site::STONES).collect();
    let toward = stones.last().map_or([0.0, 0.0, 1.0], |s| {
        let c = s.centre();
        [c[0] - cx, 0.0, c[2] - cz]
    });
    let entry_axis = if toward[0].abs() > toward[2].abs() { 0 } else { 2 };
    let entry_side = toward[entry_axis].signum();
    let (rail_w, bal_w) = (RAIL_W * PS, BALUSTER_W * PS);
    let tops = RAIL_TOPS.map(|v| floor + v * PS);
    for k in GROUND_AXES {
        for side in [-1.0, 1.0] {
            let end = span(k) - hp;
            let runs: Vec<[f64; 2]> = if k == entry_axis && side == entry_side {
                vec![[-end, -ENTRY / 2.0], [ENTRY / 2.0, end]]
            } else {
                vec![[-end, end]]
            };
            for [a, b] in runs {
                if b - a < rail_w {
                    continue;
                }
                for top in tops {
                    let y = top - rail_w / 2.0;
                    if let Some(rail) = Local::bar(point(k, side, a, y), point(k, side, b, y), [rail_w, rail_w]) {
                        fit.add(host, rail, oak.clone(), SOLID, DetailLayer::Fitting)?;
                    }
                }
                // A baluster the railing's height at each station, between the low rail and the top rail.
                let pitch = BALUSTER_PITCH * PS;
                let mut d = a + pitch;
                while d < b - pitch / 2.0 {
                    let (y0, y1) = (tops[2], tops[0] - rail_w);
                    let mid = point(k, side, d, (y0 + y1) / 2.0);
                    let baluster = Local::turned(mid, 0.0, [bal_w, bal_w, y1 - y0]);
                    fit.add(host, baluster, oak.clone(), FLAGS, DetailLayer::Fitting)?;
                    d += pitch;
                }
            }
        }
    }

    // The lanterns, hung from the ceiling inside the posts.
    let paper = fit.finish(Mat::Hanji);
    let (w, h, cap, drop, inset) = (
        LANTERN_W * PS,
        LANTERN_H * PS,
        LANTERN_CAP * PS,
        LANTERN_DROP * PS,
        LANTERN_INSET * PS,
    );
    for p in &f.posts {
        let c = p.centre();
        let (x, z) = (c[0] - (c[0] - cx).signum() * inset, c[2] - (c[2] - cz).signum() * inset);
        let at = |y: f64| Vec3::new(x, y, z);
        let cord = Local::turned(at(under - drop / 2.0), 0.0, [THIN, THIN, drop]);
        fit.add(host, cord, oak.clone(), FLAGS, DetailLayer::Fitting)?;
        let top = under - drop;
        fit.add(
            host,
            Local::turned(at(top - cap / 2.0), 0.0, [w, w, cap]),
            oak.clone(),
            FLAGS,
            DetailLayer::Fitting,
        )?;
        let body = Local::turned(at(top - cap - h / 2.0), 0.0, [w, w, h]);
        if let Some(body) = fit.add(host, body, paper.clone(), FLAGS, DetailLayer::Fitting)? {
            fit.light(body, LANTERN_KIND, "");
        }
        let foot = Local::turned(at(top - cap - h - cap / 2.0), 0.0, [w, w, cap]);
        fit.add(host, foot, oak.clone(), FLAGS, DetailLayer::Fitting)?;
    }

    // The tea set on the centre block, and a cushion on each side of it.
    let block = &f.block;
    let top = block.top();
    let mid = block.centre();
    let [tl, tt, tw] = TRAY;
    let tray = Local::turned(Vec3::new(mid[0], top + tt / 2.0, mid[2]), 0.0, [tl, tw, tt]);
    fit.add(block.tag, tray, oak.clone(), FLAGS, DetailLayer::Fitting)?;
    let on_tray = top + tt;
    let pot = Local::disc(
        Vec3::new(mid[0] - tl / 4.0, on_tray + POT[1] / 2.0, mid[2]),
        POT[0],
        POT[1],
    );
    fit.add(block.tag, pot, fit.finish(Mat::Giwa), FLAGS, DetailLayer::Fitting)?;
    let cup = Local::disc(
        Vec3::new(mid[0] + tl / 4.0, on_tray + CUP[1] / 2.0, mid[2]),
        CUP[0],
        CUP[1],
    );
    fit.add(block.tag, cup, fit.finish(Mat::Hanji), FLAGS, DetailLayer::Fitting)?;
    let fabric = fit.finish(Mat::Canopy);
    let [side, tall] = CUSHION.map(|v| v * PS);
    let half = (block.hi[0] - block.lo[0]).max(block.hi[2] - block.lo[2]) / 2.0;
    let off = half + CUSHION_GAP * PS + side / 2.0;
    for (name, out) in TEA_CUSHIONS.into_iter().zip([Vec3::X, -Vec3::X, Vec3::Z, -Vec3::Z]) {
        let centre = Vec3::new(mid[0], floor + tall / 2.0, mid[2]) + out * off;
        // The sitter faces the table.
        let seat = fit.add(
            host,
            Local::facing(centre, -out, [side, side, tall]),
            fabric.clone(),
            CUSHION_FLAGS,
            DetailLayer::Seat,
        )?;
        if let Some(i) = seat {
            fit.parts[i].name = Some(name);
        }
    }
    fit.mark("G4 jeongja fittings");
    Ok(())
}
