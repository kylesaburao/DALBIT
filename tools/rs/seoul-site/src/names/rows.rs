//! The names the Site page writes, as the Python writes them: the model families (`seoul_landscape_base.Fam`, each
//! chunk model `<family><n>`), the Meta roles and sourceId pattern (`house_meta`), the piece kinds, and the section's
//! keys (its own and the held District block's).

/// The chunk models' families (`seoul_landscape_base.py:82`, `Fam`), in its order.
pub mod family {
    /// `PLAZA_SLABS`.
    pub const PLAZA_SLABS: &str = "PlazaSlabs";
    /// `PLAZA_BANDS`.
    pub const PLAZA_BANDS: &str = "PlazaBands";
    /// `PLAZA_KERB`.
    pub const PLAZA_KERB: &str = "PlazaKerb";
    /// `PLAZA_BED`.
    pub const PLAZA_BED: &str = "PlazaBed";
    /// `PLAZA_FOOT`.
    pub const PLAZA_FOOT: &str = "PlazaFoot";
    /// `ENTRY`.
    pub const ENTRY: &str = "Entry";
    /// `EXITS`.
    pub const EXITS: &str = "Exits";
    /// `PATHS`.
    pub const PATHS: &str = "Paths";
    /// `WALKS`.
    pub const WALKS: &str = "Walks";
    /// `KERBS`.
    pub const KERBS: &str = "Kerbs";
    /// `YARD`.
    pub const YARD: &str = "Yard";
    /// `SERVICE`.
    pub const SERVICE: &str = "Service";
    /// `LAWN`.
    pub const LAWN: &str = "Lawn";
    /// `DOOR`: a door leaf's gate model is its head's name and this (`North-east service stairDoor`), never chunked.
    pub const DOOR: &str = "Door";
    /// Every family, in `Fam`'s order.
    pub const ALL: [&str; 14] = [
        PLAZA_SLABS,
        PLAZA_BANDS,
        PLAZA_KERB,
        PLAZA_BED,
        PLAZA_FOOT,
        ENTRY,
        EXITS,
        PATHS,
        WALKS,
        KERBS,
        YARD,
        SERVICE,
        LAWN,
        DOOR,
    ];
}

/// A house part's sourceId: `house.site.<role>.001` (`seoul_landscape_base.house_meta`, `seoul_landscape_base.py:485`).
#[must_use]
pub fn house_source(role: &str) -> String {
    format!("{HOUSE_PREFIX}{role}{HOUSE_SUFFIX}")
}

/// A house sourceId's head.
pub const HOUSE_PREFIX: &str = "house.site.";
/// A house sourceId's tail.
pub const HOUSE_SUFFIX: &str = ".001";
/// A house part's Meta group.
pub const HOUSE_GROUP: &str = "site";
/// An exit's Meta component (its sourceId and group are its archive route's id and parent group).
pub const EXIT_COMPONENT: &str = "exit_paving";
/// An exit's Meta placement.
pub const EXIT_PLACEMENT: &str = "plaza";

/// The Meta roles (a house part's component), as `house_meta`'s callers write them.
pub mod role {
    /// The plaza's slabs and bands.
    pub const PLAZA_PAVING: &str = "plaza_paving";
    /// The plaza's kerb ring.
    pub const PLAZA_KERB: &str = "plaza_kerb";
    /// The plaza's joint bed.
    pub const PLAZA_BED: &str = "plaza_bed";
    /// The drum's foot course.
    pub const DRUM_FOOT: &str = "drum_foot";
    /// A portal column's collar.
    pub const COLUMN_COLLAR: &str = "column_collar";
    /// The entry plaza's paving.
    pub const ENTRY_PAVING: &str = "entry_paving";
    /// Its borders.
    pub const ENTRY_BORDER: &str = "entry_border";
    /// Its brass axis line.
    pub const ENTRY_AXIS: &str = "entry_axis";
    /// Its wordmark inlay.
    pub const ENTRY_INLAY: &str = "entry_inlay";
    /// Its totem.
    pub const ENTRY_TOTEM: &str = "entry_totem";
    /// A path, walk or forecourt strip (its placement the path's name).
    pub const PATH: &str = "path";
    /// A junction pad.
    pub const PATH_PAD: &str = "path_pad";
    /// The kerb along a tower's faces.
    pub const TOWER_KERB: &str = "tower_kerb";
    /// The yard.
    pub const YARD: &str = "yard";
    /// The yard's booth.
    pub const YARD_BOOTH: &str = "yard_booth";
    /// A service head's pavilion.
    pub const SERVICE_HEAD: &str = "service_head";
    /// A kerb round an opening, the ramp's trench or a head.
    pub const KERB: &str = "kerb";
    /// A landing before a door.
    pub const APPROACH: &str = "approach";
    /// The lawn.
    pub const LAWN: &str = "lawn";
}

/// The piece kinds (`seoul_landscape_base.py:107`, StreetKit's constructors; SeoulNames.Site.Pieces' values), in
/// `PIECE_KINDS` order: a Pieces row's kind is its index here plus one.
pub const PIECE_KINDS: [&str; 7] = ["tree", "grate", "lamp", "bench", "bollard", "bin", "planter"];

/// The Site section's own keys (`seoul_landscape_base.py:111`, `KEY_PIECES, KEY_KINDS, KEY_LOWEST`) and the District
/// block's (`seoul_site.DISTRICT_KEY`, `seoul_site.py:90`).
pub mod key {
    /// `Pieces`: {kind, x, y, z, yaw, seed} rows.
    pub const PIECES: &str = "Pieces";
    /// `PieceKinds`.
    pub const PIECE_KINDS: &str = "PieceKinds";
    /// `Lowest`: the lowest part corner's z.
    pub const LOWEST: &str = "Lowest";
    /// `District`.
    pub const DISTRICT: &str = crate::consts::site::DISTRICT_KEY;
    /// `District.Boulevard`.
    pub const BOULEVARD: &str = "Boulevard";
    /// `District.ServiceRoad`.
    pub const SERVICE_ROAD: &str = "ServiceRoad";
    /// `District.Yard`.
    pub const YARD: &str = "Yard";
    /// `District.PlateCuts`.
    pub const PLATE_CUTS: &str = "PlateCuts";
    /// `Boulevard.y`, a leg's `y`.
    pub const Y: &str = "y";
    /// A leg's `x`.
    pub const X: &str = "x";
    /// `Boulevard.endX`.
    pub const END_X: &str = "endX";
    /// `ServiceRoad.legs`.
    pub const LEGS: &str = "legs";
    /// `ServiceRoad.half`.
    pub const HALF: &str = "half";
    /// `ServiceRoad.sidewalk`.
    pub const SIDEWALK: &str = "sidewalk";
    /// A rect's corners, `{x0, y0, x1, y1}` (the Yard, each PlateCut, each of Below's PlateOpenings).
    pub const RECT: [&str; 4] = ["x0", "y0", "x1", "y1"];
    /// Below's `PlateOpenings`.
    pub const PLATE_OPENINGS: &str = "PlateOpenings";
    /// An opening's `name`.
    pub const NAME: &str = "name";
    /// An opening's door face (`W`, `S`, `E`, `N`, or empty).
    pub const DOOR: &str = crate::consts::site::DOOR_KEY;
    /// An opening's door span's start.
    pub const DOOR_FROM: &str = "door_from";
    /// Its end.
    pub const DOOR_TO: &str = "door_to";
}
