//! The html line of each of `buildGust`'s drawing calls, by the port's module that draws it: the site the tag cursor
//! carries while the call draws (`oracle/recorder.js` attributes a piece to the first frame inside the builder's lines).

/// The block's sites: the html line of each drawing call.
pub mod block {
    pub const TOP_SLAB: u32 = 764;
    pub const GLASS: u32 = 766;
    pub const LOUVRES: u32 = 815;
    pub const CROWN: u32 = 818;
    pub const CROWN_HANJI: u32 = 821;
    pub const CROWN_BITSAL: u32 = 822;
    pub const BAND: u32 = 825;
    pub const SOFFIT: u32 = 826;
    pub const BRACKETS: u32 = 830;
    pub const GREEN: u32 = 831;
    pub const TERRACE: u32 = 833;
}

/// The sites: the html line of each drawing call.
pub mod junction {
    pub const JUNCTION: u32 = 836;
    pub const ROOF: u32 = 839;
    pub const ROOF_EAVE: u32 = 840;
    pub const ROOF_LIP: u32 = 841;
    pub const POSTS: u32 = 844;
    pub const FLOOR: u32 = 846;
    pub const FLOOR_LINE: u32 = 847;
    pub const MULLIONS: u32 = 850;
    pub const X_BAR_A: u32 = 854;
    pub const X_BAR_B: u32 = 855;
    pub const X_LINE_A: u32 = 856;
    pub const X_LINE_B: u32 = 857;
    pub const COLLAR: u32 = 860;
    pub const SEAL: u32 = 862;
    pub const SEAT: u32 = 863;
}

/// The tier's sites: the html line of each drawing call.
pub mod tier {
    pub const EAVE: u32 = 770;
    pub const EAVE_LINE: u32 = 771;
    pub const SLOT_MASS_A: u32 = 775;
    pub const SLOT_MASS_B: u32 = 776;
    pub const SLOT_LINES: u32 = 777;
    pub const SLOT_HANJI: u32 = 778;
    pub const SLOT_BITSAL: u32 = 779;
    pub const PIER_A: u32 = 784;
    pub const PIER_B: u32 = 785;
    pub const PIER_BRACKETS: u32 = 786;
    pub const CORE_PANEL: u32 = 788;
    pub const CORE_LINE: u32 = 789;
    pub const CORE_JAMB_A: u32 = 791;
    pub const CORE_JAMB_B: u32 = 792;
    pub const CORE_LOGGIA: u32 = 793;
    pub const BAY_STONE: u32 = 799;
    pub const BAY_JAMB: u32 = 801;
    pub const BAY_LOGGIA: u32 = 802;
    pub const BLADES: u32 = 810;
}
