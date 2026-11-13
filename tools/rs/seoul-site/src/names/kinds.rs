//! The Site's node kinds (`docs/detail-notes/64/rust-site.md` section 4), one table: each kind's id segment, the layer
//! its nodes run in and its key pattern. Node ids are `seoul.site.<kind>.<key>`; [`crate::names::ids`] builds them.

/// The layers, in run order (one graph per layer). A node's input from an earlier layer enters its graph as a source
/// item of the same id text.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum Layer {
    /// Layer 1: the inputs (the DistrictPlan, Below and Site pages, the archive).
    Interface,
    /// Layer 2: the keep-out producers (footprints, drum, columns, the frame with the district's roads, the openings,
    /// the service heads, the plate).
    Primary,
    /// Layer 3: the fills (paving, kerbs, walks, paths, the yard, the heads' pavilions, the lawn).
    Fill,
    /// Layer 4: the pieces that read every fill's surfaces (ring furniture, path lamps, groves).
    Pieces,
    /// Layer 5: the checks.
    Check,
}

/// `site.district.main`: DistrictPlan's GROUND, PLACES.D, STREETS and BLOCKS values the Site reads.
pub const DISTRICT: &str = "district";
/// `site.district_block.main`: the District block (Boulevard, ServiceRoad, Yard, PlateCuts), held from the Python Site
/// page (`oracle::STAGE_A_PAGE`).
pub const DISTRICT_BLOCK: &str = "district_block";
/// `site.openings.main`: Below's PlateOpenings.
pub const OPENINGS: &str = "openings";
/// `site.archive.main`: the archive's outlines the Site reads (portal columns and footings, exits, entries, ground
/// objects, the drum's radius).
pub const ARCHIVE: &str = "archive";
/// `site.footprint.<T>`: a tower's footprint (Stage A the Python's rebuilt, Stage B seoul-facades').
pub const FOOTPRINT: &str = "footprint";
/// `site.drum.main`: the drum's disc.
pub const DRUM: &str = "drum";
/// `site.columns.main`: the portal columns' outlines.
pub const COLUMNS: &str = "columns";
/// `site.frame.main`: the Site's frame (`seoul_landscape_base.Site`): bounds, the ground's run east, the roads and
/// boulevard rects, the forecourt, the north promenade's line, the exits' landings.
pub const FRAME: &str = "frame";
/// `site.opening.<opening>`: the truck ramp's trench or one of Below's shafts on the site.
pub const OPENING: &str = "opening";
/// `site.head.<head>`: a service head's box, walls, eaves and door face.
pub const HEAD: &str = "head";
/// `site.plate.main`: the plate's cuts (closed from below by the Site) and the plate outside them.
pub const PLATE: &str = "plate";
/// `site.plaza.<course>`: the ring plaza's courses.
pub const PLAZA: &str = "plaza";
/// `site.apron.<T>`: the plaza's stone between a tower's footprint polygon and what stands at grade (Stage B).
pub const APRON: &str = "apron";
/// `site.entry.<part>`: the entry plaza.
pub const ENTRY: &str = "entry";
/// `site.forecourt.<n>`: a boulevard walk's strip paved on to the entry plaza.
pub const FORECOURT: &str = "forecourt";
/// `site.exit.<nnn>`: one exit's paving, threshold and bollards.
pub const EXIT: &str = "exit";
/// `site.walk.<T>`: the walk round a tower's free faces.
pub const WALK: &str = "walk";
/// `site.face_kerb.<T>`: the dark-stone kerb along a tower's faces over the plaza.
pub const FACE_KERB: &str = "face_kerb";
/// `site.footpath.<path>`: a footpath group (south, north, link1, link2, yard).
pub const FOOTPATH: &str = "footpath";
/// `site.entrance_court.<T>`: the paved court before a tower's street door (Stage B; b6's plan, rust-facades.md section 8
/// item 8), with its benches and planters, joined to the tower's walk.
pub const ENTRANCE_COURT: &str = "entrance_court";
/// `site.yard.main`: the loading yard and its booth.
pub const YARD: &str = "yard";
/// `site.service_head.<head>`: a service head's pavilion, door, signs and path.
pub const SERVICE_HEAD: &str = "service_head";
/// `site.frames.main`: the kerbs round the ramp's trench, Below's openings and the heads.
pub const FRAMES: &str = "frames";
/// `site.approach.<opening>`: the landing before a door Below's head opens onto the site.
pub const APPROACH: &str = "approach";
/// `site.lawn.main`: the lawn.
pub const LAWN: &str = "lawn";
/// `site.ring_furniture.main`: the ring of trees, lamps, benches and bins.
pub const RING_FURNITURE: &str = "ring_furniture";
/// `site.path_lamps.main`: the lamps along the grounds' paths and walks.
pub const PATH_LAMPS: &str = "path_lamps";
/// `site.groves.main`: the groves (one seeded draw).
pub const GROVES: &str = "groves";
/// `site.check.<id>.<element>` and `site.check.<id>.main`.
pub const CHECK: &str = "check";

/// One kind: its id segment, layer and key pattern (as design section 4 writes it).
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

/// Every Site kind, in section 4's order.
pub const KINDS: [Kind; 29] = [
    kind(DISTRICT, Layer::Interface, "main"),
    kind(DISTRICT_BLOCK, Layer::Interface, "main"),
    kind(OPENINGS, Layer::Interface, "main"),
    kind(ARCHIVE, Layer::Interface, "main"),
    kind(FOOTPRINT, Layer::Primary, "<T>"),
    kind(DRUM, Layer::Primary, "main"),
    kind(COLUMNS, Layer::Primary, "main"),
    kind(FRAME, Layer::Primary, "main"),
    kind(OPENING, Layer::Primary, "<opening>"),
    kind(HEAD, Layer::Primary, "<head>"),
    kind(PLATE, Layer::Primary, "main"),
    kind(PLAZA, Layer::Fill, "<course>"),
    kind(APRON, Layer::Fill, "<T>"),
    kind(ENTRY, Layer::Fill, "<part>"),
    kind(FORECOURT, Layer::Fill, "<n>"),
    kind(EXIT, Layer::Fill, "<nnn>"),
    kind(WALK, Layer::Fill, "<T>"),
    kind(FACE_KERB, Layer::Fill, "<T>"),
    kind(FOOTPATH, Layer::Fill, "<path>"),
    kind(ENTRANCE_COURT, Layer::Fill, "<T>"),
    kind(YARD, Layer::Fill, "main"),
    kind(SERVICE_HEAD, Layer::Fill, "<head>"),
    kind(FRAMES, Layer::Fill, "main"),
    kind(APPROACH, Layer::Fill, "<opening>"),
    kind(LAWN, Layer::Fill, "main"),
    kind(RING_FURNITURE, Layer::Pieces, "main"),
    kind(PATH_LAMPS, Layer::Pieces, "main"),
    kind(GROVES, Layer::Pieces, "main"),
    kind(CHECK, Layer::Check, "<id>.<element> | <id>.main"),
];

/// The kinds that write rows or pieces, in `seoul_landscape.generate`'s call order (`seoul_landscape.py:1125`): page
/// assembly numbers each model family's chunk models and lays the Pieces in this order, so a part's chunk and a
/// piece's place are the Python's. The entrance courts (Stage B, no Python) follow the footpaths, since they read the
/// walks.
pub const FILL_ORDER: [&str; 17] = [
    PLAZA,
    APRON,
    ENTRY,
    FORECOURT,
    EXIT,
    WALK,
    FACE_KERB,
    FOOTPATH,
    ENTRANCE_COURT,
    YARD,
    SERVICE_HEAD,
    FRAMES,
    APPROACH,
    LAWN,
    RING_FURNITURE,
    PATH_LAMPS,
    GROVES,
];

/// The kind named `name`.
#[must_use]
pub fn kind_of(name: &str) -> Option<&'static Kind> {
    KINDS.iter().find(|k| k.name == name)
}
