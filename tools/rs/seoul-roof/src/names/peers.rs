//! The page peers' names (package P7): the keys of the committed pages' tables the Roof reads, and the classes the
//! Roof's rules give a peer row ([`seoul_core::facts::PeerRow::class`]), each under its Python name with its file.

/// The page keys, as the sections write them (their home is `seoul_core::peers::key`).
pub use seoul_core::peers::key;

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
