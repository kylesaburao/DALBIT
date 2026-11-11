//! The towers' nodes on the repo's archive, Kit and context_plan: what must hold whatever the oracle says. The pads
//! match the Python's arithmetic (run with the standard library alone), each collar stands clear of the joint line and
//! would cross it `PLACE_TOL` nearer, the pad swap puts GUST at GalleryC and SKY GATE at GalleryB, and each record
//! keeps the joint's shape; each placed centre, rounded to the pages' places, is the committed Towers page's
//! (`studio/context/SeoulPlanTowers.luau`'s `towers` record, the Python's last run). Prints each placement
//! (`cargo test -- --nocapture`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use geom::Vec2;
use seoul_core::consts::stadium::{GALLERIES, GALLERY_A, GALLERY_B, GALLERY_C};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::pyround;
use seoul_towers::drum_line::{angle_of, archive_dir, clearance, wrap};
use seoul_towers::joint_line::joint_line;
use seoul_towers::place::{FACADE_DIGITS, PLACE_TOL, archive_centre};
use seoul_towers::towers::ALL;

/// The committed Towers page.
const TOWERS_PAGE: &str = "studio/context/SeoulPlanTowers.luau";

/// The `towers` record's opening line in the Towers page.
const TOWERS_RECORD: &str = "\n\t\ttowers = {";

/// The `centre = { x = .., y = .. }` after `key = "<key>"` in the Towers page's `towers` record.
fn committed_centre(page: &str, key: &str) -> (f64, f64) {
    let record = &page[page.find(TOWERS_RECORD).unwrap()..];
    let rest = &record[record.find(&format!("key = \"{key}\"")).unwrap()..];
    let value = |name: &str| -> f64 {
        let field = format!("\t{name} = ");
        let from = rest.find(&field).unwrap() + field.len();
        let text: String = rest[from..].chars().take_while(|c| *c != ',' && *c != '\n').collect();
        text.trim().parse().unwrap()
    };
    (value("x"), value("y"))
}

/// The pads' archive centres, from the chunks' ndjson by `json` and the Python's rounding (`python3 -I`, M_PER_STUD
/// 0.3 and ROOT_XY): `round(sum(round(x, 3)) / n, 3)` per axis.
const PADS: [(TowerKey, (f64, f64)); 3] = [
    (TowerKey::Needle, (2183.333, -200.0)),
    (TowerKey::Gust, (1458.333, 218.579)),
    (TowerKey::SkyGate, (1458.333, -618.579)),
];

#[test]
fn the_towers_place_against_the_joint_line_and_meet_their_galleries() {
    let built = support::build();
    let ctx = built.cx.frame;
    for (key, (x, y)) in PADS {
        let pad = built.cx.pad(key).unwrap();
        assert_eq!(
            archive_centre(&ctx, &pad.base_m).unwrap(),
            Vec2::new(x, y),
            "{key:?}'s pad"
        );
    }
    let line = joint_line(&ctx, built.cx.coplanar_set.value);
    let page = std::fs::read_to_string(support::repo().join(TOWERS_PAGE)).unwrap();
    for key in ALL {
        let form = &built.forms[&key];
        let (x, y) = committed_centre(&page, key.key());
        let rounded = (
            pyround(form.centre.x, FACADE_DIGITS),
            pyround(form.centre.y, FACADE_DIGITS),
        );
        assert_eq!(rounded, (x, y), "{key:?}'s centre against {TOWERS_PAGE}");
        println!(
            "{key:?}: centre ({:?}, {:?}) bearing {:?}, collar {:?}, {} blocks",
            form.centre.x,
            form.centre.y,
            form.bearing_deg,
            form.collar,
            form.blocks.len()
        );
        assert!(
            clearance(&form.collar_outline[0], &line.points) > 0.0,
            "{key:?} crosses the line"
        );
        let r = PLACE_TOL;
        let (ex, ey) = (form.bearing_deg.to_radians().cos(), form.bearing_deg.to_radians().sin());
        let nearer: Vec<Vec2> = form.collar_outline[0]
            .iter()
            .map(|p| Vec2::new(p.x - r * ex, p.y - r * ey))
            .collect();
        assert_eq!(clearance(&nearer, &line.points), 0.0, "{key:?} isn't against the line");

        let record = &built.joints[&key];
        let gallery = GALLERIES
            .iter()
            .min_by(|a, b| {
                let off = |deg: f64| wrap(angle_of(&ctx, record.centre) - archive_dir(&ctx, deg)).abs();
                off(a.deg).total_cmp(&off(b.deg))
            })
            .unwrap();
        let want = match key {
            TowerKey::Needle => GALLERY_A,
            TowerKey::Gust => GALLERY_C,
            TowerKey::SkyGate => GALLERY_B,
        };
        assert_eq!(gallery.key, want, "{key:?}'s gallery");
        assert_eq!(record.arch.is_some(), key != TowerKey::Needle);
        assert_eq!(record.terrace.z, form.collar.1);
        assert_eq!(record.ring.top_z, built.cx.lobby_top.value);
        assert_eq!(form.collar_outline.len(), 1, "{key:?}: one collar outline at grade");
        assert_eq!(record.ring.outline, form.collar_outline[0]);
        assert!(record.face.len() >= 2 && record.crescent.len() > record.face.len());
        assert!(
            record.gaps.iter().all(|g| *g >= 0.0),
            "{key:?}'s gaps {:?}",
            record.gaps
        );
    }
    assert_eq!(built.forms[&TowerKey::Needle].blocks.len(), 20);
    assert_eq!(built.forms[&TowerKey::Gust].blocks.len(), 4);
    assert_eq!(built.forms[&TowerKey::SkyGate].blocks.len(), 5);
}
