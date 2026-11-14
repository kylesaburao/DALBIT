//! The two bays' frames to the plan. The page draws each bay in its tower's own frame with heights over a datum:
//!
//! - [`Bay::Moonlight`]: J's frame (x east, z south; `game::junction::frame`), y over GUST's junction floor
//!   (`keep::JUNCTION_FLOOR`, the street's 2,000);
//! - [`Bay::SkyGarden`]: SKY GATE's study frame (x along the park's guard, z out toward GUST; `lower::Placement`), y
//!   over the park's datum (`study::park::PY`).
//!
//! A part's axes are taken in the page's frame, (x, y up, z), where `x × y = z`, as the hall's are in J
//! (`game::hall::frame`), and go to the plan by each frame's vector map, which keeps their hand.

use geom::Vec3;
use seoul_core::facts::tower_key::TowerKey;

use crate::game::junction::frame as junction;
use crate::keep::JUNCTION_FLOOR;
use crate::lower::Placement;
use crate::study::park::PY;

/// One of the two bays.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum Bay {
    /// MOONLIGHT's, on GUST's south face.
    Moonlight,
    /// The Sky Garden's, on SKY GATE's park ledge.
    SkyGarden,
}

impl Bay {
    /// Both, in the order their elements are numbered.
    pub const ALL: [Self; 2] = [Self::Moonlight, Self::SkyGarden];

    /// The tower whose run builds it.
    #[must_use]
    pub const fn tower(self) -> TowerKey {
        match self {
            Self::Moonlight => TowerKey::Gust,
            Self::SkyGarden => TowerKey::SkyGate,
        }
    }

    /// The bay of a tower; `None` for a tower with none.
    #[must_use]
    pub fn of_tower(tower: TowerKey) -> Option<Self> {
        Self::ALL.into_iter().find(|b| b.tower() == tower)
    }

    /// The page's height datum: studs over the street of its y = 0.
    #[must_use]
    pub const fn datum(self) -> f64 {
        match self {
            Self::Moonlight => JUNCTION_FLOOR,
            Self::SkyGarden => PY,
        }
    }

    /// A point of the page's frame in plan space.
    #[must_use]
    pub fn point(self, place: &Placement, p: [f64; 3]) -> Vec3 {
        let q = [p[0], p[1] + self.datum(), p[2]];
        match self {
            Self::Moonlight => junction::point(place, q),
            Self::SkyGarden => place.point(q),
        }
    }

    /// A direction of the page's frame in plan space.
    #[must_use]
    pub fn vector(self, place: &Placement, v: [f64; 3]) -> Vec3 {
        match self {
            Self::Moonlight => junction::vector(place, v),
            Self::SkyGarden => place.vector(v),
        }
    }
}
