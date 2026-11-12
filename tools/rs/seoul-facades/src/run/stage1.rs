//! Stage 1 for the run (the plan's section 3 item 1): the study's one random sequence from its start, the lit-room
//! textures first, then the towers in the study's build order, each from the seed the one before leaves. A tower's start
//! seed is this stage's output, and it keys every element of the tower in the cache.

use crate::Result;
use crate::names::StudyTower;
use crate::study::Tower;
use crate::study::gate::build_gate;
use crate::study::gust::build_gust;
use crate::study::needle::build_needle;
use crate::study::rng::Lcg;
use crate::study::rooms::{RoomGrid, lit_textures};
use crate::study::site::{SiteData, StadiumBay};

/// One tower built by stage 1.
#[derive(Clone, Debug)]
pub struct Built {
    /// The tower.
    pub tower: StudyTower,
    /// The seed its build started from.
    pub seed: u32,
    /// Its pieces and primitive records.
    pub t: Tower,
    /// Where its collar meets the stadium, as its builder returns it (the ground level's input).
    pub bay: StadiumBay,
}

/// Stage 1's output: the lit-room grids and the three towers in build order.
#[derive(Clone, Debug)]
pub struct Stage1 {
    /// The three lit-room textures' cells.
    pub grids: [RoomGrid; 3],
    /// The towers, in [`StudyTower::BUILD_ORDER`].
    pub towers: Vec<Built>,
}

impl Stage1 {
    /// The tower built for `tower`.
    pub fn tower(&self, tower: StudyTower) -> Option<&Built> {
        self.towers.iter().find(|b| b.tower == tower)
    }
}

/// Runs stage 1 from the study's start seed with the site data `data`.
pub fn build(data: &SiteData) -> Result<Stage1> {
    let mut rng = Lcg::new();
    let grids = lit_textures(&mut rng);
    let mut towers = Vec::with_capacity(StudyTower::BUILD_ORDER.len());
    for tower in StudyTower::BUILD_ORDER {
        let seed = rng.seed();
        let mut t = Tower::new();
        let bay = match tower {
            StudyTower::Gate => build_gate(&mut t, &mut rng, data)?,
            StudyTower::Gust => build_gust(&mut t, &mut rng, data)?,
            StudyTower::Needle => build_needle(&mut t, &mut rng, data)?.0,
        };
        towers.push(Built { tower, seed, t, bay });
    }
    Ok(Stage1 { grids, towers })
}
