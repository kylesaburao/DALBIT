//! The window detail package (`game::glazing`, brief 64 item 31.3) on the three towers as stage 1 builds them: per
//! tower the parts of each item (W2 to W8) and their sum, printed; every part becomes a row of a Glazing element and
//! no other; each blind and silhouette lies inside its glass prism's outline; SKY GATE alone has transoms, GUST alone
//! sills, NEEDLE alone closers; what stands in a recess is in front of the glass and each closer lies on its joint's
//! step, NEEDLE's closers counted by joint and face; and no row's solid enters the solid of a row the show plays (the lip rings and chamfer
//! lines).
//!
//! The fixed rows here are the lowering's and the lit rooms' (no ground level, so no lift stop's volume: the run's
//! counts are these less the parts in a stop). Each tower stands at the origin, unturned.
//!
//! `cargo test --release -p seoul-facades --test game_glazing_towers -- --ignored --nocapture` (from `tools/rs`)
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::{BTreeMap, BTreeSet};

use geom::Vec3;
use geom::frame::{Frame, RowAngles};
use geom::sat::overlap;
use geom::solid::{Block, Polyhedron, Wedge};
use seoul_core::rows::Shape;
use seoul_facades::game::elements::ElementMap;
use seoul_facades::game::glazing::{Item, glazed, glazing};
use seoul_facades::game::rooms::rooms;
use seoul_facades::game::show::{play_of_box, play_of_ring};
use seoul_facades::game::{DetailInputs, DetailPart};
use seoul_facades::lower::finish::finish;
use seoul_facades::lower::{Coplanar, PartRow, Placement, lower};
use seoul_facades::names::{ElementKind, Mat, StudyTower};
use seoul_facades::run::stage1;
use seoul_facades::study::site::SiteData;
use seoul_facades::study::{PieceTag, Prim};

/// The set-back's Kit values (`lower::set_back`).
fn coplanar() -> Coplanar {
    let repo = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    Coplanar::read(&kit::Kit::load(&repo).unwrap()).unwrap().0
}

/// Whether study point (x, z) lies inside the convex outline `pb` (or on it).
fn inside(pb: &[[f64; 2]], p: [f64; 2]) -> bool {
    let n = pb.len();
    let side = |i: usize| {
        let (a, b) = (pb[i], pb[(i + 1) % n]);
        (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
    };
    (0..n).all(|i| side(i) >= 0.0) || (0..n).all(|i| side(i) <= 0.0)
}

/// A box's low and high corners in plan space, from its centre, axes and sizes.
fn bounds(centre: Vec3, axes: [Vec3; 3], size: [f64; 3]) -> [Vec3; 2] {
    let half = |pick: fn(Vec3) -> f64| -> f64 { (0..3).map(|i| pick(axes[i]).abs() * size[i] / 2.0).sum() };
    let h = Vec3::new(half(|v| v.x), half(|v| v.y), half(|v| v.z));
    [centre - h, centre + h]
}

/// A row's bounds.
fn row_bounds(r: &PartRow) -> [Vec3; 2] {
    let [yaw, pitch, roll] = r.angles;
    let frame = Frame::from_row(r.centre, RowAngles { yaw, pitch, roll });
    bounds(r.centre, frame.axes(), [r.size.x, r.size.y, r.size.z])
}

/// A row's solid.
fn row_solid(r: &PartRow) -> Polyhedron {
    let [yaw, pitch, roll] = r.angles;
    let frame = Frame::from_row(r.centre, RowAngles { yaw, pitch, roll });
    match r.shape {
        Shape::Wedge => Wedge::new(frame, r.size).unwrap().polyhedron().unwrap(),
        _ => Block::new(frame, r.size).unwrap().polyhedron().unwrap(),
    }
}

/// Whether two bounds overlap.
fn meet(a: &[Vec3; 2], b: &[Vec3; 2]) -> bool {
    a[0].x < b[1].x && b[0].x < a[1].x && a[0].y < b[1].y && b[0].y < a[1].y && a[0].z < b[1].z && b[0].z < a[1].z
}

#[test]
#[ignore = "builds and lowers the three towers: run by hand for the counts"]
fn count_the_towers() {
    let stage = stage1::build(&SiteData::load().unwrap()).unwrap();
    let v = coplanar();
    for tower in [StudyTower::Gust, StudyTower::Needle, StudyTower::Gate] {
        let t = &stage.tower(tower).unwrap().t;
        let key = tower.tower_key();
        // At the origin unturned, so a row's plan (x, -y) is the study's (x, z).
        let place = Placement {
            tower: key,
            centre: [0.0, 0.0],
            yaw_deg: 0.0,
        };
        let map = ElementMap::of(key, t, &t.prims).unwrap();
        let lowered = lower(
            t,
            &t.prims,
            &place,
            &|mat: Mat| finish(mat, key),
            &|tag: &PieceTag| map.element_of(tag),
            &[],
            v,
        )
        .unwrap();
        let mut fixed: Vec<PartRow> = lowered.rows.into_values().flatten().collect();
        let lowered_rows = fixed.len();
        {
            let refs: Vec<&PartRow> = fixed.iter().collect();
            let lit = rooms(
                &t.prims,
                &stage.grids,
                &place,
                &|tag, side| map.rooms(tag, side),
                &[],
                &refs,
                v,
            )
            .unwrap();
            fixed.extend(lit.out.rows.into_values().flatten().map(|r| r.part));
        }
        let refs: Vec<&PartRow> = fixed.iter().collect();
        let inputs = DetailInputs {
            t,
            place: &place,
            map: &map,
            fixed: &refs,
            stops: &[],
            coplanar: v,
            gate: None,
        };
        let g = glazed(&inputs).unwrap();
        let counts: Vec<String> = Item::ALL
            .iter()
            .map(|item| format!("{} {}", item.label(), g.counts.of(*item)))
            .collect();
        println!(
            "{}: {} = {} parts ({} under the part limit, {} in a stop, {} by a show row; {} fixed rows)",
            tower.as_str(),
            counts.join(", "),
            g.counts.total(),
            g.counts.thin,
            g.counts.stopped,
            g.counts.show,
            fixed.len()
        );
        assert_eq!(g.counts.total(), g.parts.len());

        // Only each tower's own items.
        let only = |item: Item, on: StudyTower| assert_eq!(g.counts.of(item) > 0, tower == on, "{}", item.label());
        only(Item::Sill, StudyTower::Gust);
        only(Item::Closer, StudyTower::Needle);
        only(Item::Transom, StudyTower::Gate);
        for item in [Item::Blind, Item::Silhouette, Item::Loggia, Item::Stile] {
            assert!(g.counts.of(item) > 0, "{}: no {}", tower.as_str(), item.label());
        }

        // Every part a row, each in a Glazing element.
        let out = glazing(&inputs).unwrap();
        assert!(out.lights.is_empty());
        assert!(
            out.rows
                .keys()
                .all(|id| id.kind() == Some(ElementKind::Glazing) && id.tower == key)
        );
        assert_eq!(out.rows.values().map(Vec::len).sum::<usize>(), g.parts.len());
        assert!(
            out.rows
                .values()
                .flatten()
                .all(|r| !r.flags.collide && !r.flags.seat && r.name.is_none())
        );

        // A blind or a silhouette lies inside its glass prism's outline.
        let behind = |p: &DetailPart| {
            let outline = t.prims.iter().find_map(|prim| match prim {
                Prim::Prism { pb, tag, .. } if *tag == p.tag => Some(pb),
                _ => None,
            });
            let c = p.solid.centre;
            outline.is_some_and(|pb| inside(pb, [c.x, -c.y]))
        };
        for (item, p) in &g.parts {
            if matches!(item, Item::Blind | Item::Silhouette) {
                assert!(
                    behind(p),
                    "{}: a {} at {:?} outside its prism",
                    tower.as_str(),
                    item.label(),
                    p.solid.centre
                );
            }
        }

        // What stands in a recess (W4, W5, W6, W8) is in front of the glass: outside every glass slice at its height.
        // A closer lies on its joint's step: inside the lower course's glass, outside the upper's, under the joint.
        let slices = map.slices().all();
        for (item, p) in &g.parts {
            let c = p.solid.centre;
            let at = [c.x, -c.y];
            match item {
                Item::Blind | Item::Silhouette => {}
                Item::Closer => {
                    let lo = slices.iter().find(|s| s.tag == p.tag).unwrap();
                    let hi = slices
                        .iter()
                        .find(|s| s.tag.site == lo.tag.site && (s.y0 - lo.y1).abs() < 1e-9)
                        .unwrap();
                    assert!(
                        inside(&lo.outline, at) && !inside(&hi.outline, at),
                        "a closer off its step at {c:?}"
                    );
                    assert!(c.z < lo.y1 && c.z > lo.y1 - 1.0, "a closer off its joint at {c:?}");
                }
                _ => assert!(
                    !slices
                        .iter()
                        .any(|s| c.z > s.y0 && c.z < s.y1 && inside(&s.outline, at)),
                    "{}: a {} behind the glass at {c:?}",
                    tower.as_str(),
                    item.label()
                ),
            }
        }
        if tower == StudyTower::Needle {
            // The closers by joint and face, and the count with only the lowered rows fixed (no lit rooms).
            let mut pairs: BTreeMap<[u32; 2], usize> = BTreeMap::new();
            for (_, p) in g.parts.iter().filter(|(item, _)| *item == Item::Closer) {
                *pairs.entry([p.at[0], p.at[1]]).or_default() += 1;
            }
            let joints: BTreeSet<u32> = pairs.keys().map(|k| k[0]).collect();
            let by_face: Vec<String> = (1..=8)
                .map(|f| format!("face {f}: {}", pairs.keys().filter(|k| k[1] == f).count()))
                .collect();
            let bare = DetailInputs {
                fixed: &refs[..lowered_rows],
                ..inputs
            };
            println!(
                "needle closers: {} parts on {} (joint, face) pairs over {} joints ({}); {} with no lit rooms fixed",
                g.counts.of(Item::Closer),
                pairs.len(),
                joints.len(),
                by_face.join(", "),
                glazed(&bare).unwrap().counts.of(Item::Closer)
            );
        }

        // Nothing meets a row the show plays.
        let played: Vec<([Vec3; 2], Polyhedron)> = fixed[..lowered_rows]
            .iter()
            .filter(|r| {
                map.placed(&r.tag)
                    .is_some_and(|p| play_of_box(p.mat, &r.tag).is_some() || play_of_ring(p.mat, &r.tag).is_some())
            })
            .map(|r| (row_bounds(r), row_solid(r)))
            .collect();
        assert!(!played.is_empty(), "{}: no show rows", tower.as_str());
        for row in out.rows.values().flatten() {
            let b = row_bounds(&row.part);
            let solid = row_solid(&row.part);
            assert!(
                !played
                    .iter()
                    .any(|(s, show)| meet(s, &b) && overlap(show, &solid, 0.0).unwrap().is_some()),
                "{}: a glazing row at {:?} meets a show row",
                tower.as_str(),
                row.part.centre
            );
        }
        println!("{}: {} show rows, none met", tower.as_str(), played.len());
    }
}
