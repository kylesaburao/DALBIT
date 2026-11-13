//! The study's park as the park page reads it: SKY GATE's park built alone (`study::park::build_park` on an empty
//! tower; the park draws no random numbers and none of its pieces depends on the tower's other drawings), its boxes
//! (`game::park::park_boxes`) and their footprints, tops and walk levels in the park's own frame
//! ([`super::layout::local`]).

use super::layout::local;
use crate::Result;
use crate::game::park::jeongja::Frame as Jeongja;
use crate::game::park::{ParkBox, WALK_SITES, park_boxes};
use crate::study::Tower;
use crate::study::park::build_park;
use crate::study::rng::Lcg;

/// The generator's seed for the park's build: any, since the park draws no random numbers (`study::park`'s module
/// doc).
pub const PARK_SEED: u32 = 0;

/// A park-local rect: x0, y0, x1, y1.
pub type Rect = [f64; 4];

/// The study's park and its boxes.
pub struct Site {
    /// The tower holding only the park.
    pub tower: Tower,
    /// Its boxes, in the sink's order.
    pub boxes: Vec<ParkBox>,
}

impl Site {
    /// SKY GATE's park, built alone.
    pub fn build() -> Result<Self> {
        let mut tower = Tower::default();
        build_park(&mut tower, &mut Lcg(PARK_SEED))?;
        Ok(Self::of(tower))
    }

    /// The park `tower` holds.
    pub fn of(tower: Tower) -> Self {
        let boxes = park_boxes(&tower);
        Self { tower, boxes }
    }

    /// The boxes drawn at `site`.
    pub fn at(&self, site: u32) -> impl Iterator<Item = &ParkBox> {
        self.boxes.iter().filter(move |b| b.site() == site)
    }

    /// The first box drawn at `site`, if any.
    pub fn first(&self, site: u32) -> Option<&ParkBox> {
        self.at(site).next()
    }

    /// The jeongja, when the park has one.
    pub fn jeongja(&self) -> Option<Jeongja> {
        Jeongja::of(&self.tower)
    }

    /// The highest walk surface's top over the park-local plan point (x, y), if any ([`level`]).
    pub fn level(&self, x: f64, y: f64) -> Option<f64> {
        level(&self.boxes, x, y)
    }
}

/// The highest walk surface's top among `boxes` over the park-local plan point (x, y) ([`WALK_SITES`]), if any.
pub fn level(boxes: &[ParkBox], x: f64, y: f64) -> Option<f64> {
    boxes
        .iter()
        .filter(|b| WALK_SITES.contains(&b.site()) && contains(&rect(b), x, y))
        .map(top)
        .reduce(f64::max)
}

/// A box's park-local footprint.
pub fn rect(b: &ParkBox) -> Rect {
    let [x0, y0, _] = local(b.hi);
    let [x1, y1, _] = local(b.lo);
    [x0.min(x1), y0.min(y1), x0.max(x1), y0.max(y1)]
}

/// A box's park-local top.
pub fn top(b: &ParkBox) -> f64 {
    local(b.hi)[2]
}

/// A box's park-local bottom.
pub fn bottom(b: &ParkBox) -> f64 {
    local(b.lo)[2]
}

/// Whether `r` holds the plan point (x, y), its edges included.
pub fn contains(r: &Rect, x: f64, y: f64) -> bool {
    x >= r[0] && x <= r[2] && y >= r[1] && y <= r[3]
}

/// The rect round `rects`, if any.
pub fn bounds<'a>(rects: impl IntoIterator<Item = &'a Rect>) -> Option<Rect> {
    rects
        .into_iter()
        .copied()
        .reduce(|a, b| [a[0].min(b[0]), a[1].min(b[1]), a[2].max(b[2]), a[3].max(b[3])])
}

/// The middle of a rect.
pub fn centre(r: &Rect) -> [f64; 2] {
    [(r[0] + r[2]) / 2.0, (r[1] + r[3]) / 2.0]
}
