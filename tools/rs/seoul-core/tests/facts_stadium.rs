//! Every Stadium fact type (`seoul_core::facts::stadium`) round trips through the graph's codec (postcard, the
//! cache's format), and a door leaf's pivots are row CFrames that make CFrame attributes.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::fmt::Debug;

use geom::{Vec2, Vec3};
use seoul_core::facts::ForkClearances;
use seoul_core::facts::stadium::*;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::{AttrValue, cframe};
use serde::Serialize;
use serde::de::DeserializeOwned;

fn round_trip<T: Serialize + DeserializeOwned + PartialEq + Debug>(value: &T) {
    let bytes = graph::encode(value).unwrap();
    let back: T = graph::decode(bytes.as_bytes()).unwrap();
    assert_eq!(&back, value);
}

fn v2(x: f64) -> Vec2 {
    Vec2 { x, y: -x / 2.0 }
}

fn v3(x: f64) -> Vec3 {
    Vec3 { x, y: x + 0.5, z: -x }
}

fn region() -> Region {
    vec![
        HalfPlane { a: 1.0, b: 0.0, c: 2.5 },
        HalfPlane {
            a: 0.0,
            b: -1.0,
            c: 0.25,
        },
    ]
}

fn span(kind: SpanKind) -> Span {
    Span {
        key: "Exit01".to_owned(),
        kind,
        source_id: "operations.exit_threshold.001".to_owned(),
        deg: 15.0,
        half: 2.8,
        half_deg: 0.64,
        a0: 14.36,
        a1: 15.64,
        head: 4.5,
    }
}

fn arch() -> Arch {
    Arch {
        chord: 3.9,
        u0: 210.5,
        u1: 260.25,
        k0: 54,
        k1: 66,
        crown_u: 235.0,
        radii: [40.0, 41.5],
        spring_degs: [250.5, 289.5],
    }
}

fn step(x: f64) -> StepOff {
    StepOff {
        x,
        y: x - 1.0,
        yaw: -90.0,
    }
}

fn dj_set(n: u32) -> DjSet {
    DjSet {
        id: format!("house.stage.dj_set.{n:03}"),
        set: n,
        deg: 270.0,
        yaw: 180.0,
        half_deg: 24.0,
        x: 1673.035,
        y: -200.0,
        djs: 4,
        stands: vec![v3(1.0), v3(2.0)],
    }
}

fn approach() -> DjApproach {
    DjApproach {
        set: 1,
        stand: 2,
        points: vec![v3(3.0), v3(4.0)],
    }
}

#[test]
fn the_plan_facts_round_trip() {
    for kind in [SpanKind::Exit, SpanKind::Joint, SpanKind::Arrival] {
        round_trip(&span(kind));
    }
    round_trip(&region());
    round_trip(&arch());
    let screen = Screen {
        key: "GalleryA".to_owned(),
        number: 1,
        k0: 20,
        k1: 24,
        z0: 9.0,
    };
    round_trip(&screen);
    let kinds = [
        PierKind::Grade,
        PierKind::Exit,
        PierKind::Arrival,
        PierKind::Arch,
        PierKind::Joint,
        PierKind::None,
    ];
    let piers = kinds
        .iter()
        .enumerate()
        .map(|(n, &kind)| Pier {
            bearing: 3.0 * n as f64,
            kind,
            exit: (kind == PierKind::Exit).then(|| "Exit02".to_owned()),
            gallery: (kind == PierKind::Joint).then(|| "GalleryB".to_owned()),
            tower: (kind == PierKind::Joint).then(|| "SKY GATE".to_owned()),
            foot: 8.25,
        })
        .collect();
    round_trip(&PierTable { piers });
    let plan = DrumPlan {
        spans: vec![span(SpanKind::Joint)],
        omitted: vec!["stadium.perimeter_column.017".to_owned()],
        arcs: BTreeMap::from([(3, "stadium.perimeter_fascia.004".to_owned())]),
        glazing_keep: vec![region()],
        outside_keep: vec![region(), region()],
        arch: arch(),
        screens: vec![screen],
        ring_under: 64.6,
        arch_h: 1.2,
        shoe_top: 1.9,
        pier_keep: vec![region()],
        grade_keep: vec![],
        shoe_keep: vec![region()],
        reveal: 0.006,
        core_inset: 0.012,
        stations: vec![0, 2, 5],
        station_keep: vec![region()],
    };
    round_trip(&plan);
    let poly = vec![v2(1.0), v2(2.0), v2(3.5)];
    let openings = Openings {
        risers: vec![poly.clone()],
        wells: vec![poly.clone(), poly.clone()],
        well_steps: vec![step(1.0), step(2.0)],
        arrival: vec![poly.clone()],
        arrival_steps: vec![step(3.0)],
        deck: vec![poly.clone()],
        deck_steps: vec![step(4.0)],
        lobbies: vec![],
    };
    round_trip(&openings);
}

#[test]
fn the_entrance_facts_round_trip() {
    let specs: Vec<Spec> = [
        (EntranceKind::Joint, None, ""),
        (EntranceKind::Grand, None, ""),
        (EntranceKind::Exit, Some(74.5), "GalleryC"),
    ]
    .into_iter()
    .map(|(kind, park, host)| Spec {
        key: "Exit05".to_owned(),
        theta: 135.0,
        source_id: "operations.exit_threshold.005".to_owned(),
        kind,
        clear: 5.0,
        door_head: 3.4,
        t_lo: -2.5,
        t_hi: 2.5,
        half: 2.8,
        top: 4.25,
        host: host.to_owned(),
        park,
    })
    .collect();
    let stack = |theta: f64| Stack {
        theta,
        length: 2.4,
        outer: 74.1,
    };
    let record = EntranceRecord {
        key: "Exit05".to_owned(),
        source_id: "operations.exit_threshold.005".to_owned(),
        kind: EntranceKind::Exit,
        x: 1800.5,
        y: -120.25,
        in_x: -0.7,
        in_y: 0.7,
        yaw: 135.0,
        width: 15.0,
    };
    let all = EntranceSpecs {
        stacks: specs
            .iter()
            .map(|s| [stack(s.theta - 3.0), stack(s.theta + 3.0)])
            .collect(),
        records: vec![record.clone(); specs.len()],
        specs,
    };
    round_trip(&all);
    round_trip(&HeadSpec {
        poly: vec![v2(1.0), v2(2.0), v2(3.0), v2(4.0)],
        step: step(5.0),
    });
}

#[test]
fn a_door_leaf_round_trips_and_its_pivots_are_cframe_attributes() {
    let open = cframe("open", [1700.25, -180.5, 1.75, 90.0, 0.0, 0.0]).unwrap();
    let closed = cframe("closed", [1702.0, -182.0, 1.75, 0.0, 0.0, 0.0]).unwrap();
    let leaf = DoorLeaf {
        entrance: "Arrival".to_owned(),
        side: -1,
        track: 2,
        open_pivot: open,
        closed_pivot: closed,
    };
    round_trip(&leaf);
    let attr = AttrValue::CFrame(leaf.open_pivot);
    assert_eq!(attr.kind(), seoul_core::rows::names::ATTR_KIND_CFRAME);
}

#[test]
fn the_stage_facts_round_trip() {
    let interfaces = |approach: Option<Vec<DjApproach>>| Interfaces {
        wash_r: 223.333,
        wash_z0: 26.667,
        wash_z1: 30.0,
        drum_top: 67.0,
        fin_r: 252.0,
        glazing_r: 249.367,
        slab_bottom: -1.667,
        deck_top: 8.333,
        deck_bottom: 7.333,
        deck_opening_r: 23.333,
        dj_stand_r: 31.965,
        stage_r: 35.0,
        parapet_r: 33.533,
        parapet_centre_r: 34.267,
        parapet_top: 12.333,
        dj_sets: vec![dj_set(1), dj_set(2)],
        dj_walk_r0: 23.965,
        dj_walk_r1: 29.965,
        dj_walk_via: 90.0,
        dj_approach: approach,
    };
    round_trip(&interfaces(None));
    round_trip(&interfaces(Some(vec![approach()])));
    round_trip(&DjSets {
        walk_r: 26.965,
        sets: vec![dj_set(1), dj_set(2)],
        bearings: vec![vec![265.0, 268.0], vec![85.0, 88.0]],
        approach: vec![approach()],
    });
    round_trip(&StageFacts {
        stair: vec![vec![v2(1.0), v2(2.0), v2(3.0)]],
        step_off: v2(4.0),
        step_off_yaw: -90.0,
        open_run: [v2(5.0), v2(6.0)],
    });
}

#[test]
fn the_joint_and_fork_facts_round_trip() {
    round_trip(&JointQuad {
        face_a: v2(1.0),
        face_b: v2(2.0),
        shaft_a: v2(3.0),
        shaft_b: v2(4.0),
        z0: 0.0,
        z1: 27.67,
    });
    let cut = FaceCut {
        a: v2(5.0),
        b: v2(6.0),
        z0: 60.0,
        z1: 62.5,
    };
    round_trip(&TowerFaceCuts {
        tower: TowerKey::SkyGate,
        cuts: vec![cut, cut],
    });
    round_trip(&ForkBearings {
        bearings: vec![1.5, 7.5, 13.5],
    });
    round_trip(&ForkClearances {
        rib_clear: 0.5,
        tower_edge_clear: 1.25,
    });
}

#[test]
fn a_strip_fact_round_trips() {
    let strip = StripFact {
        role: seoul_core::consts::show_runs::BASE_GROOVE_ROLE.to_owned(),
        run: 3,
        key: StripKey {
            place: 12.5,
            z: 1.25,
            sub: 1,
        },
        box_args: BoxArgs {
            centre: v3(1.0),
            size: Vec3 { x: 0.2, y: 4.0, z: 0.1 },
            angles: [90.0, 0.0, 0.0],
        },
    };
    let strips: Strips = vec![strip.clone(), strip];
    round_trip(&strips);
}
