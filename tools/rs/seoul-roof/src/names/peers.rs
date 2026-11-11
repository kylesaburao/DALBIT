//! The page peers' names (package P7): the keys of the committed pages' tables the Roof reads, and the classes the
//! Roof's rules give a peer row ([`seoul_core::facts::PeerRow::class`]), each under its Python name with its file.

/// The page keys, as the sections write them.
pub mod key {
    /// A rig, ring, hanger, saddle or fixture row's id (`seoul_roof_checks_names.ID`, `:66`).
    pub const ID: &str = "Id";
    /// A point's east (`seoul_roof_fit.X`, `:77`).
    pub const X: &str = "x";
    /// A point's north (`seoul_roof_fit.Y`, `:77`).
    pub const Y: &str = "y";
    /// A point's height, and a terrace's floor (`seoul_roof_fit.Z`, `:77`).
    pub const Z: &str = "z";
    /// Towers' terraces table (`seoul_roof_fit.TERRACES`, `:78`; `seoul_towers_layout.KEY_TERRACES`).
    pub const TERRACES: &str = "Terraces";
    /// A terrace's ledge outline (`seoul_roof_fit.TERRACE_OUTLINE`, `:80`).
    pub const TERRACE_OUTLINE: &str = "outline";
    /// A terrace's two ends (`seoul_roof_fit.TERRACE_ENDS`, `:79`).
    pub const TERRACE_ENDS: &str = "ends";
    /// A terrace end's inner point (`seoul_stadium.E_INNER`, `:185`).
    pub const E_INNER: &str = "inner";
    /// A terrace end's outer point (`seoul_stadium.E_OUTER`, `:185`).
    pub const E_OUTER: &str = "outer";
    /// Production's rig table (`seoul_production_rig.RIG`, `:92`).
    pub const RIG: &str = "Rig";
    /// The rig's trusses (`seoul_production_rig.RIG_TRUSSES`, `:97`).
    pub const RIG_TRUSSES: &str = "Trusses";
    /// The rig's hangers (`seoul_production_rig.RIG_HANGERS`, `:98`).
    pub const RIG_HANGERS: &str = "Hangers";
    /// The rig's rings (`seoul_production_rig.RIG_RINGS`, `:99`).
    pub const RIG_RINGS: &str = "Rings";
    /// A truss's chords (`seoul_production_rig.TRUSS_CHORDS`, `:102`).
    pub const TRUSS_CHORDS: &str = "Chords";
    /// A truss's verticals (`seoul_production_rig.TRUSS_VERTICALS`, `:103`).
    pub const TRUSS_VERTICALS: &str = "Verticals";
    /// A truss's diagonals (`seoul_production_rig.TRUSS_DIAGONALS`, `:104`).
    pub const TRUSS_DIAGONALS: &str = "Diagonals";
    /// A beam row's first axis end (`seoul_production_rig._beam`, `:124`).
    pub const BEAM_A: &str = "A";
    /// Its second axis end (`seoul_production_rig._beam`, `:124`).
    pub const BEAM_B: &str = "B";
    /// Its width (`seoul_production_rig._beam`, `:124`).
    pub const BEAM_W: &str = "W";
    /// Its depth (`seoul_production_rig._beam`, `:124`).
    pub const BEAM_H: &str = "H";
    /// A hanger's saddle (`seoul_production_rig.HANGER_SADDLE`, `:220`).
    pub const HANGER_SADDLE: &str = "Saddle";
    /// A saddle's seat (`seoul_production_spines.SADDLE_SEAT`, `:98`).
    pub const SADDLE_SEAT: &str = "Seat";
    /// A saddle's centre (`seoul_production_rig.SADDLE_C`, `:220`).
    pub const SADDLE_C: &str = "C";
    /// A saddle's size (`seoul_production_rig.SADDLE_SIZE`, `:220`).
    pub const SADDLE_SIZE: &str = "Size";
    /// A saddle's angles (`seoul_production_rig.SADDLE_ANGLES`, `:220`).
    pub const SADDLE_ANGLES: &str = "Angles";
    /// A ring's inner radius (`seoul_roof_fit.RING_IN`, `:75`).
    pub const RING_IN: &str = "InnerR";
    /// A ring's outer radius (`seoul_roof_fit.RING_OUT`, `:75`).
    pub const RING_OUT: &str = "OuterR";
    /// A ring's top (`seoul_roof_fit.RING_TOP`, `:75`).
    pub const RING_TOP: &str = "ZMax";
    /// Production's fixtures (`seoul_roof_fit.FIXTURES`, `:74`).
    pub const FIXTURES: &str = "Fixtures";
    /// A fixture's position (`seoul_roof_fit.FX_POS`, `:76`).
    pub const FX_POS: &str = "Position";
    /// A fixture's size (`seoul_roof_fit.FX_SIZE`, `:76`).
    pub const FX_SIZE: &str = "Size";
}

/// A peer row's class.
pub mod class {
    /// A Stadium row outside the fork family (`seoul_roof_checks_names.PEER_DRUM`, `:69`).
    pub const PEER_DRUM: &str = "drum";
    /// A fork family row (`seoul_roof_fork_rules.PEER_FORK`, `:34`).
    pub const PEER_FORK: &str = "fork";
    /// A fork family top shoe (`seoul_roof_fork_rules.PEER_FORK_SHOE`, `:34`).
    pub const PEER_FORK_SHOE: &str = "fork_shoe";
    /// A Towers row of no other class (`seoul_roof_tower_rules.PEER_TOWER`, `:39`).
    pub const PEER_TOWER: &str = "tower";
    /// A roof shoe's row (`seoul_roof_tower_rules.PEER_SHOE`, `:39`).
    pub const PEER_SHOE: &str = "shoe";
    /// SKY GATE's tip beam (`seoul_roof_tower_rules.PEER_BEARER`, `:39`).
    pub const PEER_BEARER: &str = "bearer_beam";
    /// The kit's proud stone (`seoul_roof_tower_rules.PEER_STONE`, `:39`).
    pub const PEER_STONE: &str = "kit_stone";
    /// A Production row of no other class (`seoul_roof_checks_names.PEER_RIG`, `:71`).
    pub const PEER_RIG: &str = "rig";
    /// A rig ring's row (`seoul_roof_checks_names.PEER_RING`, `:71`).
    pub const PEER_RING: &str = "ring";
    /// A hanger's or its saddle's row (`seoul_roof_checks_names.PEER_HANGER`, `:71`).
    pub const PEER_HANGER: &str = "hanger";
    /// A truss member's row (`seoul_roof_checks_names.PEER_TRUSS`, `:71`).
    pub const PEER_TRUSS: &str = "truss";
    /// A dropped rig member's row (`seoul_roof_checks_names.PEER_DROPPED`, `:71`).
    pub const PEER_DROPPED: &str = "dropped";
    /// An exposed rig member's row (`seoul_roof_checks_names.PEER_EXPOSED`, `:71`): given by the checks, which read
    /// the rig envelopes; the peers node leaves such a row [`PEER_RIG`].
    pub const PEER_EXPOSED: &str = "exposed";
}

/// A house id's separator (`seoul_roof_tower_rules.ID_SEP`, `:38`).
pub const ID_SEP: char = '.';
