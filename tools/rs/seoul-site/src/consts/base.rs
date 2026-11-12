//! `studio/context/seoul_landscape_base.py`'s values ([`BASE_PY`]): the design values `D`
//! (`seoul_landscape_base.py:116`)
//! by entry, each `D_<KEY>` with its line, and the overlay layers. Entries that derive from another home are not
//! copied:
//! `kerb_arc`, `foot_arc`, `band_arc` and `lawn_strip` are multiples of the house grid (DistrictPlan's
//! `PLACES.D.joint_step`, [`GRID_MULTIPLES`]), `min_piece` is [`MIN_PIECE`](crate::consts::geom::MIN_PIECE), and
//! `lawn_drop` is [`D_TILE_T`] plus Kit.Detail's `COPLANAR_SET`.

use crate::consts::{PyNumber, py};

/// The file.
pub const BASE_PY: &str = "studio/context/seoul_landscape_base.py";

/// `D["plaza_r"]` (`seoul_landscape_base.py:117`): the ring plaza's outer edge.
pub const D_PLAZA_R: f64 = 340.0;
/// `D["foot"]` (`seoul_landscape_base.py:118`): the dark-stone foot course at the drum's foot.
pub const D_FOOT: f64 = 4.0;
/// `D["kerb"]` (`seoul_landscape_base.py:119`): the dark-stone kerb ring at the plaza's edge.
pub const D_KERB: f64 = 2.0;
/// `D["bed_ring"]` (`seoul_landscape_base.py:121`): the plaza's joint bed: rings this deep.
pub const D_BED_RING: f64 = 30.0;
/// `D["bed_arc"]` (`seoul_landscape_base.py:121`): the plaza's joint bed: pieces this long.
pub const D_BED_ARC: f64 = 30.0;
/// `D["tile_t"]` (`seoul_landscape_base.py:122`): a slab's thickness.
pub const D_TILE_T: f64 = 0.3;
/// `D["border"]` (`seoul_landscape_base.py:124`): the entry plaza's dark-stone borders.
pub const D_BORDER: f64 = 3.0;
/// `D["collar"]` (`seoul_landscape_base.py:125`): the dark-stone collar round each portal column.
pub const D_COLLAR: f64 = 4.0;
/// `D["walk"]` (`seoul_landscape_base.py:126`): the walks round each tower's foundation.
pub const D_WALK: f64 = 12.0;
/// `D["primary"]` (`seoul_landscape_base.py:127`): a primary route's width.
pub const D_PRIMARY: f64 = 12.0;
/// `D["path"]` (`seoul_landscape_base.py:127`): another footpath's width.
pub const D_PATH: f64 = 8.0;
/// `D["pad"]` (`seoul_landscape_base.py:128`): a junction pad's reach past the paths it joins.
pub const D_PAD: f64 = 2.0;
/// `D["link"]` (`seoul_landscape_base.py:129`): the boulevard's links run this far off its sidewalks.
pub const D_LINK: f64 = 76.0;
/// `D["link_in"]` (`seoul_landscape_base.py:130`): the links' legs this far in from the service road's walk.
pub const D_LINK_IN: f64 = 18.0;
/// `D["lawn_ring"]` (`seoul_landscape_base.py:132`): a polar ring of lawn this far past the plaza's edge.
pub const D_LAWN_RING: f64 = 12.0;
/// `D["tree_r"]` (`seoul_landscape_base.py:133`): the ring of trees' radius.
pub const D_TREE_R: f64 = 325.0;
/// `D["tree_arc"]` (`seoul_landscape_base.py:133`): the ring of trees' pitch along the arc.
pub const D_TREE_ARC: f64 = 40.0;
/// `D["tree_clear"]` (`seoul_landscape_base.py:134`): a grove tree's trunk this far from any path, building or
/// foundation at least.
pub const D_TREE_CLEAR: f64 = 12.0;
/// `D["tree_pitch"]` (`seoul_landscape_base.py:135`): grove trees this far apart at least.
pub const D_TREE_PITCH: f64 = 18.0;
/// `D["groves"]` (`seoul_landscape_base.py:136`): the grove centres.
pub const D_GROVES: f64 = 12.0;
/// `D["grove_r"]` (`seoul_landscape_base.py:136`): a grove's reach.
pub const D_GROVE_R: f64 = 55.0;
/// `D["seed"]` (`seoul_landscape_base.py:136`): the groves' and ring trees' draw.
pub const D_SEED: f64 = 4207.0;
/// `D["lamp_step"]` (`seoul_landscape_base.py:137`): lamps along the grounds' paths and walks this far apart.
pub const D_LAMP_STEP: f64 = 40.0;
/// `D["lamp_off"]` (`seoul_landscape_base.py:137`): a path lamp this far off the path's edge.
pub const D_LAMP_OFF: f64 = 1.5;
/// `D["exit_band_out"]` (`seoul_landscape_base.py:138`): each exit's threshold slab this much wider than its route
/// each side.
pub const D_EXIT_BAND_OUT: f64 = 2.0;
/// `D["threshold"]` (`seoul_landscape_base.py:139`): the threshold slab's depth out from the drum.
pub const D_THRESHOLD: f64 = 6.0;
/// `D["bollard_off"]` (`seoul_landscape_base.py:140`): an exit's bollards this far outside its band.
pub const D_BOLLARD_OFF: f64 = 1.5;
/// `D["entry_bollard"]` (`seoul_landscape_base.py:141`): bollards across the boulevard's end this far apart.
pub const D_ENTRY_BOLLARD: f64 = 6.0;
/// `D["yard_panel"]` (`seoul_landscape_base.py:142`): the yard's concrete pour panels.
pub const D_YARD_PANEL: f64 = 20.0;
/// `D["mark"]` (`seoul_landscape_base.py:143`): a yard marking's line width.
pub const D_MARK: f64 = 0.5;
/// `D["mark_in"]` (`seoul_landscape_base.py:143`): a yard marking's inset.
pub const D_MARK_IN: f64 = 2.0;
/// `D["bay"]` (`seoul_landscape_base.py:143`): a truck bay's width.
pub const D_BAY: f64 = 14.0;
/// `D["bay_d"]` (`seoul_landscape_base.py:143`): a truck bay's depth.
pub const D_BAY_D: f64 = 40.0;
/// `D["bays"]` (`seoul_landscape_base.py:143`): the truck bays.
pub const D_BAYS: f64 = 3.0;
/// `D["pavilion_h"]` (`seoul_landscape_base.py:145`): a service head's walls' height.
pub const D_PAVILION_H: f64 = 14.0;
/// `D["wall"]` (`seoul_landscape_base.py:146`): a service head's walls.
pub const D_WALL: f64 = 1.0;
/// `D["roof"]` (`seoul_landscape_base.py:146`): a service head's roof.
pub const D_ROOF: f64 = 1.0;
/// `D["door"]` (`seoul_landscape_base.py:146`): a service head's door width.
pub const D_DOOR: f64 = 6.0;
/// `D["rail_h"]` (`seoul_landscape_base.py:147`): the ramp's guard rail's height.
pub const D_RAIL_H: f64 = 3.5;
/// `D["post"]` (`seoul_landscape_base.py:147`): a rail post's side.
pub const D_POST: f64 = 0.3;
/// `D["sign_h"]` (`seoul_landscape_base.py:149`): a lettered plate's height.
pub const D_SIGN_H: f64 = 0.8;
/// `D["sign_t"]` (`seoul_landscape_base.py:149`): a lettered plate's proud depth.
pub const D_SIGN_T: f64 = 0.1;
/// `D["sign_gap"]` (`seoul_landscape_base.py:149`): the gap between a sign's rows.
pub const D_SIGN_GAP: f64 = 0.3;
/// `D["glyph"]` (`seoul_landscape_base.py:150`): the wordmark inlay's glyph unit.
pub const D_GLYPH: f64 = 1.25;
/// `D["stroke"]` (`seoul_landscape_base.py:150`): the wordmark inlay's stroke width.
pub const D_STROKE: f64 = 0.75;
/// `D["hole_tol"]` (`seoul_landscape_base.py:151`): the coverage check: a gap this near a top is a joint.
pub const D_HOLE_TOL: f64 = 0.4;
/// `D["walk_step"]` (`seoul_landscape_base.py:153`): the walkability flood's cell.
pub const D_WALK_STEP: f64 = 4.0;
/// `D["frame"]` (`seoul_landscape_base.py:154`): the dark-stone kerb round each opening and head and along each
/// tower's faces over the plaza.
pub const D_FRAME: f64 = 6.0;
/// `D["approach"]` (`seoul_landscape_base.py:156`): a dark-stone landing this wide and deep before a door.
pub const D_APPROACH: f64 = 16.0;
/// `D["rail_step"]` (`seoul_landscape_base.py:157`): the ramp's guard rail: a post this far apart.
pub const D_RAIL_STEP: f64 = 4.0;
/// `D["kerb_step"]` (`seoul_landscape_base.py:158`): where an owner crosses a kerb, the kerb runs in lengths this
/// short.
pub const D_KERB_STEP: f64 = 1.0;
/// `D["booth"]` (`seoul_landscape_base.py:144`): the guard booth's width, depth, height and base.
pub const D_BOOTH: [f64; 4] = [8.0, 8.0, 9.0, 1.0];
/// `D["totem"]` (`seoul_landscape_base.py:148`): the wayfinding totem's width, depth, height, base and cap.
pub const D_TOTEM: [f64; 5] = [3.0, 1.0, 12.0, 0.6, 0.4];

/// The `D` entries that are a multiple of the house grid (`GRID`), as (key, line, multiple).
pub const GRID_MULTIPLES: [(&str, usize, f64); 4] = [
    ("kerb_arc", 120, 2.0),
    ("foot_arc", 120, 1.0),
    ("band_arc", 120, 2.0),
    ("lawn_strip", 131, 1.0),
];

/// The overlay layers (`seoul_landscape_base.py:163-165`): an overlay's top is its layer's count of Kit.Detail's
/// `COPLANAR_SET` steps over the paving (`L(n)`).
pub mod layer {
    /// `L_FOOT`.
    pub const L_FOOT: u32 = 1;
    /// `L_EXIT`.
    pub const L_EXIT: u32 = 2;
    /// `L_EXIT_LINE`.
    pub const L_EXIT_LINE: u32 = 3;
    /// `L_THRESHOLD`.
    pub const L_THRESHOLD: u32 = 3;
    /// `L_THRESHOLD_LINE`.
    pub const L_THRESHOLD_LINE: u32 = 4;
    /// `L_WALK`.
    pub const L_WALK: u32 = 3;
    /// `L_BORDER`.
    pub const L_BORDER: u32 = 5;
    /// `L_COLLAR`.
    pub const L_COLLAR: u32 = 1;
    /// `L_PAD`.
    pub const L_PAD: u32 = 1;
    /// `L_AXIS`.
    pub const L_AXIS: u32 = 2;
    /// `L_INLAY`.
    pub const L_INLAY: u32 = 2;
    /// `L_LETTER`.
    pub const L_LETTER: u32 = 3;
    /// `L_MARK`.
    pub const L_MARK: u32 = 1;
    /// `L_BAY`.
    pub const L_BAY: u32 = 2;
    /// `L_FRAME`.
    pub const L_FRAME: u32 = 4;
    /// `L_FACE`.
    pub const L_FACE: u32 = 5;
}

/// The `D` scalar entries, for the drift test.
pub const D_NUMBERS: [PyNumber; 51] = [
    py("plaza_r", 117, D_PLAZA_R),
    py("foot", 118, D_FOOT),
    py("kerb", 119, D_KERB),
    py("bed_ring", 121, D_BED_RING),
    py("bed_arc", 121, D_BED_ARC),
    py("tile_t", 122, D_TILE_T),
    py("border", 124, D_BORDER),
    py("collar", 125, D_COLLAR),
    py("walk", 126, D_WALK),
    py("primary", 127, D_PRIMARY),
    py("path", 127, D_PATH),
    py("pad", 128, D_PAD),
    py("link", 129, D_LINK),
    py("link_in", 130, D_LINK_IN),
    py("lawn_ring", 132, D_LAWN_RING),
    py("tree_r", 133, D_TREE_R),
    py("tree_arc", 133, D_TREE_ARC),
    py("tree_clear", 134, D_TREE_CLEAR),
    py("tree_pitch", 135, D_TREE_PITCH),
    py("groves", 136, D_GROVES),
    py("grove_r", 136, D_GROVE_R),
    py("seed", 136, D_SEED),
    py("lamp_step", 137, D_LAMP_STEP),
    py("lamp_off", 137, D_LAMP_OFF),
    py("exit_band_out", 138, D_EXIT_BAND_OUT),
    py("threshold", 139, D_THRESHOLD),
    py("bollard_off", 140, D_BOLLARD_OFF),
    py("entry_bollard", 141, D_ENTRY_BOLLARD),
    py("yard_panel", 142, D_YARD_PANEL),
    py("mark", 143, D_MARK),
    py("mark_in", 143, D_MARK_IN),
    py("bay", 143, D_BAY),
    py("bay_d", 143, D_BAY_D),
    py("bays", 143, D_BAYS),
    py("pavilion_h", 145, D_PAVILION_H),
    py("wall", 146, D_WALL),
    py("roof", 146, D_ROOF),
    py("door", 146, D_DOOR),
    py("rail_h", 147, D_RAIL_H),
    py("post", 147, D_POST),
    py("sign_h", 149, D_SIGN_H),
    py("sign_t", 149, D_SIGN_T),
    py("sign_gap", 149, D_SIGN_GAP),
    py("glyph", 150, D_GLYPH),
    py("stroke", 150, D_STROKE),
    py("hole_tol", 151, D_HOLE_TOL),
    py("walk_step", 153, D_WALK_STEP),
    py("frame", 154, D_FRAME),
    py("approach", 156, D_APPROACH),
    py("rail_step", 157, D_RAIL_STEP),
    py("kerb_step", 158, D_KERB_STEP),
];

/// The Kit and Plan values `seoul_landscape_base.py` reads (`:59-61`), by their homes' paths (never copied): a node
/// declares them as kit sources and reads them at run time.
pub mod kit_reads {
    use seoul_core::consts::kit_refs::DETAIL;

    /// `SET = kit_detail("COPLANAR_SET")` (`seoul_landscape_base.py:59`): an overlay's step over what it covers
    /// (`L(n)`).
    pub const COPLANAR_SET_PATH: [&str; 2] = seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
    /// `BRASS_W = kit_detail("BRASS_LINE")` (`seoul_landscape_base.py:60`): a brass line's width in the paving.
    pub const BRASS_LINE_PATH: [&str; 2] = [DETAIL, "BRASS_LINE"];
    /// `DOOR_H = plan_scalar("DOOR_H")` (`seoul_landscape_base.py:61`): the Plan scalar's name.
    pub const DOOR_H: &str = "DOOR_H";
}
