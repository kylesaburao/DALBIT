//! Every Production fact type round trips through the graph's codec (postcard, the cache's format), and the stadium
//! domain row holds the run contract's fixed fields.

use std::fmt::Debug;

use geom::{Vec2, Vec3};
use serde::Serialize;
use serde::de::DeserializeOwned;

use super::*;
use crate::consts::show_runs::{STADIUM_GROUP, STADIUM_RADIUS, TOPOLOGY_PATH, stadium_run_id};
use crate::element::ElementId;
use crate::facts::peers::{RigBar, RigBox};

fn round_trip<T: Serialize + DeserializeOwned + PartialEq + Debug>(value: &T) {
    let bytes = graph::encode(value).unwrap();
    let back: T = graph::decode(bytes.as_bytes()).unwrap();
    assert_eq!(&back, value);
}

fn v3(x: f64) -> Vec3 {
    Vec3 { x, y: x + 0.5, z: -x }
}

fn rbox(id: &str) -> RigBox {
    RigBox {
        id: id.to_owned(),
        c: v3(1.0),
        s: v3(2.0),
        yaw: -94.0,
    }
}

fn bar(id: &str) -> RigBar {
    RigBar {
        id: id.to_owned(),
        a: v3(3.0),
        b: v3(4.0),
        w: 0.967,
        h: 1.133,
    }
}

fn module(n: u32) -> ArrayModule {
    ArrayModule {
        row: rbox("rigging.main_array_module.019"),
        index: n,
        aim: 18.0,
    }
}

fn riser() -> RiserBox {
    RiserBox {
        index: 1,
        id: "house.production.service_riser.001".to_owned(),
        source_object_id: "basement.production_shaft.001".to_owned(),
        c: v3(5.0),
        s: v3(6.0),
        yaw: 176.0,
    }
}

fn compound() -> CompoundRow {
    CompoundRow {
        index: 1,
        id: "production.compound_plinth.001".to_owned(),
        centre: v3(7.0),
        yaw: -94.0,
        azimuth: -4.0,
        pad: rbox("production.independent_foundation.001"),
        plinth: rbox("production.compound_plinth.001"),
        fences: vec![bar("production.fence_panel.001")],
        gate: Gate {
            id: "house.production.compound_gate.001".to_owned(),
            hinge: v3(8.0),
            gap: 5.333,
            width: 5.133,
            height: 7.367,
            closed_yaw: -94.0,
            open_yaw: -184.0,
        },
        cabinets: vec![Cabinet {
            row: rbox("production.haze_cabinet.001"),
            kind: CabinetKind::Haze,
        }],
        riser: riser(),
        pylon: Pylon {
            columns: vec![bar("production.pylon_column.001")],
            horizontals: vec![],
            diagonals: vec![bar("production.pylon_diagonal.001")],
            cap: rbox("production.pylon_cap.001"),
            ladder: Ladder {
                stiles: vec![bar("production.ladder_stile.001")],
                rungs: vec![],
            },
            platforms: vec![rbox("production.service_platform.001")],
            guards: vec![],
            tray: rbox("production.vertical_cable_tray.001"),
            array: PylonArray {
                hanger: bar("production.array_hanger.001"),
                suspension: bar("production.array_suspension.001"),
                modules: vec![module(1), module(2)],
            },
        },
    }
}

fn spots() -> Spots {
    Spots {
        sets: vec![DjSpot {
            id: "house.stage.dj_set.001".to_owned(),
            set: 1,
            facing: 180.0,
            stands: vec![v3(9.0), v3(10.0)],
        }],
        approach: vec![Approach {
            set: 1,
            stand: 2,
            points: vec![v3(11.0)],
        }],
        walk: Walk {
            r0: 10.0,
            r1: 14.0,
            via: 90.0,
        },
        stage: Parapet {
            parapet_r: 20.0,
            parapet_top: 8.333,
        },
        floor: Floor {
            centre: v3(12.0),
            inner_r: 22.0,
            outer_r: 200.0,
            z: 0.0,
            exclusions: vec![rbox("experience.perimeter_monitor.001")],
        },
        entrances: vec!["GalleryA".to_owned(), "Arrival".to_owned()],
        exits: vec!["Exit01".to_owned()],
        zone: Zone {
            min: v3(-1.0),
            max: v3(13.0),
        },
    }
}

fn fixture(set: Option<&str>) -> FixtureRow {
    FixtureRow {
        id: "production.laser_projector.049".to_owned(),
        source_object_id: String::new(),
        family: Family::Laser,
        group: FixtureGroup::Ring,
        sector: 3,
        station: 0,
        pylon: 0,
        position: v3(14.0),
        yaw: 36.0,
        tilt: 28.548,
        size: v3(0.9),
        mount: "house.production.laser_post.001".to_owned(),
        aim: "Deck".to_owned(),
        fan: 40.0,
        rise: 10.0,
        reach: 300.0,
        aim_speaker: String::new(),
        binding_key: "Laser073".to_owned(),
        set: set.map(str::to_owned),
        cluster: set.map(|s| format!("{s}.2")),
    }
}

#[test]
fn the_compound_facts_round_trip() {
    round_trip(&CompoundIndex {
        members: vec![CompoundMember {
            id: "production.compound_plinth.003".to_owned(),
            role: "compound_plinth".to_owned(),
            compound: 3,
            shift_y: -5.6,
        }],
    });
    round_trip(&riser());
    round_trip(&compound());
}

#[test]
fn the_rig_facts_round_trip() {
    round_trip(&PortalTop {
        rig_top: 79.058,
        return_top: 106.725,
    });
    round_trip(&PaHang {
        carrier: bar("rigging.central_pa_carrier.004"),
        hanger: bar("rigging.central_pa_hanger.004"),
        modules: vec![module(1)],
    });
}

#[test]
fn the_show_tables_round_trip() {
    round_trip(&spots());
    let size = v3(2.0);
    round_trip(&Detail {
        ring_sag: 0.2,
        climb_pitch: 1.833,
        laser_min_z: 17.833,
        gate_clearance: 0.1,
        fixture: FixtureSizes {
            moving_head: size,
            ring_moving_light: size,
            laser_projector: size,
            ring_laser: size,
            led_bar: size,
            haze_cabinet: size,
            line_array_module: size,
            main_array_module: size,
        },
    });
    round_trip(&MonitorRow {
        id: "experience.perimeter_monitor.001".to_owned(),
        position: v3(15.0),
        archive: v3(16.0),
        moved: true,
    });
    round_trip(&SoundPoint {
        name: "Pylon01".to_owned(),
        position: v3(17.0),
        yaw: -94.0,
    });
    round_trip(&LaserSets {
        emitters: vec![Emitter {
            position: v3(18.0),
            azimuth: 45.0,
            yaw: 45.0,
            tilt: -12.5,
            set: "Centre".to_owned(),
            number: 1,
            id: "production.laser_projector.049".to_owned(),
            binding_key: "Laser073".to_owned(),
            cluster: "centre.2".to_owned(),
            aim: "Deck".to_owned(),
            mount: "house.production.laser_post.001".to_owned(),
        }],
        posts: vec![LaserPost {
            id: "house.production.laser_post.001".to_owned(),
            position: v3(19.0),
            yaw: 45.0,
            top: 12.0,
            side: 2.0,
        }],
        deck: vec![DeckSet {
            set: "Centre".to_owned(),
            r: 30.0,
            z: 14.731,
            low: -12.5,
        }],
    });
}

#[test]
fn the_fixture_facts_round_trip_with_and_without_a_set() {
    let rows = FixtureRows {
        fixtures: vec![fixture(None), fixture(Some("Centre"))],
        led_runs: vec![LedRun {
            ring: "rigging.production_annulus.001".to_owned(),
            sector: 1,
            pieces: vec![3, 4, 5],
            id: "house.rigging.led_strip.001".to_owned(),
            binding_key: "LedStrip001".to_owned(),
        }],
        arch_domains: vec![stadium_domain(&stadium_run_id("band", 1), 12)],
    };
    round_trip(&rows);
    assert!(Family::Head < Family::LedStrip, "FAMILY_ORDER is the declared order");
    assert_eq!(FixtureGroup::Platform.name(), "platform");
    assert_eq!(CabinetKind::Distribution.name(), "Distribution");
}

#[test]
fn a_stadium_domain_holds_the_contract_and_runs_round_trip() {
    let id = stadium_run_id("louvre_edge", 3);
    let d = stadium_domain(&id, 49);
    assert_eq!(
        (d.id.as_str(), d.group.as_str(), d.topology.as_str()),
        (id.as_str(), STADIUM_GROUP, TOPOLOGY_PATH)
    );
    assert_eq!((d.sample_count, d.radius), (49, STADIUM_RADIUS));
    round_trip(&d);
    round_trip(&ShowRun {
        model: RunModel {
            element: ElementId::new("seoul.stadium.wall_line.louvre_edge.3").unwrap(),
            name: id.clone(),
        },
        run: id,
    });
    round_trip(&Anchors {
        stage: v3(20.0),
        floor_centre: v3(21.0),
        halo: Halo {
            centre: Vec2 { x: 1.0, y: 2.0 },
            radius: 200.0,
            z: 30.0,
        },
        ceiling: Ceiling { z: 40.0 },
        ring_gaps: vec![RingGap {
            inner_r: 50.0,
            outer_r: 60.0,
            from: 10.0,
            to: 20.0,
            z: GapHeights {
                built: 90.0,
                lowest: 70.0,
            },
        }],
        stands: Stands {
            inner_r: 200.0,
            outer_r: 224.0,
            z_min: 30.0,
            z_max: 60.0,
        },
    });
}
