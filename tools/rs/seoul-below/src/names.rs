//! Every name the crate uses, defined once: the node's id, the Below section's table keys and the names its rows and
//! tables carry, the kit's finishes, flags, roles and components (Python names, `file:line` cited).

/// The section key.
pub const SECTION: &str = "Below";
/// The node's section and kind: `seoul.below.service_lift.<Tower>`, its key the tower's.
pub const NODE: (&str, &str) = ("below", "service_lift");
/// The element id the committed page's own rows go by when the lobby port references them (models).
pub const PAGE: (&str, &str, &str) = ("below", "page", "all");

/// The section table's extras the node edits.
pub mod keys {
    /// The Lift records.
    pub const LIFTS: &str = "Lifts";
    /// The Room records.
    pub const ROOMS: &str = "Rooms";
    /// The zones.
    pub const ZONES: &str = "Zones";
    /// The heads.
    pub const HEADS: &str = "Heads";
    /// The corridors.
    pub const CORRIDORS: &str = "Corridors";
    /// The raft slots.
    pub const RAFT_SLOTS: &str = "RaftSlots";
    /// The lift runtime's bank records (written through a typed local).
    pub const LIFT_FIELDS: &str = "LiftFields";
}

/// Below's names for a tower's service lift (`seoul_below_slots.py`, `seoul_below_lifts.py`), each a form whose `{}` is
/// the lift's letter (its gallery's key: A NEEDLE, B SKY GATE, C GUST); [`Lift`] fills them.
pub mod lift {
    /// A form's place for the letter.
    pub const LETTER: &str = "{}";
    /// The lift's id, its top model and its `Lifts` and `LiftFields` record.
    pub const ID: &str = "ServiceLift{}";
    /// Its B1 landing model, `<id>_SERVICE`, which holds the lobby.
    pub const SERVICE: &str = "ServiceLift{}_SERVICE";
    /// A swing door's leaf model (`seoul_below_kit._leaf`'s `w.model("Leaf", ...)`).
    pub const LEAF: &str = "Leaf";
    /// The B1 lobby's Room and Zone name.
    pub const LOBBY: &str = "Service lift lobby {}";
    /// The lobby's passage to the gallery: its Corridor and Zone name.
    pub const PASSAGE: &str = "Service lift passage {}";
    /// The shaft's Heads row.
    pub const HEAD_SHAFT: &str = "Service lift {} shaft";
    /// The landing's Heads row.
    pub const HEAD_LANDING: &str = "Service lift {} landing";
    /// The lobby stair's Heads row (its cut) and its Stairs record.
    pub const STAIR: &str = "Lobby stair {}";
    /// The lobby stair's passage, a Corridor.
    pub const STAIR_PASSAGE: &str = "Lobby stair passage {}";
    /// The gallery, a Corridor.
    pub const GALLERY: &str = "Gallery {}";
    /// The passage's model, its first run (`<passage>/1`).
    pub const PASSAGE_MODEL: &str = "Service lift passage {}/1";
}

/// One service lift's names (module [`lift`]'s forms filled with its letter).
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub struct Lift {
    /// The letter.
    pub letter: String,
}

impl Lift {
    /// The lift of a letter.
    #[must_use]
    pub fn new(letter: &str) -> Self {
        Self {
            letter: letter.to_owned(),
        }
    }

    /// The lift whose id is `id` (`ServiceLiftC`), if it is a service lift's.
    #[must_use]
    pub fn of_id(id: &str) -> Option<Self> {
        let (head, tail) = lift::ID.split_once(lift::LETTER)?;
        let letter = id.strip_prefix(head)?.strip_suffix(tail)?;
        (!letter.is_empty()).then(|| Self::new(letter))
    }

    /// A form filled with the letter.
    #[must_use]
    pub fn name(&self, form: &str) -> String {
        form.replace(lift::LETTER, &self.letter)
    }

    /// [`lift::ID`].
    #[must_use]
    pub fn id(&self) -> String {
        self.name(lift::ID)
    }

    /// [`lift::SERVICE`].
    #[must_use]
    pub fn service(&self) -> String {
        self.name(lift::SERVICE)
    }

    /// [`lift::LOBBY`].
    #[must_use]
    pub fn lobby(&self) -> String {
        self.name(lift::LOBBY)
    }

    /// [`lift::PASSAGE`].
    #[must_use]
    pub fn passage(&self) -> String {
        self.name(lift::PASSAGE)
    }

    /// [`lift::HEAD_SHAFT`].
    #[must_use]
    pub fn head_shaft(&self) -> String {
        self.name(lift::HEAD_SHAFT)
    }

    /// [`lift::HEAD_LANDING`].
    #[must_use]
    pub fn head_landing(&self) -> String {
        self.name(lift::HEAD_LANDING)
    }

    /// [`lift::STAIR`].
    #[must_use]
    pub fn stair(&self) -> String {
        self.name(lift::STAIR)
    }

    /// [`lift::STAIR_PASSAGE`].
    #[must_use]
    pub fn stair_passage(&self) -> String {
        self.name(lift::STAIR_PASSAGE)
    }

    /// [`lift::PASSAGE_MODEL`].
    #[must_use]
    pub fn passage_model(&self) -> String {
        self.name(lift::PASSAGE_MODEL)
    }

    /// [`lift::GALLERY`].
    #[must_use]
    pub fn gallery(&self) -> String {
        self.name(lift::GALLERY)
    }
}

/// The kit's names (`seoul_below_kit.py`).
pub mod kit {
    /// `GROUP`: every Meta row's group.
    pub const GROUP: &str = "basement";
    /// `INTERIOR_ENTRY`.
    pub const INTERIOR_ENTRY: &str = "LiftHall";
    /// `DOOR_SOUND`.
    pub const DOOR_SOUND: &str = "Flush";
    /// `LIGHT_FACE_DOWN`.
    pub const LIGHT_FACE_DOWN: &str = "Bottom";
    /// `room_shell`'s default `lights`, a Kit.Light kind.
    pub const LIGHTS: &str = "HwaDown";
    /// `SERVICE_ORDER` (`seoul_below_kit.py:74`).
    pub const SERVICE_ORDER: [&str; 6] = [SPRINKLER, DETECTOR, SPRINKLER, SPEAKER, SPRINKLER, DIFFUSER];
    /// A sprinkler.
    pub const SPRINKLER: &str = "sprinkler";
    /// A detector.
    pub const DETECTOR: &str = "detector";
    /// A speaker.
    pub const SPEAKER: &str = "speaker";
    /// A diffuser.
    pub const DIFFUSER: &str = "diffuser";
    /// A Room door's kind with no leaves or casing: a lift's landing (`DOOR_LIFT`).
    pub const DOOR_LIFT: &str = "lift";
    /// A plain opening (`DOOR_OPENING`).
    pub const DOOR_OPENING: &str = "opening";
}

/// The house ids' roles (`_Ids(w, <role>, ...)`).
pub mod role {
    /// `room_shell`.
    pub const ROOM: &str = "room";
    /// `wall`.
    pub const WALL: &str = "wall";
    /// `door`.
    pub const DOOR: &str = "door";
    /// `glow_line`.
    pub const GLOWLINE: &str = "glowline";
    /// `ceiling_services`.
    pub const SERVICE: &str = "service";
    /// `interior_zone`.
    pub const ZONE: &str = "zone";
    /// Every role the lobby shell mints, in no order.
    pub const ALL: [&str; 6] = [ROOM, WALL, DOOR, GLOWLINE, SERVICE, ZONE];
}

/// The pieces' Meta components, as the kit names them.
pub mod part {
    /// A slab.
    pub const SLAB: &str = "slab";
    /// The roof slab.
    pub const ROOF: &str = "roof";
    /// A floor tile.
    pub const TILE: &str = "tile";
    /// The ceiling lining.
    pub const LINING: &str = "lining";
    /// A board-formed course.
    pub const BAND: &str = "band";
    /// A plain wall piece.
    pub const WALL: &str = "wall";
    /// Skirting.
    pub const SKIRTING: &str = "skirting";
    /// A jamb lining.
    pub const JAMB: &str = "jamb";
    /// A door head.
    pub const HEAD: &str = "head";
    /// A threshold.
    pub const THRESHOLD: &str = "threshold";
    /// A casing.
    pub const CASING: &str = "casing";
    /// A leaf.
    pub const LEAF: &str = "leaf";
    /// A kick plate.
    pub const KICK: &str = "kick";
    /// A pull bar.
    pub const PULL: &str = "pull";
    /// A pull's standoff.
    pub const STANDOFF: &str = "standoff";
    /// A glow line's channel.
    pub const CHANNEL: &str = "channel";
    /// A glow strip.
    pub const GLOW: &str = "glow";
    /// The interior zone.
    pub const INTERIOR: &str = "interior";
}

/// The kit's finish roles (`FIN`, `seoul_below_kit.py:107` on).
pub mod fin {
    /// `wall_dark`.
    pub const WALL_DARK: &str = "P:Charcoal";
    /// `floor`.
    pub const FLOOR: &str = "P:BlackStone";
    /// `slab`.
    pub const SLAB: &str = "P:Concrete";
    /// `ceiling`.
    pub const CEILING: &str = "P:Charcoal";
    /// `skirting`.
    pub const SKIRTING: &str = "P:BlackStone";
    /// `trim`.
    pub const TRIM: &str = "P:Brass";
    /// `glow`.
    pub const GLOW: &str = "P:Glow";
    /// `steel`.
    pub const STEEL: &str = "P:Stainless";
    /// `grate`.
    pub const GRATE: &str = "P:Grate";
    /// `hood`.
    pub const HOOD: &str = "P:Hood";
    /// `glass`.
    pub const GLASS: &str = "P:Glass";
}

/// The kit's flag sets (`seoul_below_locks.py:31` on), as `seoul_rows`' letters spell them.
pub mod flags {
    /// `FLAG_STRUCT` and `LOCKED`.
    pub const STRUCT: &str = "s";
    /// `DECOR_LOCKED`.
    pub const DECOR_LOCKED: &str = "ds";
    /// `TRIM_LOCKED`.
    pub const TRIM_LOCKED: &str = "dns";
    /// `LIT`.
    pub const LIT: &str = "dns";
}
