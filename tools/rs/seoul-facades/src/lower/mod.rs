//! Stage 2, the lowering (the plan's sections 3 and 5): a total map from study pieces to game rows. Every piece has one
//! [`MapOutcome`]: lowered to rows, replaced by a named game object, cut by a keep-out, or a listed conflict for the
//! user. An unmapped piece is an error, never a skip.
//!
//! [`lower`] takes one tower's stage-1 output (its boxes and blobs, and its primitive records [`Prim`]), its
//! [`Placement`], the finish of each material and the element of each piece, and gives each element's [`PartRow`]s
//! and the tower's [`MapReport`]:
//!
//! - [`boxes`]: a box is one part; coincident boxes one part; a chamfer line that plays with the show is cut into its
//!   samples' parts ([`lower_sampled`], [`boxes::parts`]);
//! - [`ring`]: a ring segment is its section cut and extruded (a rectangle one box, a trapezoid a box and a wedge or
//!   two), and a segment no exact solid fits its profile's route ([`route`]: the eaves plates on their faces, the
//!   lips, rails, closures and bands one solid);
//! - [`prism`]: a solid prism its outline cut and extruded, a glass prism one panel per face, a loose quad a panel;
//! - blobs are replaced ([`GameObject`]): a `tree()` blob by a tree, a park blob by the Sky Garden's plant, a canopy
//!   by an umbrella; a seal's white grid bars by the seal's strokes ([`seal::stands_in`]), the park pieces
//!   `game::park` names (`ParkOut::replaced`: SKY GATE park's core block by the core shell with its lift lobby, and
//!   the pieces the game builds properly, [`replaced_object`]), and the junction seat's closed door leaves and pulls
//!   by the same standing open (`game::ground::joint`, [`stands_open`]), and, with the move's junction on
//!   ([`lower_switched`]), GUST's warm junction prism by the junction's glazing (`game::junction`), so they ship as no
//!   rows.
//!
//! The pieces' frame becomes plan space by [`Placement`] (the plan's section 7); the parts' frames are the rows'
//! (`geom::frame`). [`finish`] gives each material's finish on its tower (the plan's section 12), [`section`] cuts a
//! convex section into rectangles and right triangles, [`solid`] makes them boxes and wedges, [`limits`] names every
//! tolerance. Before the parts become rows, [`set_back`] steps back one face of every pair of different finish that
//! would share a plane.

pub mod boxes;
pub mod error;
pub mod finish;
pub mod limits;
pub mod opening;
pub mod place;
pub mod prism;
pub mod report;
pub mod ring;
pub mod route;
pub mod row;
pub mod section;
pub mod set_back;
pub mod solid;

use std::collections::BTreeMap;

pub use error::{LowerError, Result};
pub use place::Placement;
pub use report::{Family, FamilyCount, Gap, Lowering, MapReport};
pub use route::{ProfileKind, RingRoute};
pub use row::PartRow;
pub use set_back::{Coplanar, Placed};

use seoul_core::finishes::FinishKey;

use crate::game::ground::check::{is_junction_glow, is_plinth};
use crate::game::junction::{GLAZING, Switch};
use crate::game::seal;
use crate::game::show::{ShowRole, play_of_box};
use crate::names::{Builder, ElementId, Helper, Mat, game_object, keep_out, named_enum, question};
use crate::study::park::site;
use crate::study::{PieceTag, Prim, Tower};

/// One tower lowered: each element's rows and the map report.
#[derive(Clone, Debug, PartialEq)]
pub struct Lowered {
    /// Each element's parts, in the study's draw order within it (boxes, then primitives).
    pub rows: BTreeMap<ElementId, Vec<PartRow>>,
    /// The map report.
    pub report: MapReport,
}

/// The game object that replaces a blob, with its report family: a park blob is the Sky Garden's plant, a canopy an
/// umbrella, a `tree()` blob (drawn by `tree` or `plantTerrace`) a tree; any other blob is unmapped.
pub fn blob_object(mat: Mat, tag: &PieceTag) -> Result<(GameObject, Family)> {
    if tag.builder == Builder::Park {
        Ok((GameObject::SkyGardenPlant, Family::PlantBlob))
    } else if mat == Mat::Canopy {
        Ok((GameObject::Umbrella, Family::UmbrellaBlob))
    } else if mat == Mat::Green && matches!(tag.helper, Helper::Tree | Helper::PlantTerrace) {
        Ok((GameObject::Tree, Family::TreeBlob))
    } else {
        Err(LowerError::Unmapped {
            tag: *tag,
            why: "a blob no game object replaces",
        })
    }
}

/// The jeongja's pieces the game builds properly (`study::park::site`): its posts, the roof's ceiling, eave, eave
/// line and pyramid, and the finial.
pub const JEONGJA_SITES: [u32; 6] = [
    site::POSTS,
    site::ROOF_CEILING,
    site::EAVE,
    site::EAVE_LINE,
    site::ROOF,
    site::FINIAL,
];

/// The game object that replaces a piece `game::park` names in its `ParkOut::replaced`, with its report family, by
/// the piece's park site: a pine's trunk, a bamboo culm, a stepping stone, a piece of the jeongja; any other piece is
/// the core block.
pub fn replaced_object(tag: &PieceTag) -> (GameObject, Family) {
    let park = tag.builder == Builder::Park;
    match tag.site {
        site::PINE_TRUNKS if park => (GameObject::PineTrunk, Family::PineTrunk),
        site::CULMS if park => (GameObject::Culm, Family::Culm),
        site::STONES if park => (GameObject::SteppingStone, Family::SteppingStone),
        s if park && JEONGJA_SITES.contains(&s) => (GameObject::Jeongja, Family::JeongjaPiece),
        _ => (GameObject::CoreShell, Family::CoreBlock),
    }
}

/// Lowers one tower: its boxes (coincident ones merged; a seal's white grid and the pieces in `core`, the park pieces
/// `game::park` replaces, each replaced with no rows by [`replaced_object`]), its primitives and its blobs, each to
/// rows in the element `element_of` gives its tag, each part's finish `finish` of its material, after the set-back at
/// `coplanar` ([`set_back`]). An unmapped piece, a tag in `core` that is no study box or primitive, a part outside the
/// limits or totals that differ from stage 1's are errors. Every box is one part: [`lower_sampled`] with no chamfer sample and no stop doors.
pub fn lower(
    t: &Tower,
    prims: &[Prim],
    place: &Placement,
    finish: &dyn Fn(Mat) -> FinishKey,
    element_of: &dyn Fn(&PieceTag) -> ElementId,
    core: &[PieceTag],
    coplanar: Coplanar,
) -> Result<Lowered> {
    lower_sampled(t, prims, place, finish, element_of, core, coplanar, None, &[])
}

/// [`lower`], with each chamfer line that plays with the show (`game::show::play_of_box`) cut into its samples' parts
/// at `chamfer_sample` studs a part ([`boxes::parts`]) when it is given: the show's chamfer runs
/// (`game::show::ShowKit::chamfer_cut`), so a run's parts are the rows written here; the glass cut at the lift-stop
/// portals and at `doors` ([`opening::openings`]).
#[allow(clippy::too_many_arguments)]
pub fn lower_sampled(
    t: &Tower,
    prims: &[Prim],
    place: &Placement,
    finish: &dyn Fn(Mat) -> FinishKey,
    element_of: &dyn Fn(&PieceTag) -> ElementId,
    core: &[PieceTag],
    coplanar: Coplanar,
    chamfer_sample: Option<f64>,
    doors: &[opening::Door],
) -> Result<Lowered> {
    lower_against(
        t,
        prims,
        place,
        finish,
        element_of,
        core,
        coplanar,
        chamfer_sample,
        doors,
        &[],
    )
}

/// [`lower_sampled`], its parts set back against the rows `fixed` (the drum-side interface band's, placed first), which
/// never move: a lowered part sharing a plane with one of them steps back ([`set_back::set_back_against`]). The move's
/// junction is the run's ([`GLAZING`]).
#[allow(clippy::too_many_arguments)]
pub fn lower_against(
    t: &Tower,
    prims: &[Prim],
    place: &Placement,
    finish: &dyn Fn(Mat) -> FinishKey,
    element_of: &dyn Fn(&PieceTag) -> ElementId,
    core: &[PieceTag],
    coplanar: Coplanar,
    chamfer_sample: Option<f64>,
    doors: &[opening::Door],
    fixed: &[&PartRow],
) -> Result<Lowered> {
    lower_switched(
        t,
        prims,
        place,
        finish,
        element_of,
        core,
        coplanar,
        chamfer_sample,
        doors,
        fixed,
        GLAZING,
    )
}

/// [`lower_against`] with the move's junction `glazing` given: on, GUST's warm junction prism
/// (`game::ground::check::is_junction_glow`) is replaced by the junction's glazing ([`GameObject::JunctionGlazing`],
/// `game::junction`) and lowers no rows; off, it is lowered hollow ([`Family::Hollow`]).
#[allow(clippy::too_many_arguments)]
pub fn lower_switched(
    t: &Tower,
    prims: &[Prim],
    place: &Placement,
    finish: &dyn Fn(Mat) -> FinishKey,
    element_of: &dyn Fn(&PieceTag) -> ElementId,
    core: &[PieceTag],
    coplanar: Coplanar,
    chamfer_sample: Option<f64>,
    doors: &[opening::Door],
    fixed: &[&PartRow],
    glazing: Switch,
) -> Result<Lowered> {
    let mut placed: Vec<Placed> = Vec::new();
    let mut report = MapReport::new(place.tower);
    let rows_out = MapOutcome::Rows;

    let (grid, study): (Vec<_>, Vec<_>) = boxes::study_boxes(t)
        .into_iter()
        .partition(|b| seal::stands_in(b.mat, &b.tag));
    for b in &grid {
        let outcome = MapOutcome::Replaced(GameObject::Seal);
        report.add(Family::SealGrid, outcome, 1, 0, Gap::default(), b.tag);
    }
    let (leaves, study): (Vec<_>, Vec<_>) = study.into_iter().partition(|b| stands_open(b.mat, &b.tag));
    for b in &leaves {
        let outcome = MapOutcome::Replaced(GameObject::DoorLeaves);
        report.add(Family::DoorLeaf, outcome, 1, 0, Gap::default(), b.tag);
    }
    let (shell, study): (Vec<_>, Vec<_>) = study.into_iter().partition(|b| core.contains(&b.tag));
    let known = |tag: &PieceTag| shell.iter().any(|b| b.tag == *tag) || prims.iter().any(|p| p.tag() == *tag);
    if let Some(tag) = core.iter().find(|tag| !known(tag)) {
        return Err(LowerError::Unmapped {
            tag: *tag,
            why: "a replaced park piece that is no study box or primitive",
        });
    }
    for b in &shell {
        let (object, family) = replaced_object(&b.tag);
        report.add(family, MapOutcome::Replaced(object), 1, 0, Gap::default(), b.tag);
    }
    let (kept, merged) = boxes::merge(&study);
    for b in &kept {
        let sample = chamfer_sample.filter(|_| play_of_box(b.mat, &b.tag) == Some(ShowRole::Chamfer));
        let parts = boxes::parts(b, place, sample)?;
        for part in &parts {
            placed.push(Placed {
                element: element_of(&b.tag),
                solid: *part,
                finish: finish(b.mat),
                tag: b.tag,
            });
        }
        let family = if merged.iter().any(|m| m.kept == b.tag) {
            Family::CoincidentBox
        } else {
            Family::Box
        };
        let set = merged
            .iter()
            .find(|m| m.kept == b.tag)
            .map_or(1, |m| 1 + m.dropped.len());
        report.add(family, rows_out, set, parts.len(), Gap::default(), b.tag);
    }
    report.merged = merged;

    let mut prim_tris = 0;
    let openings = opening::openings(t, place, doors, coplanar.set)?;
    for prim in prims {
        prim_tris += prim.tri_count();
        let tag = prim.tag();
        if core.contains(&tag) {
            let (object, family) = replaced_object(&tag);
            report.add(family, MapOutcome::Replaced(object), 1, 0, Gap::default(), tag);
            continue;
        }
        if is_plinth(prim) {
            let outcome = MapOutcome::Replaced(GameObject::PlinthBand);
            report.add(Family::Plinth, outcome, 1, 0, Gap::default(), tag);
            continue;
        }
        if glazing.is_on() && is_junction_glow(prim) {
            let outcome = MapOutcome::Replaced(GameObject::JunctionGlazing);
            report.add(Family::JunctionGlow, outcome, 1, 0, Gap::default(), tag);
            continue;
        }
        let lowering = match prim {
            Prim::Prism {
                mat,
                pb,
                pt,
                y0,
                y1,
                glass,
                ..
            } => {
                let call = prism::PrismCall {
                    mat: *mat,
                    pb,
                    pt,
                    y0: *y0,
                    y1: *y1,
                    glass: glass.as_ref(),
                    openings: &openings,
                    tag,
                };
                if is_junction_glow(prim) {
                    prism::hollow(&call, place)?
                } else {
                    prism::prism(&call, place)?
                }
            }
            Prim::RingSegment {
                mat, corners, lifted, ..
            } => ring::segment(*mat, corners, *lifted, tag, place)?,
            Prim::Quad { mat, p, .. } => prism::quad(*mat, p, place, &openings, tag)?,
        };
        if lowering.family == Family::ZeroArea {
            report.zero_area.push(tag);
        }
        for (mat, solid) in &lowering.parts {
            placed.push(Placed {
                element: element_of(&tag),
                solid: *solid,
                finish: finish(*mat),
                tag,
            });
        }
        report.add(lowering.family, rows_out, 1, lowering.parts.len(), lowering.gap, tag);
    }

    for (mat, values) in t.blobs.iter() {
        for v in values {
            let (object, family) = blob_object(mat, &v.tag)?;
            report.add(family, MapOutcome::Replaced(object), 1, 0, Gap::default(), v.tag);
        }
    }

    set_back::set_back_against(&mut placed, fixed, coplanar)?;
    let mut rows: BTreeMap<ElementId, Vec<PartRow>> = BTreeMap::new();
    for p in &placed {
        let row = PartRow::of(&p.solid, &p.finish, p.tag)?;
        rows.entry(p.element).or_default().push(row);
    }
    report.check_totals(t, prims.len(), prim_tris)?;
    Ok(Lowered { rows, report })
}

/// Whether a study box is one of the junction seat's door leaves or pulls, which the game stands open
/// (`game::ground::joint`): the seat's glass and rail boxes.
pub fn stands_open(mat: Mat, tag: &PieceTag) -> bool {
    tag.helper == Helper::CollarSeat && matches!(mat, Mat::GlassBox | Mat::Rail)
}

/// What became of one study piece.
#[derive(Clone, Copy, Debug, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
pub enum MapOutcome {
    /// Lowered to game rows (the section 5 rule of its family).
    Rows,
    /// Replaced by a named game object (section 6).
    Replaced(GameObject),
    /// Cut by a keep-out (section 9), the cut recorded in the map report.
    Cut(KeepOutClass),
    /// A conflict with the place, listed for the user (section 13b).
    Conflict(QuestionId),
}

named_enum! {
    /// A game object that replaces study pieces ([`game_object`]'s names).
    pub enum GameObject {
        /// A tree for a study `tree()` blob.
        Tree => game_object::TREE,
        /// One of the Sky Garden's plants or rocks for a park blob.
        SkyGardenPlant => game_object::SKY_GARDEN_PLANT,
        /// An umbrella for a park canopy blob.
        Umbrella => game_object::UMBRELLA,
        /// A seal with the tower's name for the study's white grid.
        Seal => game_object::SEAL,
        /// SKY GATE park's core shell with today's lift lobby inside, for the study's core block.
        CoreShell => game_object::CORE_SHELL,
        /// The ground level's plinth band, for the study's plinth prisms.
        PlinthBand => game_object::PLINTH_BAND,
        /// A tower door's leaves and pulls standing open, for the junction seat's closed leaves and pulls.
        DoorLeaves => game_object::DOOR_LEAVES,
        /// A pine's leaning trunk, for the study's upright trunk box.
        PineTrunk => game_object::PINE_TRUNK,
        /// A leaning bamboo culm, for the study's upright culm box.
        Culm => game_object::CULM,
        /// A shaped stepping stone, for the study's stone box.
        SteppingStone => game_object::STEPPING_STONE,
        /// The jeongja's round posts and tiled roof, for the study's posts, roof and finial.
        Jeongja => game_object::JEONGJA,
        /// The junction's glazing under the move (`game::junction`), for GUST's warm junction prism.
        JunctionGlazing => game_object::JUNCTION_GLAZING,
    }
}

named_enum! {
    /// A keep-out class ([`keep_out`]'s names).
    pub enum KeepOutClass {
        /// The stadium drum's outer line.
        StadiumDrumWall => keep_out::STADIUM_DRUM_WALL,
        /// The Roof's skin.
        StadiumRoofSkin => keep_out::STADIUM_ROOF_SKIN,
        /// Production's rig clearance.
        StadiumRigClearance => keep_out::STADIUM_RIG_CLEARANCE,
        /// The drum-side interface band.
        InterfaceBand => keep_out::INTERFACE_BAND,
        /// GUST's junction storey.
        Junction => keep_out::JUNCTION,
        /// The lift lobbies and core.
        LiftCore => keep_out::LIFT_CORE,
        /// The landings below.
        BelowHeads => keep_out::BELOW_HEADS,
        /// The walks' headroom.
        Walk => keep_out::WALK,
    }
}

named_enum! {
    /// One of the user's questions on the plan ([`question`]'s names).
    pub enum QuestionId {
        /// Q1, handedness.
        Handedness => question::HANDEDNESS,
        /// Q2, the stadium envelope.
        StadiumEnvelope => question::STADIUM_ENVELOPE,
        /// Q3, the drum-side interface.
        DrumInterface => question::DRUM_INTERFACE,
        /// Q4, the TERRACE stop.
        TerraceStop => question::TERRACE_STOP,
        /// Q5, SKY GATE's terraces.
        GateTerraces => question::GATE_TERRACES,
        /// Q6, drop-offs.
        DropOffs => question::DROP_OFFS,
        /// Q7, Below and the train.
        BelowTrain => question::BELOW_TRAIN,
        /// Q8, GUST's junction height.
        JunctionHeight => question::JUNCTION_HEIGHT,
        /// Q9, the ceiling painting's form.
        CeilingForm => question::CEILING_FORM,
        /// Q10, the part count.
        PartCount => question::PART_COUNT,
        /// Q11, the Sky Garden at floor 181.
        SkyGarden181 => question::SKY_GARDEN_181,
    }
}
