//! Element nodes (`seoul_core::node`) on a test section of three layers: [`link`] reads its own layer as a node, an
//! earlier one as a source item and refuses a later one with the section's error; [`Inputs`] keeps the declared
//! order; [`element_node`] keys a node `seoul.<section>.<kind>.<key>` with the context's code and a params
//! fingerprint of its kind and key, and encodes its build's [`ElementOut`]; an [`ElementOut`] round-trips.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::fmt;

use cache::Fingerprint;
use graph::{BuildError, BuildInputs, InputId, NodeId, SourceId};
use keepout::{Clearance, KeepOut, KeepOutClass};
use seoul_core::node::{ElementOut, Inputs, SectionLayer, element_node, link, params_domain};
use seoul_core::{ElementId, ElementRows, SeoulError};

/// The test section's segment.
const SECTION: &str = "test";
/// The kind whose nodes run in [`Layer::Second`].
const SECOND_KIND: &str = "second";
/// The kind whose nodes run in [`Layer::Third`].
const THIRD_KIND: &str = "third";
/// A kind built in its reader's own layer.
const TILE_KIND: &str = "tile";
/// A singleton's key.
const MAIN: &str = "main";
/// A keep-out class and clearance for the round trip.
const CLASS: &str = "lattice";
const CLEARANCE: &str = "CONTACT";

#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
enum Layer {
    First,
    Second,
    Third,
}

#[derive(Debug)]
enum TestError {
    Core(SeoulError),
    Later(Layer, NodeId, Layer),
}

impl fmt::Display for TestError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{self:?}")
    }
}

impl From<SeoulError> for TestError {
    fn from(e: SeoulError) -> Self {
        Self::Core(e)
    }
}

impl From<TestError> for BuildError {
    fn from(e: TestError) -> Self {
        Self::Failed(e.to_string())
    }
}

impl SectionLayer for Layer {
    const SECTION: &'static str = SECTION;
    type Error = TestError;

    fn producer_layer(id: &NodeId) -> Result<Option<Self>, TestError> {
        match id.kind() {
            TILE_KIND => Ok(None),
            SECOND_KIND => Ok(Some(Self::Second)),
            THIRD_KIND => Ok(Some(Self::Third)),
            _ => Ok(Some(Self::First)),
        }
    }

    fn later_layer(reader: Self, input: &NodeId, layer: Self) -> TestError {
        TestError::Later(reader, input.clone(), layer)
    }
}

fn id(kind: &str) -> NodeId {
    ElementId::of(SECTION, kind, MAIN).unwrap().node_id().clone()
}

#[test]
fn a_node_reads_its_own_layer_as_a_node_and_an_earlier_one_as_a_source() {
    let first = id("first");
    let second = id(SECOND_KIND);
    let third = id(THIRD_KIND);
    assert_eq!(link(Layer::Second, &second).unwrap(), InputId::Node(second.clone()));
    assert_eq!(
        link(Layer::Second, &first).unwrap(),
        InputId::Source(SourceId::new(first.as_str()).unwrap())
    );
    assert!(matches!(
        link(Layer::Second, &third),
        Err(TestError::Later(Layer::Second, ref input, Layer::Third)) if *input == third
    ));
    assert_eq!(
        link(Layer::First, &id(TILE_KIND)).unwrap(),
        InputId::Node(id(TILE_KIND))
    );
}

#[test]
fn inputs_keep_their_declared_order() {
    let s = SourceId::new("kit.Detail.JOINT_TOL").unwrap();
    let list = Inputs::new(Layer::Third)
        .node(&id(THIRD_KIND))
        .unwrap()
        .sources(std::slice::from_ref(&s))
        .nodes(&[id("first"), id(SECOND_KIND)])
        .unwrap()
        .finish();
    assert_eq!(list.len(), 4);
    assert_eq!(list[0], InputId::Node(id(THIRD_KIND)));
    assert_eq!(list[1], InputId::Source(s));
    assert!(matches!(&list[2], InputId::Source(x) if x.as_str() == id("first").as_str()));
    assert!(Inputs::new(Layer::First).node(&id(SECOND_KIND)).is_err());
}

#[test]
fn an_element_node_is_keyed_by_section_kind_and_key_and_encodes_its_output() {
    let code = Fingerprint::of_bytes(b"code");
    let inputs = Inputs::new(Layer::Second).node(&id("first")).unwrap();
    let rows_id = ElementId::of(SECTION, SECOND_KIND, MAIN).unwrap();
    let rows = ElementRows::new(rows_id.clone());
    let node = element_node(&code, SECOND_KIND, MAIN, inputs, move |_| {
        Ok(ElementOut {
            rows: rows.clone(),
            keep_outs: Vec::new(),
            facts: 7_u32,
            layout: (),
        })
    })
    .unwrap();
    assert_eq!(node.id(), rows_id.node_id());
    assert_eq!(node.kind(), SECOND_KIND);
    assert_eq!(*node.code(), code);
    let params = cache::FingerprintBuilder::new(&params_domain(SECTION))
        .str(SECOND_KIND)
        .str(MAIN)
        .finish();
    assert_eq!(*node.params(), params);
    assert_eq!(params_domain(SECTION), "seoul.test.params");
    let out = (node.build_fn())(&BuildInputs::new(BTreeMap::new())).unwrap();
    let back: ElementOut<u32> = graph::decode(out.as_bytes()).unwrap();
    assert_eq!(back.facts, 7);
    assert_eq!(back.rows.id, rows_id);
    let bad: Result<_, TestError> = element_node(&code, "bad kind", MAIN, Inputs::new(Layer::First), |_| {
        Ok(ElementOut {
            rows: ElementRows::new(ElementId::of(SECTION, "x", MAIN).unwrap()),
            keep_outs: Vec::new(),
            facts: (),
            layout: (),
        })
    });
    assert!(matches!(bad, Err(TestError::Core(SeoulError::Element { .. }))));
}

#[test]
fn an_element_out_round_trips() {
    let id = ElementId::of(SECTION, "rib", "l1.f1.007").unwrap();
    let raw = geom::Solid::Ball(geom::solid::Ball::new(geom::Vec3::ZERO, 1.0).unwrap());
    let keep = KeepOut::inflated(
        id.node_id().clone(),
        KeepOutClass::new(CLASS).unwrap(),
        &raw,
        Clearance::new(CLEARANCE, 0.0).unwrap(),
    )
    .unwrap();
    let out = ElementOut {
        rows: ElementRows::new(id),
        keep_outs: vec![keep],
        facts: vec![1.5_f64, 2.5],
        layout: (),
    };
    let bytes = graph::encode(&out).unwrap();
    let back: ElementOut<Vec<f64>> = graph::decode(bytes.as_bytes()).unwrap();
    assert_eq!(back, out);
}
