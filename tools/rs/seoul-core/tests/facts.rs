//! Every fact type (`seoul_core::facts`) round trips through the graph's codec (postcard, the cache's format).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fmt::Debug;

use geom::solid::Ball;
use geom::{Solid, Vec2, Vec3};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::*;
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

fn section() -> MemberSection {
    MemberSection { w: 4.0, h: 12.0 }
}

fn spring(role: SpringRole) -> RoofSpring {
    RoofSpring {
        tower: TowerKey::Gust,
        role,
        point: v3(1.0),
        dir: v2(0.6),
        section: section(),
    }
}

fn envelope(role: EnvelopeRole) -> RoofEnvelope {
    RoofEnvelope {
        id: "house.roof.spine.001".to_owned(),
        role,
        c: v3(2.0),
        s: v3(3.0),
        yaw: 15.5,
    }
}

fn end(side: EndSide) -> EndFrame {
    EndFrame {
        tower: TowerKey::Gust,
        side,
        point: v3(4.0),
        dir: v2(1.0),
        plane: Plane {
            point: v3(4.0),
            normal: v3(0.25),
        },
    }
}

fn bar(id: &str) -> RigBar {
    RigBar {
        id: id.to_owned(),
        a: v3(1.0),
        b: v3(2.0),
        w: 1.2,
        h: 0.7,
    }
}

#[test]
fn the_roof_primaries_round_trip() {
    round_trip(&Truss {
        angle: 1.25,
        z: 140.0,
        w: 6.0,
        h: 8.0,
    });
    round_trip(&RoofBand { z0: 90.0, z1: 150.0 });
    round_trip(&RoofHeights {
        centre_z: 200.0,
        crown_z: 160.0,
        spring_z: 120.0,
        deck_z: 126.0,
    });
    let face = MemberFace {
        id: "rigging.portal_collecting_beam.002".to_owned(),
        a: v2(1.0),
        b: v2(2.0),
        z0: 100.0,
        z1: 130.0,
        out: v2(0.5),
    };
    round_trip(&face);
    round_trip(&RoofTower {
        key: TowerKey::Gust,
        name: "GUST".to_owned(),
        bearing: 330.0,
        half_deg: 7.5,
        members: vec![face],
    });
}

#[test]
fn the_springs_curves_and_edges_round_trip() {
    for role in [SpringRole::Spine, SpringRole::EdgeL, SpringRole::EdgeR] {
        round_trip(&spring(role));
    }
    round_trip(&SpineCurve {
        tower: TowerKey::Gust,
        spring: v3(1.0),
        points: vec![v3(1.0), v3(2.0)],
        section: section(),
    });
    round_trip(&end(EndSide::Left));
    round_trip(&mouth(None));
    round_trip(&mouth(Some([mouth_end(EndRole::Plate), mouth_end(EndRole::Meet)])));
    round_trip(&MouthTrim {
        k: 1,
        line: vec![ball(1.0), ball(2.0)],
        line_fill: vec![ball(3.0)],
        housings: vec![],
        beam: vec![0, 2],
        soffit_lit: vec![1],
    });
    round_trip(&RoofEdge {
        tower: TowerKey::Gust,
        chain: vec![v3(1.0), v3(2.0), v3(3.0)],
    });
    round_trip(&RoofReturn {
        tower: TowerKey::Gust,
        points: [v3(1.0), v3(2.0)],
        section: section(),
    });
    round_trip(&LineBand {
        polygon: vec![v2(0.0), v2(1.0), v2(2.0)],
        z: 120.0,
        top: 121.5,
    });
}

#[test]
fn the_envelopes_zones_and_clearances_round_trip() {
    for role in [
        EnvelopeRole::Spine,
        EnvelopeRole::MouthEdge,
        EnvelopeRole::TowerEdge,
        EnvelopeRole::Shell,
        EnvelopeRole::Shoe,
    ] {
        round_trip(&envelope(role));
    }
    round_trip(&ShoePair {
        envelope: envelope(EnvelopeRole::Shoe),
        spring: spring(SpringRole::EdgeR),
    });
    round_trip(&DryZone {
        polygons: vec![vec![v2(0.0), v2(1.0), v2(3.0)]],
        z_min: 0.0,
        z_max: 110.0,
        z_top: 200.0,
    });
    round_trip(&HousedRange {
        column: "rigging.portal_column.001".to_owned(),
        ranges: vec![ZRange { z0: 0.0, z1: 40.0 }, ZRange { z0: 60.0, z1: 90.0 }],
    });
    round_trip(&ForkClearances {
        rib_clear: 3.5,
        tower_edge_clear: 20.0,
    });
}

#[test]
fn the_page_peers_round_trip() {
    for section in [PeerSection::Stadium, PeerSection::Towers, PeerSection::Production] {
        let row = PeerRow {
            section,
            solid: Solid::Ball(Ball::new(v3(1.0), 2.0).unwrap()),
            source_id: "house.stadium.fork.001".to_owned(),
            component: "fork_top_shoe".to_owned(),
            model: "WallForksAB01".to_owned(),
            class: "fork".to_owned(),
        };
        round_trip(&row);
        round_trip(&PagePeers {
            section,
            rows: vec![row],
            terraces: vec![Terrace {
                key: TowerKey::Gust,
                outline: vec![v2(0.0), v2(1.0), v2(2.0)],
                ends: [
                    TerraceEnd {
                        inner: v2(0.0),
                        outer: v2(1.0),
                    },
                    TerraceEnd {
                        inner: v2(2.0),
                        outer: v2(3.0),
                    },
                ],
                z: 101.0,
            }],
            rings: vec![RigRing {
                id: "rigging.production_annulus.001".to_owned(),
                role: "production_annulus".to_owned(),
                material: "structural".to_owned(),
                centre: v2(4.0),
                inner_r: 87.5,
                outer_r: 98.0,
                z_min: 101.533,
                z_max: 109.333,
                segments: 50,
            }],
            hangers: vec![Hanger {
                bar: bar("rigging.primary_hanger.001"),
                saddle: Some(Saddle {
                    id: "house.rigging.hanger_saddle.001".to_owned(),
                    seat: v3(1.0),
                    c: v3(1.1),
                    size: v3(1.7),
                    angles: v3(90.0),
                }),
            }],
            trusses: vec![RigTruss {
                chords: vec![bar("c")],
                verticals: vec![bar("v")],
                diagonals: vec![bar("d"), bar("e")],
            }],
            fixtures: vec![Fixture {
                id: "production.moving_head.001".to_owned(),
                position: v3(5.0),
                size: v3(1.0),
            }],
        });
    }
}

fn ball(x: f64) -> Solid {
    Solid::Ball(Ball::new(v3(x), 1.0).unwrap())
}

fn mouth(end_details: Option<[MouthEnd; 2]>) -> MouthPlan {
    MouthPlan {
        k: 1,
        axis: [v3(1.0), v3(9.0)],
        stations: vec![0.0, 12.5],
        ends: [end(EndSide::Right), end(EndSide::Left)],
        lengths: vec![[v3(1.0), v3(5.0)]],
        joints: vec![StationJoint {
            at: v3(5.0),
            pull: 0.6,
            core: [v3(4.5), v3(5.5)],
        }],
        end_details,
    }
}

fn mouth_end(role: EndRole) -> MouthEnd {
    let legs = |x| WedgeLegs {
        u: v3(x),
        f: v3(x + 1.0),
    };
    MouthEnd {
        role,
        face: v3(1.0),
        spring_from: v3(3.0),
        spring_to: v3(5.0),
        wedges: vec![legs(2.0), legs(4.0)],
    }
}

#[test]
fn a_mouth_plan_without_its_end_details_still_decodes() {
    // a fixture written before the end details (JSON, self-describing) reads them as none
    let full = mouth(Some([mouth_end(EndRole::Plate), mouth_end(EndRole::Plate)]));
    let mut json = serde_json::to_value(&full).unwrap();
    json.as_object_mut().unwrap().remove("end_details").unwrap();
    let old: MouthPlan = serde_json::from_value(json).unwrap();
    assert_eq!(old, mouth(None));
}
