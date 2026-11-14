//! The sky car's bays (`game::skycar`, brief 68 items 77 to 80) built on GUST and SKY GATE as stage 1 builds them,
//! with the switch on, against no fixed rows:
//!
//! - **Off is nothing:** with the switch off, no rows, marks or tablet place.
//! - **Part for part:** every page part makes its rows (a box, a turned box, a cylinder, a ring one; a taper two; a cut
//!   slab its pieces; a text none), each in its group's element; then the markers and the stand box.
//! - **Rings:** each of the page's rings is one ring row with its bore, 137 in all (22 a pad, 23 the arrival pad's, and
//!   the three stools' foot rings).
//! - **The runtime's names:** three pads a bay, each an Attachment tagged `Kit.SkyCar.Names.PadTag` with its bay's key
//!   and name and its role (two Home, one Arrival); the 48 pad lights a bay, each a LED tagged
//!   `Kit.SkyCar.PadLightTag` with its bay, its pad's role and its pad's number; on MOONLIGHT's bay the stand's and the
//!   bar's staff posts and the desk site; and one stand box a bay, tagged `Kit.Updraft.StandTag`, its extent the one
//!   agreed with the updraft's owner.
//! - **The bar's tablet place:** on the counter top, its seats the three stools' Seats, each named.
//! - **The bar's stools:** each leather top collides and is no Seat; its Seat is an invisible upright box in it,
//!   `Kit.Detail.SEAT_T` thick with its top on the leather's top, the leather's diameter square, looking at the
//!   counter (the opposite of the tablet place's side), so a sitter sits upright facing the counter.
//! - **The lounge's Seats:** each flat oatmeal cushion of MOONLIGHT's lounge is a Seat looking at the lounge's low
//!   table across the plan's dominant axis, so an armchair's sitter faces the way the chair does (in, toward the table),
//!   as a sofa's already did.
//! - **The signs:** each text on its plate.
//!
//! Run: `CARGO_BUILD_JOBS=2 cargo test -p seoul-facades --test game_skycar` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod game_park_support;
mod ground_support;
mod support;

use geom::Vec3;
use ground_support::{built, repo};
use kit::Kit;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::AttrValue;
use seoul_facades::game::junction::Switch;
use seoul_facades::game::park::seats::SEAT_FINISH;
use seoul_facades::game::skycar::frame::Bay;
use seoul_facades::game::skycar::marks::BAR_STOOLS;
use seoul_facades::game::skycar::parts::finish_key;
use seoul_facades::game::skycar::table::{Finish, Shape, group, table};
use seoul_facades::game::skycar::values::Values;
use seoul_facades::game::skycar::{BaysInputs, BaysOut, bays};
use seoul_facades::lower::Coplanar;
use seoul_facades::lower::solid::Solid;

/// The page's rings: 22 a pad (the touchdown ring, the number ring, 16 light bezels and four set-down rings), one more
/// on each Arrival pad, and the bar's three stools' foot rings.
const RINGS: usize = 137;
/// A bay's pad lights: 16 a pad.
const PAD_LIGHTS: usize = 48;
/// The stand boxes' extents agreed with the updraft's owner (sky-car-updraft, 2026-11-13), the page's frame: x from,
/// x to, z from, z to, top.
const MOONLIGHT_STAND: [f64; 5] = [79.55, 178.45, 185.0, 245.45, 32.6];
/// See [`MOONLIGHT_STAND`].
const SKY_GARDEN_STAND: [f64; 5] = [0.75, 99.25, 108.2, 186.75, 0.9];
/// Lengths computed two ways agree this closely.
const CLOSE: f64 = 1e-3;

fn values() -> &'static Values {
    static V: std::sync::OnceLock<Values> = std::sync::OnceLock::new();
    V.get_or_init(|| Values::read(&Kit::load(&repo()).unwrap(), &repo()).unwrap().0)
}

fn bay_out(tower: TowerKey, on: Switch) -> BaysOut {
    let b = built(tower);
    let kit = Kit::load(&repo()).unwrap();
    let coplanar = Coplanar::read(&kit).unwrap().0;
    bays(&BaysInputs {
        bays: on,
        t: &b.t,
        tower,
        place: &b.place,
        fixed: &[],
        coplanar,
        values: Some(values()),
    })
    .unwrap()
}

fn text(v: &AttrValue) -> &str {
    match v {
        AttrValue::Str(s) => s,
        _ => panic!("not a string: {v:?}"),
    }
}

#[test]
fn off_is_nothing() {
    for tower in [TowerKey::Gust, TowerKey::SkyGate] {
        assert_eq!(bay_out(tower, Switch::Off), BaysOut::default());
    }
}

#[test]
fn each_bay_is_its_page_part_for_part_with_its_runtime_names() {
    let t = table().unwrap();
    let v = values();
    let mut rings = 0;
    for bay in Bay::ALL {
        let out = bay_out(bay.tower(), Switch::On);
        let page = match bay {
            Bay::Moonlight => &t.moonlight,
            Bay::SkyGarden => &t.sky_garden,
        };
        let names = match bay {
            Bay::Moonlight => &v.moonlight,
            Bay::SkyGarden => &v.sky_garden,
        };
        let texts = page
            .parts
            .iter()
            .filter(|p| matches!(p.shape, Shape::Text { .. }))
            .count();
        let marks: Vec<_> = out.marks.values().collect();
        let attachments: Vec<_> = marks.iter().flat_map(|m| &m.attachments).collect();
        let markers = attachments.len() + 1;
        let rows: usize = out.out.rows.values().map(Vec::len).sum();
        let pieces: usize = page
            .parts
            .iter()
            .map(|p| match p.shape {
                Shape::Text { .. } => 0,
                Shape::Taper { .. } => 2,
                _ => 1,
            })
            .sum();
        let cut_extra = rows - markers - pieces;
        println!("{bay:?}: {rows} rows ({pieces} of the page's parts, {cut_extra} more from cuts, {markers} markers)");
        assert!(rows >= pieces + markers, "{bay:?}: every page part makes its rows");
        assert_eq!(
            out.out.signs.values().map(Vec::len).sum::<usize>(),
            texts,
            "{bay:?}: a sign a text"
        );
        rings += marks.iter().map(|m| m.bores.len()).sum::<usize>();
        // The pads.
        let pads: Vec<_> = attachments.iter().filter(|a| a.tags == [v.pad_tag.clone()]).collect();
        assert_eq!(pads.len(), page.opt.pads.len(), "{bay:?}: a pad Attachment a pad");
        for (k, a) in pads.iter().enumerate() {
            let attr = |name: &str| a.attrs.iter().find(|(n, _)| n == name).map(|(_, v)| text(v).to_owned());
            assert_eq!(attr(&v.bay_attr).as_deref(), Some(names.key.as_str()));
            assert_eq!(attr(&v.bay_name_attr).as_deref(), Some(names.name.as_str()));
            let role = if k < 2 { &v.home } else { &v.arrival };
            assert_eq!(attr(&v.role_attr).as_ref(), Some(role), "{bay:?}: pad {k}'s role");
        }
        // The pad lights.
        let lights: Vec<_> = marks.iter().flat_map(|m| &m.lights).collect();
        assert_eq!(lights.len(), PAD_LIGHTS, "{bay:?}: the pad lights");
        assert!(
            lights
                .iter()
                .all(|l| l.tags == [v.pad_light_tag.clone()] && l.attrs.len() == 3)
        );
        // The stand box.
        let stands: Vec<_> = marks.iter().flat_map(|m| &m.part_tags).collect();
        assert_eq!(stands.len(), 1, "{bay:?}: one stand box");
        assert_eq!(stands[0].1, v.stand_tag);
        let (deck_id, _) = out.marks.iter().find(|(_, m)| !m.part_tags.is_empty()).unwrap();
        let stand = &out.out.rows[deck_id][stands[0].0].part;
        let want = match bay {
            Bay::Moonlight => MOONLIGHT_STAND,
            Bay::SkyGarden => SKY_GARDEN_STAND,
        };
        assert!(
            (stand.size.x - (want[1] - want[0])).abs() < CLOSE,
            "{bay:?}: stand box width {}",
            stand.size.x
        );
        assert!(
            (stand.size.y - (want[3] - want[2])).abs() < CLOSE,
            "{bay:?}: stand box depth {}",
            stand.size.y
        );
        assert!(!out.out.rows[deck_id][stands[0].0].flags.collide);
        // MOONLIGHT's posts, desk site and tablet place.
        if bay == Bay::Moonlight {
            let posts: Vec<_> = attachments.iter().filter(|a| a.tags == [v.post_tag.clone()]).collect();
            assert_eq!(posts.len(), 2, "the stand's and the bar's posts");
            let roles: Vec<String> = posts
                .iter()
                .filter_map(|a| {
                    a.attrs
                        .iter()
                        .find(|(n, _)| *n == v.role_attr)
                        .map(|(_, r)| text(r).to_owned())
                })
                .collect();
            assert_eq!(roles, [v.stand_role.clone(), v.bar_role.clone()]);
            assert_eq!(
                attachments.iter().filter(|a| a.tags == [v.desk_tag.clone()]).count(),
                1,
                "the desk site"
            );
            let (bar, tablet) = out.tablet.clone().unwrap();
            assert_eq!(tablet.place, v.bar_place);
            let seats: Vec<&str> = tablet.seats.iter().map(|(_, n)| *n).collect();
            assert_eq!(seats, BAR_STOOLS);
            for (row, name) in &tablet.seats {
                let r = &out.out.rows[&bar][*row];
                assert!(r.flags.seat && r.name == Some(*name), "a stool's Seat is a named Seat");
            }
            stools_face_the_counter(&out, bar, &tablet);
        } else {
            assert!(out.tablet.is_none());
        }
    }
    assert_eq!(rings, RINGS, "every ring one ring row with its bore");
}

/// The bar's stools on MOONLIGHT's bay (module doc): the leather tops are no Seats and unnamed, and each named Seat is
/// the invisible upright box the leather top's place and size say, looking at the counter.
fn stools_face_the_counter(
    out: &BaysOut,
    bar: seoul_facades::names::ElementId,
    tablet: &seoul_facades::game::skycar::marks::Tablet,
) {
    let t = table().unwrap();
    let place = built(Bay::Moonlight.tower()).place;
    let map = |a: Vec3| Bay::Moonlight.vector(&place, a.to_array());
    let rows = &out.out.rows[&bar];
    let leather_key = finish_key(Finish::CognacLeather).unwrap();
    let leather = rows.iter().filter(|r| r.part.finish == leather_key);
    assert!(leather.clone().count() == BAR_STOOLS.len());
    assert!(
        leather
            .clone()
            .all(|r| !r.flags.seat && r.flags.collide && r.name.is_none())
    );
    assert_eq!(rows.iter().filter(|r| r.flags.seat).count(), BAR_STOOLS.len());
    let tops = t
        .moonlight
        .parts
        .iter()
        .filter(|p| p.group == group::BAR && p.finish == Finish::CognacLeather);
    let look = map(Vec3::X);
    assert!((look + tablet.out).length() < CLOSE, "a sitter looks at the counter");
    let seat_t = values().seat_t;
    for ((row, _), p) in tablet.seats.iter().zip(tops) {
        let Shape::Cyl { c, d, len, .. } = p.shape else {
            panic!("a stool's leather top is a cylinder");
        };
        let want = Solid {
            shape: seoul_core::rows::Shape::Box,
            centre: Bay::Moonlight.point(&place, [c[0], c[1] + len / 2.0 - seat_t / 2.0, c[2]]),
            axes: [map(Vec3::Z), look, map(Vec3::Y)],
            size: [d, d, seat_t],
        };
        let got = &rows[*row].part;
        assert_eq!(got.finish.to_string(), SEAT_FINISH, "a stool's Seat is invisible");
        assert!(
            (got.centre - want.centre).length() < CLOSE,
            "a stool's Seat's top on the leather's"
        );
        assert!((got.size - Vec3::new(d, d, seat_t)).length() < CLOSE);
        let angles = want.angles();
        assert!(
            (0..3).all(|k| (got.angles[k] - angles[k]).abs() < CLOSE),
            "a stool's Seat stands upright looking at the counter: {:?} against {angles:?}",
            got.angles
        );
    }
}

/// The group the lounge is drawn in (the page's `grp('Lounge')`).
const LOUNGE: &str = "Lounge";
/// A table top is thinner than this (the page's lounge table top is 0.25 thick; the walls and plinth are not).
const TABLE_TOP_MAX_T: f64 = 0.5;

/// The lounge's Seats look at its table: for each of the lounge's flat oatmeal cushions, the Seat row at its place has
/// the angles of an upright box looking along the page's axis (x or z) toward the nearest table top.
#[test]
fn lounge_seats_look_at_the_table() {
    let out = bay_out(Bay::Moonlight.tower(), Switch::On);
    let place = built(Bay::Moonlight.tower()).place;
    let map = |a: Vec3| Bay::Moonlight.vector(&place, a.to_array());
    let oat = finish_key(Finish::OatmealLinen).unwrap();
    let parts = &table().unwrap().moonlight.parts;
    let in_lounge = || parts.iter().filter(|p| p.group == LOUNGE);
    let tables: Vec<[f64; 3]> = in_lounge()
        .filter(|p| p.finish == Finish::TowerConcrete)
        .filter_map(|p| match p.shape {
            Shape::Box { c, s } if s[1] < TABLE_TOP_MAX_T => Some(c),
            _ => None,
        })
        .collect();
    assert!(!tables.is_empty(), "the lounge has table tops");
    let rows: Vec<_> = out
        .out
        .rows
        .values()
        .flatten()
        .filter(|r| r.flags.seat && r.part.finish == oat)
        .collect();
    let mut cushions = 0;
    for p in in_lounge().filter(|p| p.finish == Finish::OatmealLinen) {
        let Shape::Box { c, s } = p.shape else { continue };
        if !(s[1] < s[0] && s[1] < s[2]) {
            continue;
        }
        cushions += 1;
        let table_c = tables
            .iter()
            .min_by(|a, b| {
                let d = |t: &&[f64; 3]| (t[0] - c[0]).hypot(t[2] - c[2]);
                d(a).total_cmp(&d(b))
            })
            .unwrap();
        let (dx, dz) = (table_c[0] - c[0], table_c[2] - c[2]);
        let look = if dx.abs() > dz.abs() {
            Vec3::X * dx.signum()
        } else {
            Vec3::Z * dz.signum()
        };
        let want = Solid {
            shape: seoul_core::rows::Shape::Box,
            centre: Bay::Moonlight.point(&place, c),
            axes: [map(look.cross(Vec3::Y)), map(look), map(Vec3::Y)],
            size: [0.0; 3],
        };
        let at = Bay::Moonlight.point(&place, c);
        let got = rows
            .iter()
            .find(|r| (r.part.centre - at).length() < CLOSE)
            .unwrap_or_else(|| panic!("a Seat at the cushion {c:?}"));
        let angles = want.angles();
        assert!(
            (0..3).all(|k| (got.part.angles[k] - angles[k]).abs() < CLOSE),
            "the cushion at {c:?} looks at its table: {:?} against {angles:?}",
            got.part.angles
        );
    }
    assert_eq!(cushions, rows.len(), "every oatmeal Seat is a lounge cushion");
    assert!(cushions > 0);
}
