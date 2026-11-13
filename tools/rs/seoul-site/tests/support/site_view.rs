//! The real repo's [`SiteView`] with no graph run, for the packages' oracle tests (pull it in with
//! `#[path = "support/site_view.rs"] mod site_view;`): S1's layer 1 facts (`inputs::*::from_repo`), S2's footprints
//! over the Python's placed forms (seoul-towers' committed dump), then the primaries as their builds make them (each
//! opening, head, the frame, the plate), assembled by [`SiteView::assemble`].
#![allow(clippy::unwrap_used, clippy::expect_used, dead_code)]

use std::path::{Path, PathBuf};

use geom::Vec2;
use kit::Kit;
use seoul_core::consts::kit_refs::SEAM_W_PATH;
use seoul_core::consts::seat::set;
use seoul_core::facts::form::{Block, FaceKind, PlacedForm, Shape};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::{Archive, Frames};
use seoul_site::facts::{Footprint, Head, PlateOpening};
use seoul_site::inputs;
use seoul_site::names::ids::{HEADS, OPENINGS};
use seoul_site::primaries::footprint::footprint;
use seoul_site::primaries::frame::{FrameInputs, frame};
use seoul_site::primaries::head::{head, solids};
use seoul_site::primaries::opening::opening;
use seoul_site::primaries::plate::cuts;
use seoul_site::primaries::view::{SiteView, ViewInputs};
use serde_json::Value as Json;

/// The Python's placed forms.
pub const FORMS: &str = "tools/rs/seoul-towers/tests/fixtures/form_joints.json";

/// The repo root.
pub fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn pt(v: &Json) -> Vec2 {
    Vec2::new(v[0].as_f64().unwrap(), v[1].as_f64().unwrap())
}

fn pts(v: &Json) -> Vec<Vec2> {
    v.as_array().unwrap().iter().map(pt).collect()
}

fn shape(v: &Json) -> Shape {
    let kinds = v["kinds"]
        .as_array()
        .unwrap()
        .iter()
        .map(|k| match k.as_str().unwrap() {
            "main" => FaceKind::Main,
            _ => FaceKind::Chamfer,
        })
        .collect();
    Shape {
        points: pts(&v["points"]),
        kinds,
    }
}

/// The Python's placed form of `t` from the dump.
pub fn form(dump: &Json, t: TowerKey) -> PlacedForm {
    let w = &dump["towers"][t.key()];
    PlacedForm {
        centre: pt(&w["centre"]),
        bearing_deg: w["bearing"].as_f64().unwrap(),
        blocks: w["form"]["blocks"]
            .as_array()
            .unwrap()
            .iter()
            .map(|b| Block {
                bottom: shape(&b["bottom"]),
                top: shape(&b["top"]),
                z0: b["z0"].as_f64().unwrap(),
                z1: b["z1"].as_f64().unwrap(),
            })
            .collect(),
        collar: (w["collar"][0].as_f64().unwrap(), w["collar"][1].as_f64().unwrap()),
        collar_outline: w["collar_outline"].as_array().unwrap().iter().map(pts).collect(),
    }
}

/// The footprints, in `TOWER_NAMES` order.
pub fn footprints(repo: &Path) -> Vec<Footprint> {
    let dump: Json = serde_json::from_str(&std::fs::read_to_string(repo.join(FORMS)).unwrap()).unwrap();
    let archive = Archive::load(repo).unwrap();
    let ctx = Frames::load(repo).unwrap();
    let kit = Kit::load(repo).unwrap();
    let s = set(kit.number(&SEAM_W_PATH).unwrap());
    TowerKey::ALL
        .into_iter()
        .map(|t| footprint(t, &form(&dump, t), &archive, &ctx, s).unwrap())
        .collect()
}

/// The layer 1 and 2 facts of the repo, as the builds make them.
pub fn view_inputs(repo: &Path) -> ViewInputs {
    view_inputs_on(repo, footprints(repo))
}

/// The layer 1 and 2 facts of the repo on the footprints `footprints` (in `TOWER_NAMES` order).
pub fn view_inputs_on(repo: &Path, footprints: Vec<Footprint>) -> ViewInputs {
    let district = inputs::district::from_repo(repo).unwrap();
    let block = inputs::district_block::from_repo(repo).unwrap();
    let archive = inputs::archive::from_repo(repo).unwrap();
    let below: Vec<PlateOpening> = inputs::openings::from_repo(repo).unwrap();
    let openings: Vec<Option<PlateOpening>> = OPENINGS
        .into_iter()
        .map(|o| opening(o, &below, &archive, &district, &block, &footprints).unwrap())
        .collect();
    let solid = solids(&footprints, &archive.columns);
    let heads: Vec<Option<Head>> = HEADS
        .into_iter()
        .map(|h| {
            let k = OPENINGS.iter().position(|o| *o == h).unwrap();
            openings[k].as_ref().map(|o| head(o, &solid, district.joint).unwrap())
        })
        .collect();
    let built: Vec<Head> = heads.iter().flatten().cloned().collect();
    let (frame, _) = frame(&FrameInputs {
        district: &district,
        block: &block,
        archive: &archive,
        openings: &below,
        footprints: &footprints,
        columns: &archive.columns,
        heads: &built,
    })
    .unwrap();
    let plate = cuts(&block, &below);
    ViewInputs {
        district,
        block,
        archive,
        frame,
        plate,
        footprints,
        openings,
        heads,
    }
}

/// The repo's [`SiteView`].
pub fn site_view(repo: &Path) -> SiteView {
    SiteView::assemble(view_inputs(repo)).unwrap()
}
