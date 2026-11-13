//! The map report (the plan's section 5): per tower and per piece family, the pieces in, the parts out and the
//! outcome, with the merged boxes, the zero-area quads and, for each family lowered by an approximation, how far its
//! parts miss the study's faces. Its totals equal stage 1's counts ([`MapReport::check_totals`]).

use std::collections::BTreeMap;

use seoul_core::facts::tower_key::TowerKey;

use crate::lower::MapOutcome;
use crate::lower::boxes::Merged;
use crate::lower::error::{LowerError, Result};
use crate::lower::limits::EPS;
use crate::lower::solid::Solid;
use crate::names::{Mat, named_enum};
use crate::study::{PieceTag, Tower};

named_enum! {
    /// A family of study pieces, each with its lowering rule (the plan's section 5).
    pub enum Family {
        /// A box: one part.
        Box => "box",
        /// Coincident boxes: one part per set.
        CoincidentBox => "coincident-box",
        /// A ring segment of a rectangle section (lip, rail and band profiles): one box.
        RingRect => "ring-rect",
        /// A flat ring segment of a trapezoid section (the eaves, the lips): a box and a wedge.
        RingFlat => "ring-flat",
        /// A lifted ring segment of a trapezoid section: a box and two wedges.
        RingLifted => "ring-lifted",
        /// A ring segment no exact solid fits, on the plates route: plates on each face.
        RingPlates => "ring-plates",
        /// A ring segment no exact solid fits, on the one-solid route: one solid spanning it.
        RingOneSolid => "ring-one-solid",
        /// A solid upright prism of four corners.
        Solid4 => "solid-4",
        /// A solid upright prism of six corners (the legs' clipped outline).
        Solid6 => "solid-6",
        /// A solid upright prism of eight corners (the chamfered outlines).
        Solid8 => "solid-8",
        /// A solid upright prism of another corner count.
        SolidOther => "solid-other",
        /// A solid upright prism whose outline isn't convex (the junction seat's floor round the drum seam, its fans
        /// over a shaft's corner): its cap's fan from point 0, as the study draws it, in convex runs, each cut as a
        /// convex outline.
        SolidFan => "solid-fan",
        /// A tapered four-corner prism that is an extrusion sideways (NEEDLE's fin courses).
        Tapered => "tapered",
        /// A tapered prism whose top is its bottom scaled (the pavilion roof).
        Pyramid => "pyramid",
        /// A glass prism: one panel per side face.
        Glass => "glass",
        /// A loose quad (NEEDLE's fin flanks): a panel.
        Quad => "quad",
        /// A quad with no area: nothing.
        ZeroArea => "zero-area",
        /// A bar of a seal's white grid, replaced by the seal's strokes ([`crate::game::seal::stands_in`]).
        SealGrid => "seal-grid",
        /// A study `tree()` blob, replaced by a tree.
        TreeBlob => "tree-blob",
        /// A park blob, replaced by the Sky Garden's plant or rock.
        PlantBlob => "plant-blob",
        /// A canopy blob, replaced by an umbrella.
        UmbrellaBlob => "umbrella-blob",
        /// SKY GATE park's core block, replaced by the core shell and its lift lobby (`game::park`).
        CoreBlock => "core-block",
        /// A park pine's trunk box, replaced by the leaning trunk (`game::planting`).
        PineTrunk => "pine-trunk",
        /// A park bamboo culm box, replaced by the leaning culm (`game::planting`).
        Culm => "culm",
        /// A park stepping stone box, replaced by the shaped stone (`game::park`).
        SteppingStone => "stepping-stone",
        /// A piece of the jeongja's posts, roof or finial, replaced by the built jeongja (`game::park`).
        JeongjaPiece => "jeongja-piece",
        /// A plinth prism (`collar`, stone from the street to the plinth's top), replaced by the ground level's band.
        Plinth => "plinth",
        /// A junction seat's door leaf or pull, replaced by the same standing open (`game::ground::joint`).
        DoorLeaf => "door-leaf",
        /// GUST's junction storey prism, lowered hollow: a panel behind each side face, so its sky stop stands inside.
        Hollow => "hollow",
        /// GUST's junction storey prism under the move, replaced by the junction's glazing (`game::junction`).
        JunctionGlow => "junction-glow",
    }
}

/// How far a piece's parts miss its faces when its rule approximates (0 and 0 when exact).
#[derive(Clone, Copy, Debug, Default, PartialEq, serde::Serialize)]
pub struct Gap {
    /// The largest distance across the faces between the study's face and the parts standing for it (a plate's fit to
    /// a face off its plane, a piece widened to the thinnest part, a thin slope laid flat).
    pub section: f64,
    /// The largest length a part runs past the piece: a one-solid ring segment spans every corner of a mitred or
    /// tilted end, so it runs past the others; the pavilion's top cap stands past its top outline.
    pub overshoot: f64,
}

impl Gap {
    /// Whether the parts miss the faces at all.
    pub fn is_approximate(&self) -> bool {
        self.section > EPS || self.overshoot > EPS
    }
}

/// A lowered piece: its family, its parts with their materials, and how far they miss its faces.
#[derive(Clone, Debug, PartialEq)]
pub struct Lowering {
    /// The family.
    pub family: Family,
    /// The parts, each with its material.
    pub parts: Vec<(Mat, Solid)>,
    /// The gap.
    pub gap: Gap,
}

/// One family's line in the report.
#[derive(Clone, Debug, PartialEq, serde::Serialize)]
pub struct FamilyCount {
    /// What became of its pieces.
    pub outcome: MapOutcome,
    /// The study pieces in.
    pub pieces: usize,
    /// The parts out (0 for a replaced family: its game objects are built elsewhere).
    pub parts: usize,
    /// The pieces lowered by an approximation.
    pub approximate: usize,
    /// The largest gap over them, and the piece it is on.
    pub worst: Option<(Gap, PieceTag)>,
}

/// One tower's map report.
#[derive(Clone, Debug, PartialEq, serde::Serialize)]
pub struct MapReport {
    /// The tower.
    pub tower: TowerKey,
    /// Each family's line.
    pub families: BTreeMap<Family, FamilyCount>,
    /// The coincident boxes made one.
    pub merged: Vec<Merged>,
    /// The quads with no area, dropped.
    pub zero_area: Vec<PieceTag>,
    /// The game's fits to the study (each a departure the user approved, one line each: `run::fit`).
    pub fits: Vec<String>,
}

impl MapReport {
    /// An empty report for `tower`.
    pub fn new(tower: TowerKey) -> Self {
        Self {
            tower,
            families: BTreeMap::new(),
            merged: Vec::new(),
            zero_area: Vec::new(),
            fits: Vec::new(),
        }
    }

    /// Records `pieces` pieces of `family` lowered to `parts` parts, the last with `gap`.
    pub fn add(&mut self, family: Family, outcome: MapOutcome, pieces: usize, parts: usize, gap: Gap, tag: PieceTag) {
        let line = self.families.entry(family).or_insert(FamilyCount {
            outcome,
            pieces: 0,
            parts: 0,
            approximate: 0,
            worst: None,
        });
        line.pieces += pieces;
        line.parts += parts;
        if gap.is_approximate() {
            line.approximate += 1;
            let worse = line
                .worst
                .is_none_or(|(w, _)| gap.section.max(gap.overshoot) > w.section.max(w.overshoot));
            if worse {
                line.worst = Some((gap, tag));
            }
        }
    }

    /// The pieces in over every family.
    pub fn pieces(&self) -> usize {
        self.families.values().map(|f| f.pieces).sum()
    }

    /// The parts out over every family.
    pub fn parts(&self) -> usize {
        self.families.values().map(|f| f.parts).sum()
    }

    /// Checks the totals against stage 1's: every box, blob and primitive is in one family, and the primitives'
    /// triangles are stage 1's triangles.
    pub fn check_totals(&self, t: &Tower, prims: usize, prim_tris: usize) -> Result<()> {
        let stage1 = t.boxes.total() + t.blobs.total() + prims;
        let checks = [
            ("pieces (boxes, blobs and primitives)", stage1, self.pieces()),
            (
                "boxes and blobs (the study's count)",
                t.count,
                t.boxes.total() + t.blobs.total(),
            ),
            ("triangles", t.tris.total(), prim_tris),
        ];
        for (what, stage1, mapped) in checks {
            if stage1 != mapped {
                return Err(LowerError::Count { what, stage1, mapped });
            }
        }
        Ok(())
    }
}
