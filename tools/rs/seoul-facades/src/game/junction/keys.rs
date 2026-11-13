//! The junction table's names (`data/junction_pieces.json`, [`super::table`]): each class's id ([`ClassId`]), its
//! phase ([`Phase`]), a piece's shape ([`PieceShape`]) and its element key ([`JunctionKey`]: the study's own pieces, or
//! one face's element of one group, b7's `junction.<group>.<face>`, `docs/detail-notes/66/facade-detail.md` section 5).
//!
//! Each name's text is defined once, here; the loader parses the table's text into these types and nothing else reads
//! the text.

use crate::names::named_enum;
use crate::{FacadeError, Result};

named_enum! {
    /// A class of the table, in the table's order (`classes`): the study's own pieces (`fx-`, phase `fixed`), the
    /// pieces built now (sections 3 and 4) and the doorways' (section 9, phase `court`).
    pub enum ClassId {
        /// The study's mullions (html 850).
        FxMullion => "fx-mullion",
        /// The study's mid ring (html 846).
        FxRing => "fx-ring",
        /// The study's mid ring's light line (html 847).
        FxRingLine => "fx-ringline",
        /// The study's X braces (html 854, 855).
        FxBrace => "fx-brace",
        /// The study's brace light lines (html 856, 857).
        FxBraceLine => "fx-braceline",
        /// The study's roof posts (html 844).
        FxPost => "fx-post",
        /// A pane.
        Pane => "pane",
        /// A sub-mullion.
        Sub => "sub",
        /// The transom at the main floor.
        Transom => "transom",
        /// The transom in the upper tier.
        Transom3 => "transom3",
        /// The inner transom behind the mid ring.
        RingTransom => "ringtransom",
        /// The head.
        Head => "head",
        /// The kerb.
        Kerb => "kerb",
        /// A kerb joint.
        KerbJoint => "kjoint",
        /// A corner post's collar.
        CornerShoe => "cshoe",
        /// An oak corner post.
        CornerPost => "cpost",
        /// A corner post's cap.
        CornerCap => "ccap",
        /// A corner closer.
        Closer => "closer",
        /// A kerb return.
        KerbReturn => "kreturn",
        /// A corner kerb drum.
        Drum => "drum",
        /// A glazing bead.
        Bead => "bead",
        /// An inner post's shoe.
        Shoe => "shoe",
        /// An oak inner post.
        InnerPost => "inpost",
        /// An inner post's cap.
        Cap => "cap",
        /// A brace's gusset plate.
        Gusset => "gusset",
        /// A brace's pin.
        Pin => "pin",
        /// A roof post's shoe.
        RoofPostShoe => "rpshoe",
        /// A roof post's cap.
        RoofPostCap => "rpcap",
        /// A cove lip.
        CoveLip => "covelip",
        /// A cove line.
        Cove => "cove",
        /// A trimmer beam.
        Trimmer => "trimmer",
        /// A ceiling beam.
        Beam => "beam",
        /// A beam stub.
        Stub => "stub",
        /// A beam bracket.
        Bracket => "bracket",
        /// A glow strip.
        Glow => "glow",
        /// A rafter.
        Rafter => "rafter",
        /// A doorway's pane over the head.
        DoorPane => "d-pane",
        /// A doorway's middle sub-mullion from the head up.
        DoorSub => "d-sub",
        /// A doorway's kerb stub joint.
        DoorKerbJoint => "d-kjoint",
        /// A doorway's kerb stub.
        DoorKerb => "d-kerb",
        /// A doorway's head.
        DoorHead => "d-head",
        /// A doorway's lit leaf.
        DoorLeaf => "d-leaf",
        /// The line over a doorway's leaf.
        DoorLeafLine => "d-leafline",
        /// A doorway's threshold.
        DoorThreshold => "d-thresh",
        /// A doorway's tteulsal screen bar.
        DoorBar => "d-bar",
        /// A doorway's screen end post.
        DoorPost => "d-post",
        /// A doorway's oak canopy.
        DoorCanopy => "d-canopy",
        /// A doorway's court canopy bracket.
        DoorBracket => "d-bracket",
        /// A doorway's canopy line.
        DoorCanopyLine => "d-canopyline",
    }
}

named_enum! {
    /// When a class is built: the study's own pieces, built by the crate already; the pieces built now; the doorways,
    /// built in this turn too, in place of the bay rows they replace ([`super::table::Piece::replaced`]).
    pub enum Phase {
        /// The study's own pieces (lowered by the crate).
        Fixed => "fixed",
        /// Built now (sections 3 and 4).
        Now => "now",
        /// The doorways (section 9).
        Court => "court",
    }
}

named_enum! {
    /// A piece's shape in the table's frame (`frame`): a box, an upright cylinder or a cylinder along the across axis
    /// (the face's normal).
    pub enum PieceShape {
        /// A box, its size along its yaw, up and across.
        Box => "box",
        /// An upright cylinder, its size diameter, height and diameter.
        CylY => "cylY",
        /// A cylinder along the across axis, its size diameter, diameter and length.
        CylN => "cylN",
    }
}

named_enum! {
    /// An element key's group (section 5).
    pub enum Group {
        /// A face's bays and nodes.
        Bay => "bay",
        /// A main face's brace gussets and pins.
        Braces => "braces",
        /// A face's roof post shoes and caps.
        Posts => "posts",
        /// A face's strip of the court's ceiling and its lights.
        Ceiling => "ceiling",
        /// A chamfer face's doorway (the court's phase).
        Door => "door",
    }
}

named_enum! {
    /// One of J's eight faces, in the study's edge order (section 1: edge 0 is E, then NE, N, NW, W, SW, S, SE).
    pub enum Face {
        /// Edge 0, a main face.
        E => "E",
        /// Edge 1, a chamfer.
        NE => "NE",
        /// Edge 2, a main face.
        N => "N",
        /// Edge 3, a chamfer.
        NW => "NW",
        /// Edge 4, a main face.
        W => "W",
        /// Edge 5, a chamfer.
        SW => "SW",
        /// Edge 6, a main face.
        S => "S",
        /// Edge 7, a chamfer.
        SE => "SE",
    }
}

impl Face {
    /// Its edge in the study's order (section 1).
    #[must_use]
    pub fn edge(self) -> usize {
        Self::ALL.iter().position(|f| *f == self).unwrap_or_default()
    }

    /// Whether it is a chamfer (an odd edge).
    #[must_use]
    pub fn is_chamfer(self) -> bool {
        self.edge() % 2 == 1
    }
}

/// The key of the study's own pieces.
const STUDY: &str = "study";
/// The element keys' root.
const ROOT: &str = "junction";
/// The separator between an element key's names.
const SEP: char = '.';

/// A piece's element key: the study's own pieces (phase `fixed`), or one face's element of one group.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum JunctionKey {
    /// The study's own pieces, which stay in the crate's own elements.
    Study,
    /// `junction.<group>.<face>`.
    Element {
        /// The group.
        group: Group,
        /// The face.
        face: Face,
    },
}

impl JunctionKey {
    /// The key written `text`: `study` or `junction.<group>.<face>`.
    pub fn parse(text: &str) -> Result<Self> {
        if text == STUDY {
            return Ok(Self::Study);
        }
        let bad = || FacadeError::UnknownKey {
            table: stringify!(JunctionKey),
            key: text.to_owned(),
        };
        let mut names = text.split(SEP);
        let (Some(ROOT), Some(group), Some(face), None) = (names.next(), names.next(), names.next(), names.next())
        else {
            return Err(bad());
        };
        Ok(Self::Element {
            group: Group::parse(group)?,
            face: Face::parse(face)?,
        })
    }
}

impl std::fmt::Display for JunctionKey {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::Study => f.write_str(STUDY),
            Self::Element { group, face } => write!(f, "{ROOT}{SEP}{group}{SEP}{face}"),
        }
    }
}
