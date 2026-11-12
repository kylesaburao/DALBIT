//! The Roof's node kinds (`docs/detail-notes/62/rust-roof.md` section 5), one table: each kind's id segment, the layer
//! its nodes run in and its key pattern. Node ids are `seoul.roof.<kind>.<key>`; [`crate::names::ids`] builds them.

/// The layers, in run order (design section 5's Layer column; ruling 1: one graph per layer). A node's input from an
/// earlier layer enters its graph as a source item of the same id text.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum Layer {
    /// Layer 1: the interface nodes (other sections' facts the Roof reads, and the page peers).
    Interface,
    /// Layer 2: the primaries, their keep-outs and the exported facts.
    Primary,
    /// Towers' shoes (`towers.shoes.all`), after the Roof's springs.
    Shoes,
    /// The Roof's envelopes, after the shoes.
    Envelopes,
    /// Layer 3: the fills.
    Fill,
    /// Layer 4: the checks.
    Check,
}

/// `roof.peers.<Stadium|Towers|Production>`.
pub const PEERS: &str = "peers";
/// `roof.trusses.main`.
pub const TRUSSES: &str = "trusses";
/// `roof.band.main`.
pub const BAND: &str = "band";
/// `roof.tower.<T>`.
pub const TOWER: &str = "tower";
/// `roof.fin.<T>`.
pub const FIN: &str = "fin";
/// `roof.slot.<T>`.
pub const SLOT: &str = "slot";
/// `roof.keepoff.<T>`.
pub const KEEPOFF: &str = "keepoff";
/// `roof.seat.<T>`.
pub const SEAT: &str = "seat";
/// `roof.shell.main`.
pub const SHELL: &str = "shell";
/// `roof.spine_curve.<T>`.
pub const SPINE_CURVE: &str = "spine_curve";
/// `roof.end_frames.main`.
pub const END_FRAMES: &str = "end_frames";
/// `roof.mouth.<AB>`.
pub const MOUTH: &str = "mouth";
/// `roof.arrival.<AB>`.
pub const ARRIVAL: &str = "arrival";
/// `roof.tower_edge.<T>`.
pub const TOWER_EDGE: &str = "tower_edge";
/// `roof.spine_lights.<T>`.
pub const SPINE_LIGHTS: &str = "spine_lights";
/// `roof.spine.<T>`.
pub const SPINE: &str = "spine";
/// `roof.spine_crown.main`.
pub const SPINE_CROWN: &str = "spine_crown";
/// `roof.facts.main`.
pub const FACTS: &str = "facts";
/// `roof.envelopes.main`.
pub const ENVELOPES: &str = "envelopes";
/// `roof.lines.l<k>`.
pub const LINES: &str = "lines";
/// `roof.ribframes.l<k>.f<fam>.<idx:03>`.
pub const RIBFRAMES: &str = "ribframes";
/// `roof.crossings.l<k>`.
pub const CROSSINGS: &str = "crossings";
/// `roof.nodes.l<k>.<first idx>`.
pub const NODES: &str = "nodes";
/// `roof.rib.l<k>.f<fam>.<idx:03>`.
pub const RIB: &str = "rib";
/// `roof.cross.l<k>`.
pub const CROSS: &str = "cross";
/// `roof.skin_domain.l<k>`.
pub const SKIN_DOMAIN: &str = "skin_domain";
/// `roof.skin_low.l<k>.b<bay>`.
pub const SKIN_LOW: &str = "skin_low";
/// `roof.skin_high.l<k>.b<bay>`.
pub const SKIN_HIGH: &str = "skin_high";
/// `roof.skin_cap.<T>`.
pub const SKIN_CAP: &str = "skin_cap";
/// `roof.skin_crown.main`.
pub const SKIN_CROWN: &str = "skin_crown";
/// `roof.deck_cover.l<k>`.
pub const DECK_COVER: &str = "deck_cover";
/// `roof.deck_run.l<k>.p<pass>.b<bay:03>`.
pub const DECK_RUN: &str = "deck_run";
/// `roof.curb.<T>`.
pub const CURB: &str = "curb";
/// `roof.contacts.<n>`.
pub const CONTACTS: &str = "contacts";
/// `roof.check.<id>.<element>` and `roof.check.<id>.main`.
pub const CHECK: &str = "check";
/// `roof.forks.main`.
pub const FORKS: &str = "forks";

/// One kind: its id segment, layer and key pattern (as design section 5 writes it).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Kind {
    /// The id segment.
    pub name: &'static str,
    /// The layer its nodes run in.
    pub layer: Layer,
    /// The key pattern.
    pub key: &'static str,
}

const fn kind(name: &'static str, layer: Layer, key: &'static str) -> Kind {
    Kind { name, layer, key }
}

/// Every Roof kind, in section 5's order.
pub const KINDS: [Kind; 36] = [
    kind(PEERS, Layer::Interface, "<Section>"),
    kind(TRUSSES, Layer::Primary, "main"),
    kind(BAND, Layer::Primary, "main"),
    kind(TOWER, Layer::Primary, "<T>"),
    kind(FIN, Layer::Primary, "<T>"),
    kind(SLOT, Layer::Primary, "<T>"),
    kind(KEEPOFF, Layer::Primary, "<T>"),
    kind(SEAT, Layer::Primary, "<T>"),
    kind(SHELL, Layer::Primary, "main"),
    kind(SPINE_CURVE, Layer::Primary, "<T>"),
    kind(END_FRAMES, Layer::Primary, "main"),
    kind(MOUTH, Layer::Primary, "<AB>"),
    kind(ARRIVAL, Layer::Primary, "<AB>"),
    kind(TOWER_EDGE, Layer::Primary, "<T>"),
    kind(SPINE_LIGHTS, Layer::Primary, "<T>"),
    kind(SPINE, Layer::Primary, "<T>"),
    kind(SPINE_CROWN, Layer::Primary, "main"),
    kind(FACTS, Layer::Primary, "main"),
    kind(ENVELOPES, Layer::Envelopes, "main"),
    kind(LINES, Layer::Fill, "l<k>"),
    kind(RIBFRAMES, Layer::Fill, "l<k>.f<fam>.<idx:03>"),
    kind(CROSSINGS, Layer::Fill, "l<k>"),
    kind(NODES, Layer::Fill, "l<k>.<first idx>"),
    kind(RIB, Layer::Fill, "l<k>.f<fam>.<idx:03>"),
    kind(CROSS, Layer::Fill, "l<k>"),
    kind(SKIN_DOMAIN, Layer::Fill, "l<k>"),
    kind(SKIN_LOW, Layer::Fill, "l<k>.b<bay>"),
    kind(SKIN_HIGH, Layer::Fill, "l<k>.b<bay>"),
    kind(SKIN_CAP, Layer::Fill, "<T>"),
    kind(SKIN_CROWN, Layer::Fill, "main"),
    kind(DECK_COVER, Layer::Fill, "l<k>"),
    kind(DECK_RUN, Layer::Fill, "l<k>.p<pass>.b<bay:03>"),
    kind(CURB, Layer::Fill, "<T>"),
    kind(CONTACTS, Layer::Check, "<n>"),
    kind(CHECK, Layer::Check, "<id>.<element> | <id>.main"),
    kind(FORKS, Layer::Check, "main"),
];

/// The kind named `name`.
#[must_use]
pub fn kind_of(name: &str) -> Option<&'static Kind> {
    KINDS.iter().find(|k| k.name == name)
}
