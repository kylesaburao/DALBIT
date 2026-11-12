//! The fact types the Site's nodes export to each other (design section 4), with serde for the graph's codec. Plan
//! values are plan studs, z above the street. A [`PlanRect`] is `(x0, y0, x1, y1)`, as the Python's rect tuples.

use geom::Vec2;
use seoul_core::facts::tower_key::TowerKey;
use serde::{Deserialize, Serialize};

/// An axis-aligned plan rect `(x0, y0, x1, y1)`.
pub type PlanRect = [f64; 4];

/// A street's section as the Site reads it (`district_plan.ST[id]`): its centre line, half width
/// (`median / 2 + lanes * LANE`) and sidewalks (`sw`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct StreetSection {
    /// The centre line (`c`).
    pub c: f64,
    /// The roadway's half width.
    pub half: f64,
    /// The sidewalks' widths, (south or west, north or east).
    pub sw: [f64; 2],
}

/// The StreetKit dimensions the Site reads (DistrictPlan's `GROUND.street`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct StreetDims {
    /// `tree.crown`.
    pub tree_crown: f64,
    /// `grate.w`.
    pub grate_w: f64,
    /// `lamp.head_l`.
    pub lamp_head_l: f64,
    /// `lamp.foot_r`.
    pub lamp_foot_r: f64,
    /// `bench.l`.
    pub bench_l: f64,
    /// `bin.r`.
    pub bin_r: f64,
    /// `bollard.r`.
    pub bollard_r: f64,
    /// `planter.l`: its length, across its facing.
    pub planter_l: f64,
    /// `planter.w`.
    pub planter_w: f64,
}

/// `site.district.main`: the district's values the Site reads, from `DistrictPlan.luau` (and `SETBACK`, the one on no
/// page, `consts::district`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct District {
    /// `GROUND.D.road_z`: the plate's top.
    pub road_z: f64,
    /// `GROUND.D.ground_t`: the plate's depth.
    pub ground_t: f64,
    /// `GROUND.D.reach`: the plate's reach past the district's bounds.
    pub reach: f64,
    /// `GROUND.D.east_lawn`.
    pub east_lawn: f64,
    /// `GROUND.D.max_part`.
    pub max_part: f64,
    /// `PLACES.D.joint_w` (`JOINT`).
    pub joint: f64,
    /// `PLACES.D.joint_step` (`GRID`).
    pub grid: f64,
    /// `PLACES.D.band_w` (`BAND`).
    pub band: f64,
    /// `PLACES.D.band_every` (`BAND_EVERY`).
    pub band_every: u32,
    /// `SETBACK`.
    pub setback: f64,
    /// Dalbit-daero (`ST.BV`).
    pub boulevard: StreetSection,
    /// Saebyeok-gil (`ST.EE`).
    pub saebyeok: StreetSection,
    /// `BV_WALK_ENDS` (south, north): where the district's boulevard walks stop (the BVX_S and BVX_N BLOCKS rects).
    pub walk_ends: [f64; 2],
    /// `g_district_bounds()`: the district's bounds (the GROUND plates' bounds less `reach`).
    pub bounds: PlanRect,
    /// The span of the ground's plates east of the grown bounds' east edge (DistrictPlan's run east, `g_plate_east`
    /// on the footprints it was built from), or `None`: where the district already lays ground east of the plate.
    pub plates_east: Option<PlanRect>,
    /// The StreetKit dimensions.
    pub street: StreetDims,
    /// `roadways()`: every street's roadway rect, in STREETS order (the checks' `site.plate_cuts_roads`).
    pub roadways: Vec<PlanRect>,
    /// `site_walk_rects()`: the Site's walks, in BLOCKS order (`site.plate_cuts_roads`, `site.boulevard_end`).
    pub site_walks: Vec<PlanRect>,
}

/// The service road's centre line (`District.ServiceRoad`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ServiceRoad {
    /// The legs' points, from the boulevard.
    pub legs: Vec<Vec2>,
    /// The roadway's half width.
    pub half: f64,
    /// A sidewalk's width.
    pub sidewalk: f64,
}

/// `site.district_block.main`: the District block, held from the committed Site page (DistrictPlan is built from it;
/// it stays as it is in both stages).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct DistrictBlock {
    /// `Boulevard.y`: Dalbit-daero's centre line.
    pub boulevard_y: f64,
    /// `Boulevard.endX`: where its paving ends and the entry plaza starts.
    pub boulevard_end_x: f64,
    /// `ServiceRoad`.
    pub service_road: ServiceRoad,
    /// `Yard`.
    pub yard: PlanRect,
    /// `PlateCuts`: the drum's square, then each tower's bounding rect.
    pub plate_cuts: Vec<PlanRect>,
}

/// A door face (`W`, `S`, `E`, `N`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum Face {
    /// West (plan -x).
    W,
    /// South (plan -y).
    S,
    /// East (plan +x).
    E,
    /// North (plan +y).
    N,
}

/// One of Below's plate openings (`seoul_below.plate_openings`), its door face as the Site uses it (Below's, else
/// `OPENING_DOORS`').
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct PlateOpening {
    /// The key (`names::ids::OPENINGS`).
    pub key: String,
    /// The rect.
    pub rect: PlanRect,
    /// The door face, when it has one.
    pub door: Option<Face>,
    /// The door's span along that face (from < to), when Below gives one.
    pub span: Option<[f64; 2]>,
}

/// One exit from the archive (`exit_threshold` with its `exit_route`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Exit {
    /// The route's id (`operations.exit_route.<nnn>`): its parts' sourceId.
    pub route_id: String,
    /// The route's parent group: its parts' Meta group.
    pub group: String,
    /// The threshold's first outline point's angle about the root, radians.
    pub angle: f64,
    /// The route's width, studs.
    pub width: f64,
}

/// `site.archive.main`: the archive's outlines the Site reads.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ArchiveFacts {
    /// The root (`ctx.root`), plan.
    pub root: Vec2,
    /// The drum's outer radius, studs.
    pub drum_r: f64,
    /// The portal columns' outlines, CCW.
    pub columns: Vec<Vec<Vec2>>,
    /// The portal footings' boxes, as their outline points.
    pub footings: Vec<Vec<Vec2>>,
    /// The portal footings' highest top, z above the street (each box's centre z plus half its height).
    pub footing_top: f64,
    /// The exits, in the archive's order.
    pub exits: Vec<Exit>,
    /// The ground objects' outline points but the towers' (the checks' `nearest`).
    pub ground: Vec<Vec2>,
    /// The grand entrance's landmark (`seoul_plan.landmarks`' `entrance`: `ENTRANCE_ID`'s centre), plan.
    pub entrance: Vec2,
    /// The Bamboo Prism's slot (`tower_slot(BAMBOO_PRISM)`, context_plan's `rect` of its TOWERS row), not grown.
    pub prism_slot: PlanRect,
}

/// `site.footprint.<T>`: a tower's footprint at grade: a simple CCW polygon (convex or not) for bounds, setbacks and
/// the walks, the convex parts that stand at grade (the owner every fill keeps clear of), and the polygon's own convex
/// parts (the cut the plaza, exits and lawn stop at). Stage A's two sets are the same: the polygon's convex parts.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Footprint {
    /// The tower.
    pub tower: TowerKey,
    /// The polygon, CCW.
    pub points: Vec<Vec2>,
    /// What stands at grade, as convex parts (Stage A: `convex_parts` of the polygon, in the Python's order; Stage B:
    /// the facts' `gradeParts` and hall).
    pub parts: Vec<Vec<Vec2>>,
    /// The polygon's convex parts (`convex_parts`): the plaza, exits and lawn stop here, and the apron lays the polygon
    /// less [`Self::parts`].
    pub hull_parts: Vec<Vec<Vec2>>,
    /// The convex outline the polygon was cut from, CCW: the polygon is it less [`Self::drum_line`].
    pub bound: Vec<Vec2>,
    /// The drum's outer line the polygon was cut outside (`seoul_core::consts::drum::outer_line`), convex, CCW.
    pub drum_line: Vec<Vec2>,
}

/// `site.frame.main`: the Site's frame (`seoul_landscape_base.Site`'s derived values).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct SiteFrame {
    /// `bounds`: the grounds' rect.
    pub bounds: PlanRect,
    /// `east`: the ground's run east of the plate's edge under the east tower, within the bounds' y band.
    pub east: Option<PlanRect>,
    /// `reach`: the service road's half width and a sidewalk.
    pub reach: f64,
    /// `roads`: each leg's rect grown by the reach, the last leg's band ended short of a head (`dead_end_bands`).
    pub roads: Vec<PlanRect>,
    /// `boulevard`: its south walk, roadway and end walk, north walk.
    pub boulevard: [PlanRect; 3],
    /// `forecourt`: each walk's strip on to the paving's end (south, north), when there is one.
    pub forecourt: [Option<PlanRect>; 2],
    /// `slot`: the Bamboo Prism's slot grown by SETBACK.
    pub slot: PlanRect,
    /// `walk_w`: the boulevard's sidewalk.
    pub walk_w: f64,
    /// `north_walk`: the north promenade's line.
    pub north_walk: f64,
    /// `north_link_x`, `north_run`: the promenade's path down to the north tower and its run along x.
    pub north_link_x: f64,
    /// The run (x0, x1).
    pub north_run: [f64; 2],
    /// `exit_lands`: each exit whose route lands on a tower's face, (route id, tower, radius).
    pub exit_lands: Vec<(String, TowerKey, f64)>,
    /// Each head's eaves and door, in `names::ids::HEADS` order.
    pub heads: Vec<HeadFit>,
}

/// `site.head.<head>`: a service head's box over one of Below's stairs (its keep-out); the frame fits its eaves and
/// door
/// ([`HeadFit`]) once the roads are final.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Head {
    /// The opening's key.
    pub key: String,
    /// The head's box (the opening grown by a wall on its walled sides, cut clear of the owners).
    pub rect: PlanRect,
    /// The opening.
    pub opening: PlanRect,
    /// The walled sides (0 west, 1 south, 2 east, 3 north).
    pub walls: Vec<u8>,
}

/// A head's eaves and door against every owner (`Site.fit_head`), fitted by the frame.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct HeadFit {
    /// The opening's key.
    pub key: String,
    /// The sides the roof overhangs.
    pub eaves: Vec<u8>,
    /// The door's face: the first of Below's face, then the walled faces nearest the yard, that a door clears the
    /// owners on (`None`: none does, a recorded give-up).
    pub door: Option<Face>,
    /// The door's span along its face, when Below's is placed.
    pub span: Option<[f64; 2]>,
}

/// A path's line (`Out.paths`): what the yard's link, the lamps and the checks read.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct PathLine {
    /// Its name (the Meta placement).
    pub name: String,
    /// Its width.
    pub width: f64,
    /// Its class (`primary`, `path`, `walk`).
    pub class: String,
    /// Its start.
    pub a: Vec2,
    /// Its end.
    pub b: Vec2,
    /// Its top (0 flush, else an overlay's).
    pub top: f64,
}

/// One Pieces row {kind, x, y, z, yaw, seed}.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct PieceRow {
    /// The kind (`names::rows::PIECE_KINDS`).
    pub kind: String,
    /// The place.
    pub at: [f64; 3],
    /// The facing, degrees.
    pub yaw: f64,
    /// A tree's draw (0 otherwise).
    pub seed: u64,
}

/// A link, head or door that couldn't be placed, and why (the Python's WARN lines and `lost_*` lists, read by the
/// checks that warn on them).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Lost {
    /// What (a path's name, a head's key).
    pub name: String,
    /// Why.
    pub why: String,
}

/// One kerb strip `site.frames.main` laid round an owner (`Out.frames`): what the checks read.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct KerbFrame {
    /// The owner it frames (`s5 ramp`, `s5 <opening>`, a head's name).
    pub owner: String,
    /// The side (0 west, 1 south, 2 east, 3 north).
    pub side: u8,
    /// The strip, `(cx, cy, hu, hv, yaw)` as the Python's rect tuple.
    pub rect: [f64; 5],
}

/// A top's kind (`Out.surfaces`' tags, `names::rows::finish::SURF_*`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum Surface {
    /// Flush with the paving (`SURF_PAVE`).
    Pave,
    /// An overlay's top (`SURF_OVER`).
    Over,
    /// The lawn's top (`SURF_LAWN`).
    Lawn,
}

impl Surface {
    /// Its Python name.
    #[must_use]
    pub fn name(self) -> &'static str {
        use crate::names::rows::finish::{SURF_LAWN, SURF_OVER, SURF_PAVE};
        match self {
            Self::Pave => SURF_PAVE,
            Self::Over => SURF_OVER,
            Self::Lawn => SURF_LAWN,
        }
    }
}

/// A walkable or planted top a fill laid (`Out.surfaces`): what the checks and the pieces read.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Top {
    /// The part's plan rect, `(cx, cy, hu, hv, yaw)` as the Python's rect tuple (a flat wedge's: the rect its triangle
    /// halves).
    pub rect: [f64; 5],
    /// Its kind.
    pub surface: Surface,
    /// A flat wedge's plan triangle, the top it lays (`Out::wedge`); none for a box.
    #[serde(default)]
    pub tri: Option<[Vec2; 3]>,
}

/// What a fill or piece node exports besides its rows and keep-outs.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct FillFacts {
    /// The paths it laid.
    pub paths: Vec<PathLine>,
    /// The pieces it placed, in its order.
    pub pieces: Vec<PieceRow>,
    /// What it couldn't place.
    pub lost: Vec<Lost>,
    /// The yard link's x where the service heads' paths meet it (`s.yard_link_x`; set by `site.footpath.yard` only).
    pub yard_link_x: Option<f64>,
    /// The kerb strips round the ramp, Below's openings and the heads (set by `site.frames.main` only).
    pub frames: Vec<KerbFrame>,
    /// Its walkable and planted tops, in lay order (`Out.surfaces`).
    pub tops: Vec<Top>,
    /// The plan rects of its solid pieces that close the site from below (`Out.bases`: beds, the lawn, solid
    /// overlays), `(cx, cy, hu, hv, yaw)`, in lay order.
    pub bases: Vec<[f64; 5]>,
}
