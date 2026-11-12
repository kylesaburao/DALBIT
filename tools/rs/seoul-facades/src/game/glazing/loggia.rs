//! W4: the loggias' balconies. The study draws a balcony as a slab, one rail bar and, half the time, a hanji screen,
//! between two side posts (`study::pieces::recess::loggia`); this adds, per balcony, in the posts' and slabs' own
//! finish:
//!
//! - **the balustrade infill:** an opaque panel under the rail, from the slab's top to the coplanar set under the
//!   rail, between the posts, [`INFILL_T`] thick on the rail's line;
//! - **the slab-edge fascia:** a downstand under the slab's front edge, between the posts, inside the recess;
//! - **the door frame**, where the balcony has no hanji: two jambs and a head against the recess's back, the door's
//!   place along the balcony drawn per balcony ([`seed`]); none where it would not fit between the posts or under
//!   the posts' top.
//!
//! The balconies are read from the built pieces: at each site, in call order, a dark box followed by a rail is a slab
//! with its rail (a hanji next is its screen), and the two dark boxes that close a `loggia` call are its posts.
//! Everything is placed in the slab's own frame, so it sits inside the recess the slab fills.

use seoul_core::finishes::FinishKey;

use super::pieces::{HALF, StudyBox, by_helper, follows};
use super::seed::{Use, between, generator};
use super::sink::{Item, Sink};
use crate::lower::finish::finish;
use crate::names::{Helper, Mat};
use crate::study::poly::F;

/// The infill's thickness, studs.
const INFILL_T: f64 = 0.3;
/// The fascia's drop below the slab, its thickness and its front's distance inside the slab's front, studs.
const FASCIA_DROP: f64 = 0.6;
const FASCIA_T: f64 = 0.3;
const FASCIA_IN: f64 = 0.1;
/// The door's width, studs, and its height as a share of a floor.
const DOOR_W: f64 = 5.0;
const DOOR_FLOOR_SHARE: f64 = 0.6;
/// The door frame's members: their width and depth, and their back's distance out from the recess's back, studs.
const FRAME_M: f64 = 0.5;
const FRAME_T: f64 = 0.4;
const FRAME_BACK: f64 = 0.1;
/// The least clear balcony either side of a door frame, studs.
const DOOR_SIDE: f64 = 0.5;
/// A `loggia` call's side posts.
const POSTS: usize = 2;

/// One balcony as built.
#[derive(Clone, Copy, Debug)]
struct Balcony {
    /// The slab.
    slab: StudyBox,
    /// The rail.
    rail: StudyBox,
    /// Whether it has a hanji screen.
    hanji: bool,
}

/// The loggias of `boxes` (a `Loggia` helper's boxes in each site's call order): each call's balconies with its two
/// posts.
fn loggias_of(boxes: &[StudyBox]) -> Vec<(Vec<Balcony>, [StudyBox; POSTS])> {
    let mut out = Vec::new();
    let mut balconies: Vec<Balcony> = Vec::new();
    let mut posts: Vec<StudyBox> = Vec::new();
    let mut i = 0;
    while i < boxes.len() {
        let b = boxes[i];
        let rail = boxes.get(i + 1).filter(|r| r.mat == Mat::Rail && follows(&b, r));
        match (b.mat, rail) {
            (Mat::Dark, Some(rail)) => {
                let hanji = boxes
                    .get(i + 2)
                    .is_some_and(|h| h.mat == Mat::Hanji && follows(rail, h));
                balconies.push(Balcony {
                    slab: b,
                    rail: *rail,
                    hanji,
                });
                i += if hanji { 3 } else { 2 };
            }
            (Mat::Dark, None) => {
                posts.push(b);
                if let [a, z] = posts[..] {
                    out.push((std::mem::take(&mut balconies), [a, z]));
                    posts.clear();
                }
                i += 1;
            }
            _ => i += 1,
        }
    }
    out
}

/// Every loggia balcony's infill, fascia and door frame.
pub fn loggias(sink: &mut Sink<'_>) {
    let inputs = sink.inputs;
    let steel = finish(Mat::Dark, inputs.place.tower);
    let boxes: Vec<StudyBox> = by_helper(inputs.t, Helper::Loggia)
        .into_iter()
        .filter(StudyBox::upright)
        .collect();
    for (balconies, posts) in loggias_of(&boxes) {
        for b in &balconies {
            balcony(sink, b, &posts, &steel);
        }
    }
}

/// One balcony's parts, between `posts`.
fn balcony(sink: &mut Sink<'_>, b: &Balcony, posts: &[StudyBox; POSTS], steel: &FinishKey) {
    let inputs = sink.inputs;
    let Some(slot) = b.slab.slot(inputs.map) else {
        return;
    };
    let set = inputs.coplanar.set;
    let basis = b.slab.basis(inputs.place);
    let [w, slab_h, rec] = b.slab.size;
    // The posts stand centred on the balcony's ends, half of each inside it.
    let clear = w - posts[0].size[0];
    let top = slab_h / HALF;
    let [_, rail_y, rail_d] = b.slab.local(b.rail.centre);
    let under_rail = rail_y - b.rail.size[1] / HALF - set;
    let mut add = |c: [f64; 3], s: [f64; 3]| sink.add(Item::Loggia, &slot, basis.boxed(c, s), steel, b.slab.tag);
    add(
        [0.0, (top + under_rail) / HALF, rail_d],
        [clear, under_rail - top, INFILL_T],
    );
    add(
        [0.0, -top - FASCIA_DROP / HALF, rec / HALF - FASCIA_IN - FASCIA_T / HALF],
        [clear, FASCIA_DROP, FASCIA_T],
    );
    if b.hanji {
        return;
    }
    let door_h = F * DOOR_FLOOR_SHARE;
    let post_top = posts
        .iter()
        .map(|p| b.slab.local(p.centre)[1] + p.size[1] / HALF)
        .fold(f64::INFINITY, f64::min);
    let play = clear / HALF - DOOR_W / HALF - FRAME_M - DOOR_SIDE;
    if play < 0.0 || top + door_h + FRAME_M > post_top - set {
        return;
    }
    let mut rng = generator(Use::Door, &b.slab.tag, [0, 0]);
    let u = between(&mut rng, -play, play);
    let d = -rec / HALF + FRAME_BACK + FRAME_T / HALF;
    let jamb = DOOR_W / HALF + FRAME_M / HALF;
    for side in [-jamb, jamb] {
        add([u + side, top + door_h / HALF, d], [FRAME_M, door_h, FRAME_T]);
    }
    add(
        [u, top + door_h + FRAME_M / HALF, d],
        [DOOR_W + FRAME_M * HALF, FRAME_M, FRAME_T],
    );
}
