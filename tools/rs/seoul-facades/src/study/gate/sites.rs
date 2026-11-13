//! The html line of each of `buildGate`'s drawing calls, by the port's module that draws it: the site the tag cursor
//! carries while the call draws (`oracle/recorder.js` attributes a piece to the first frame inside the builder's lines).

/// The html lines of the inner face's drawing calls.
pub mod terrace {
    pub const MULLION: u32 = 1043;
    pub const SLAB: u32 = 1046;
    pub const SLAB_BRACKET: u32 = 1047;
    pub const DECK: u32 = 1048;
    pub const NOSE: u32 = 1049;
    pub const FRONT_GUARD: u32 = 1050;
    pub const SIDE_GUARD: u32 = 1052;
    pub const PLANTER: u32 = 1053;
    pub const PLANTER_TREE: u32 = 1054;
    pub const BACK_TREE: u32 = 1055;
    pub const BED: u32 = 1057;
    pub const BENCH: u32 = 1068;
}

/// The html lines of the tables' and the pergola's drawing calls.
pub mod furniture {
    pub const TABLE: u32 = 1060;
    pub const SIDE_STOOLS: u32 = 1061;
    pub const END_STOOLS: u32 = 1062;
    pub const POLE: u32 = 1064;
    pub const CANOPY: u32 = 1065;
    pub const POST: u32 = 1070;
    pub const BEAM: u32 = 1071;
    pub const SLAT: u32 = 1072;
}

/// The html lines of the stop's drawing calls.
pub mod lift_stop {
    pub const PORTAL: u32 = 1076;
    pub const SILL: u32 = 1077;
    pub const LEAF: u32 = 1079;
    pub const LEAF_LINE: u32 = 1080;
    pub const SCREEN: u32 = 1082;
    pub const POST: u32 = 1083;
    pub const CANOPY: u32 = 1085;
    pub const CANOPY_LINE: u32 = 1086;
}

/// The html lines of the faces' drawing calls.
pub mod frames {
    pub const MASS: u32 = 1091;
    pub const MASS_LINE: u32 = 1092;
    pub const BAY_LINE: u32 = 1096;
    pub const JAMB_A: u32 = 1103;
    pub const JAMB_B: u32 = 1104;
    pub const HEAD_A: u32 = 1105;
    pub const HEAD_B: u32 = 1106;
    pub const SILL: u32 = 1108;
    pub const HANJI: u32 = 1110;
    pub const GRID: u32 = 1111;
    pub const BLANK: u32 = 1113;
    pub const MULLION: u32 = 1114;
    pub const LOGGIA_HALF: u32 = 1115;
    pub const LOGGIA_WHOLE: u32 = 1116;
    pub const LOUVRES: u32 = 1120;
    pub const BRACKET: u32 = 1122;
    pub const PLANTER: u32 = 1123;
}

/// The html lines of the segment's own drawing calls.
pub mod segment {
    pub const GLASS: u32 = 1039;
    pub const BAND: u32 = 1126;
}

/// The html lines of the drawing calls.
pub mod lintel {
    pub const LINTEL: u32 = 1132;
    pub const UNDER: u32 = 1133;
    pub const LINES: u32 = 1135;
    pub const BAND: u32 = 1137;
    pub const SOFFIT: u32 = 1138;
    pub const HANJI: u32 = 1144;
    pub const GRID: u32 = 1145;
    pub const BRACKET: u32 = 1147;
    pub const COLLAR: u32 = 1149;
    pub const SEAL: u32 = 1151;
    pub const SEAT: u32 = 1152;
}
