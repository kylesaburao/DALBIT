//! The Roof's row names as the Python writes them: the Meta group, the components, the sourceId patterns and the
//! model names. Each cites its Python constant; the functions fill a pattern's fields the way its `%` format does.

use seoul_core::facts::tower_key::TowerKey;

/// Meta group of every Roof row (`GROUP`, `seoul_roof_ribs_layout.py:36` and its siblings).
pub const GROUP: &str = "roof";
/// Every Roof sourceId's start (`house.roof.`).
pub const HOUSE_ROOF: &str = "house.roof";

/// sourceId kind segments.
pub mod source {
    /// `RIB_ID` (`seoul_roof_ribs_layout.py:37`).
    pub const RIB: &str = "rib";
    /// `NODE_ID` (`seoul_roof_ribs_layout.py:38`).
    pub const NODE: &str = "node";
    /// `BOARD_ID` (`seoul_roof_deck_base.py:31`).
    pub const DECK: &str = "deck";
    /// `SOURCE_COURSE` (`seoul_roof_skin.py:98`).
    pub const SKIN_COURSE: &str = "skin_course";
    /// `SOURCE_CAP` (`seoul_roof_skin.py:99`).
    pub const SPINE_CAP: &str = "spine_cap";
    /// `SOURCE_CROWN` (`seoul_roof_skin.py:100`).
    pub const CROWN_CAP: &str = "crown_cap";
    /// `SPINE_ID` (`seoul_roof_spines.py:124`).
    pub const SPINE: &str = "spine";
    /// `CROWN_ID` (`seoul_roof_spines.py:125`).
    pub const SPINE_CROWN: &str = "spine_crown";
    /// `H_MOUTH` (`seoul_roof_edges.py:83`).
    pub const MOUTH_EDGE: &str = "mouth_edge";
    /// `H_TOWER` (`seoul_roof_edges.py:83`).
    pub const TOWER_EDGE: &str = "tower_edge";
    /// `H_SPINE` (`seoul_roof_edges.py:83`).
    pub const SPINE_LIGHT: &str = "spine_light";
    /// `H_RETURN` (`seoul_roof_edges.py:91`).
    pub const RETURN_EDGE: &str = "return_edge";
    /// `SOURCE` (`seoul_roof_curb.py:68`).
    pub const FIN_CURB: &str = "fin_curb";
    /// The one crown's number (`CROWN_ID`'s and `SOURCE_CROWN`'s `001`).
    pub const ONLY: u32 = 1;
}

/// Rib families, the second field of a rib's sourceId and key (`FIRST`, `SECOND`, `CROSS`,
/// `seoul_roof_ribs_layout.py:43`).
pub mod family {
    /// The first family.
    pub const FIRST: u32 = 0;
    /// The second family.
    pub const SECOND: u32 = 1;
    /// The diamond cross pieces.
    pub const CROSS: u32 = 2;
}

/// Envelope roles (`seoul_roof_envelopes.py:46`; `ENV_ID`, `:47`).
pub mod envelope {
    /// `ENV_SPINE`.
    pub const SPINE: &str = "spine";
    /// `ENV_MOUTH`.
    pub const MOUTH: &str = "mouth_edge";
    /// `ENV_TOWER_EDGE`.
    pub const TOWER_EDGE: &str = "tower_edge";
    /// `ENV_SHELL`.
    pub const SHELL: &str = "shell";
}

/// Meta components.
pub mod component {
    /// `C_RIB` (`seoul_roof_ribs_layout.py:39`).
    pub const RIB: &str = "rib";
    /// `C_FILL` (`:39`).
    pub const RIB_FILL: &str = "rib_fill";
    /// `C_CAP` (`:40`).
    pub const RIB_CAP: &str = "rib_cap";
    /// `C_PLATE` (`:41`).
    pub const NODE_PLATE: &str = "node_plate";
    /// `C_BOLT` (`:41`).
    pub const NODE_BOLT: &str = "node_bolt";
    /// `C_NODE_TENON` (`:41`).
    pub const NODE_TENON: &str = "node_tenon";
    /// `C_BEAM` (`seoul_roof_edges.py:84`).
    pub const EDGE_BEAM: &str = "edge_beam";
    /// `C_CORE` (`:84`).
    pub const EDGE_CORE: &str = "edge_core";
    /// `C_END` (`:84`).
    pub const END_PLATE: &str = "end_plate";
    /// `C_SPRINGER` (`:84`).
    pub const SPRINGER: &str = "springer";
    /// `C_LINE` (`:85`).
    pub const LIGHT_LINE: &str = "light_line";
    /// `C_UPLIGHT` (`:85`).
    pub const UPLIGHT: &str = "uplight";
    /// `C_TOWER_EDGE` (`:85`).
    pub const TOWER_EDGE: &str = "tower_edge";
    /// `C_LINE_FILL` (`:86`).
    pub const LIGHT_FILL: &str = "light_fill";
    /// `C_CUT_FILL` (`seoul_roof_edges_return.py:54`).
    pub const END_FILL: &str = "end_fill";
    /// `C_END_PLATE` (`seoul_roof_spines.py:127`).
    pub const SPINE_END_PLATE: &str = "spine_end_plate";
    /// `C_HEEL` (`:127`).
    pub const SPINE_HEEL: &str = "spine_heel";
    /// `C_FLANGE` (`:127`).
    pub const SPINE_FLANGE: &str = "spine_flange";
    /// `C_CHORD_TOP` (`:128`).
    pub const SPINE_CHORD_TOP: &str = "spine_chord_top";
    /// `C_CHORD_BOTTOM` (`:128`).
    pub const SPINE_CHORD_BOTTOM: &str = "spine_chord_bottom";
    /// `C_OAK_SIDE` (`:129`).
    pub const SPINE_OAK_SIDE: &str = "spine_oak_side";
    /// `C_OAK_SOFFIT` (`:129`).
    pub const SPINE_OAK_SOFFIT: &str = "spine_oak_soffit";
    /// `C_GUSSET` (`:130`).
    pub const SPINE_GUSSET: &str = "spine_gusset";
    /// `C_VERTICAL` (`:130`).
    pub const SPINE_VERTICAL: &str = "spine_vertical";
    /// `C_DIAGONAL` (`:130`).
    pub const SPINE_DIAGONAL: &str = "spine_diagonal";
    /// `C_BOLT` (`:130`).
    pub const SPINE_BOLT_CAP: &str = "spine_bolt_cap";
    /// `C_HUB` (`:131`).
    pub const SPINE_HUB: &str = "spine_hub";
    /// `C_BOSS` (`:131`).
    pub const SPINE_HUB_BOSS: &str = "spine_hub_boss";
    /// `C_MEDALLION` (`:131`).
    pub const SPINE_HUB_MEDALLION: &str = "spine_hub_medallion";
    /// `C_HUB_BOLT` (`:131`).
    pub const SPINE_HUB_BOLT_CAP: &str = "spine_hub_bolt_cap";
    /// `C_BOARD` (`seoul_roof_deck_base.py:32`).
    pub const DECK_BOARD: &str = "deck_board";
    /// `C_BOARD_CUT` (`:32`).
    pub const DECK_BOARD_CUT: &str = "deck_board_cut";
    /// `K_SHINGLE` (`seoul_roof_skin.py:101`).
    pub const SHINGLE: &str = "shingle";
    /// `K_END` (`:101`).
    pub const SHINGLE_END: &str = "shingle_end";
    /// `K_RAISED` (`:101`).
    pub const RAISED_TILE: &str = "raised_tile";
    /// `K_CAP` (`:101`).
    pub const SPINE_CAP: &str = "spine_cap";
    /// `K_CROWN` (`:101`).
    pub const CROWN_CAP: &str = "crown_cap";
    /// `C_CURB` (`seoul_roof_curb.py:69`).
    pub const FIN_CURB: &str = "fin_curb";
}

/// Model names.
pub mod model {
    /// `MODEL_LATTICE`'s stem (`seoul_roof_ribs_layout.py:35`).
    pub const LATTICE: &str = "Lattice";
    /// `MODEL_DECK`'s stem (`seoul_roof_deck_base.py:29`).
    pub const DECK: &str = "Deck";
    /// `SKIN_MODEL`, and `CHUNK_NAME`'s stem (`seoul_roof_skin.py:95`, `:96`).
    pub const SKIN: &str = "Skin";
    /// `CURB_MODEL` (`seoul_roof_curb.py:66`).
    pub const CURB: &str = "Curb";
    /// `MODEL_MOUTH`'s stem (`seoul_roof_edges.py:87`).
    pub const MOUTH: &str = "RoofMouth";
    /// `MODEL_TOWER`'s stem (`:88`).
    pub const TOWER_EDGE: &str = "RoofTowerEdge";
    /// `MODEL_SPINE`'s stem (`:89`).
    pub const SPINE_LIGHTS: &str = "RoofSpineLights";
    /// `MODEL_RETURN`'s stem (`:90`).
    pub const RETURN: &str = "RoofReturn";
    /// `MODEL_SPINE`'s stem (`seoul_roof_spines.py:120`).
    pub const SPINE: &str = "RoofSpine";
    /// `MODEL_CROWN` (`seoul_roof_spines.py:121`).
    pub const CROWN: &str = "RoofCrown";
}

/// `house.roof.rib.<lobe>.<family>.<index:03>`.
#[must_use]
pub fn rib_id(lobe: u32, family: u32, index: u32) -> String {
    format!("{HOUSE_ROOF}.{}.{lobe}.{family}.{index:03}", source::RIB)
}

/// `house.roof.node.<lobe>.<number:04>`.
#[must_use]
pub fn node_id(lobe: u32, number: u32) -> String {
    format!("{HOUSE_ROOF}.{}.{lobe}.{number:04}", source::NODE)
}

/// `house.roof.deck.<lobe>.<pass>.<bay:03>.<board:03>`.
#[must_use]
pub fn board_id(lobe: u32, pass: u32, bay: u32, board: u32) -> String {
    format!("{HOUSE_ROOF}.{}.{lobe}.{pass}.{bay:03}.{board:03}", source::DECK)
}

/// `house.roof.skin_course.<course:04>`.
#[must_use]
pub fn course_id(course: u32) -> String {
    format!("{HOUSE_ROOF}.{}.{course:04}", source::SKIN_COURSE)
}

/// `house.roof.<kind>.<n:03>`: the spine caps', the crowns', the edges' (mouth, tower edge, spine light, return) and
/// the envelopes' Ids (`HOUSE_ID`, `ENV_ID`, `SOURCE_CAP`).
#[must_use]
pub fn numbered_id(kind: &str, n: u32) -> String {
    format!("{HOUSE_ROOF}.{kind}.{n:03}")
}

/// `house.roof.spine.<tower>.<bay:03>`.
#[must_use]
pub fn spine_id(tower: TowerKey, bay: u32) -> String {
    format!("{HOUSE_ROOF}.{}.{}.{bay:03}", source::SPINE, tower.key())
}

/// `house.roof.fin_curb.<tower>.<fin>`.
#[must_use]
pub fn curb_id(tower: TowerKey, fin: u32) -> String {
    format!("{HOUSE_ROOF}.{}.{}.{fin}", source::FIN_CURB, tower.key())
}

/// A chunked model's name, `<stem><n:02>` (`Lattice%02d`, `Deck%02d`, `Skin%02d`).
#[must_use]
pub fn chunk_model(stem: &str, n: u32) -> String {
    format!("{stem}{n:02}")
}

/// A spine's model, `RoofSpine<tower><chunk:02>`.
#[must_use]
pub fn spine_model(tower: TowerKey, chunk: u32) -> String {
    format!("{}{}{chunk:02}", model::SPINE, tower.key())
}

/// A model named for one tower (`RoofTowerEdge<T>`, `RoofSpineLights<T>`, `RoofReturn<T>`) or two
/// (`RoofMouth<A><B>`): the stem and the keys run together.
#[must_use]
pub fn tower_model(stem: &str, towers: &[TowerKey]) -> String {
    let mut out = stem.to_owned();
    for t in towers {
        out.push_str(t.key());
    }
    out
}
