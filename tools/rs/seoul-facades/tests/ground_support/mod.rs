//! The ground level tests' support: the three towers as the port builds them (each from its fixture's `seedStart`,
//! placed on its site) and their ground levels, with the places kept from today's towers read from the committed Towers
//! pages, and the lift lobby's values and the storey rule's from their homes. A test crate using it declares
//! `game_park_support` and `support` beside it.

#![allow(dead_code)]

use std::collections::BTreeMap;
use std::sync::OnceLock;

use kit::Kit;
use pysource::PySource;
use seoul_core::facts::tower_key::TowerKey;
use seoul_facades::game::ground::places::{self, Places};
use seoul_facades::game::ground::{Ground, Inputs, StoreyRule, layout, layout_switched};
use seoul_facades::game::junction::Switch;
use seoul_facades::lower::Placement;
use seoul_facades::names::StudyTower;
use seoul_facades::run::band::page_portal;
use seoul_facades::run::fit::seat_fit;
use seoul_facades::study::Tower;
use seoul_facades::study::gate::build_gate;
use seoul_facades::study::gust::build_gust;
use seoul_facades::study::needle::build_needle;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::site::{SiteData, StadiumBay};

use crate::game_park_support;
use crate::support::{meta, parity, read_json, tower_fixture};

/// The context plan (M_PER_STUD, ALTITUDE_M) and the Towers pages' folder.
pub const CONTEXT_PLAN: &str = "studio/context/context_plan.py";
pub const CONTEXT: &str = "studio/context";
/// `Kit.Lifts.LOWER`: the lower floor's key, its storey.
pub const LOWER: [&str; 2] = ["Lifts", "LOWER"];
/// The checkout's root.
pub fn repo() -> std::path::PathBuf {
    std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// The storey rule from its homes.
pub fn storey() -> StoreyRule {
    let py = PySource::load(&repo(), CONTEXT_PLAN).unwrap();
    let kit = Kit::load(&repo()).unwrap();
    StoreyRule {
        m_per_stud: py.number("M_PER_STUD", &[]).unwrap(),
        lower_storey: kit.str(&LOWER).unwrap().parse().unwrap(),
        altitude_m: py.number("ALTITUDE_M", &[]).unwrap(),
    }
}

/// The places kept from today's towers, read once.
pub fn places() -> &'static BTreeMap<TowerKey, Places> {
    static PLACES: OnceLock<BTreeMap<TowerKey, Places>> = OnceLock::new();
    PLACES.get_or_init(|| places::read_run(&repo(), &repo().join(CONTEXT)).unwrap())
}

/// A tower as the port builds it: its pieces, its collar's bay and its placement on its site.
pub struct Built {
    pub t: Tower,
    pub bay: StadiumBay,
    pub place: Placement,
}

/// The tower built from its fixture's seed and placed on its site.
pub fn built(tower: TowerKey) -> Built {
    let study = StudyTower::of_tower_key(tower);
    let fx = read_json(&tower_fixture(study.as_str()));
    let mut rng = Lcg(parity::seed(&fx, meta::SEED_START));
    let mut t = Tower::new();
    // The run's stage 1: the junction seat fitted to the rig's real column tops (`run::fit`).
    let mut data = SiteData::load().unwrap();
    let portal = page_portal(&repo().join(CONTEXT)).unwrap();
    data.seat_fit = seat_fit(&portal, &data).unwrap().0;
    data.seat_fit.heads = seoul_facades::run::fit::heads(places());
    let cx = seoul_towers::context::TowerContext::load(&repo()).unwrap();
    let forms = seoul_facades::run::place::forms(&cx).unwrap();
    let joints = seoul_facades::run::fit::joints(&cx, &forms).unwrap();
    (data.seat_fit.openings, data.seat_fit.drum) = seoul_facades::run::fit::drum(&cx, &joints);
    let bay = match study {
        StudyTower::Gust => build_gust(&mut t, &mut rng, &data).unwrap(),
        StudyTower::Needle => build_needle(&mut t, &mut rng, &data).unwrap().0,
        StudyTower::Gate => build_gate(&mut t, &mut rng, &data).unwrap(),
    };
    let site = &data.sites[study.as_str()];
    let place = Placement {
        tower,
        centre: site.c,
        yaw_deg: site.yaw,
    };
    Built { t, bay, place }
}

/// The built towers and their ground levels, made once.
pub fn towers() -> &'static BTreeMap<TowerKey, (Built, Ground)> {
    static ALL: OnceLock<BTreeMap<TowerKey, (Built, Ground)>> = OnceLock::new();
    ALL.get_or_init(|| {
        let rule = storey();
        let lobby = game_park_support::values().lobby;
        TowerKey::ALL
            .into_iter()
            .map(|tower| {
                let b = built(tower);
                let inputs = Inputs {
                    places: &places()[&tower],
                    lobby: &lobby,
                    storey: &rule,
                };
                let g = layout(&b.t, &b.bay, &b.place, &inputs).unwrap();
                (tower, (b, g))
            })
            .collect()
    })
}

/// The tower's ground level.
pub fn ground(tower: TowerKey) -> &'static Ground {
    &towers()[&tower].1
}

/// The tower's ground level with the move's junction `glazing` given (`layout_switched`), not the shipped switch's;
/// made at each call.
pub fn ground_switched(tower: TowerKey, glazing: Switch) -> Ground {
    let (b, _) = &towers()[&tower];
    let rule = storey();
    let lobby = game_park_support::values().lobby;
    let inputs = Inputs {
        places: &places()[&tower],
        lobby: &lobby,
        storey: &rule,
    };
    layout_switched(&b.t, &b.bay, &b.place, &inputs, glazing).unwrap()
}
