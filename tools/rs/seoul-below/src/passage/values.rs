//! The corridor module's named values and name tables (`seoul_below_corridor_base.py`, `seoul_below_signs.py` and the
//! kit's own sizes in `seoul_below_kit.py`), each with its Python name and line.

/// `MODEL_SEP` (`seoul_below_corridor_base.py:49`): model names `<record>/<k>`.
pub const MODEL_SEP: &str = "/";
/// `SEGMENT_TILES` (:50): floor tiles per corridor model.
pub const SEGMENT_TILES: f64 = 6.0;
/// `BAND_EVERY_TILES` (:52): a paving band in place of every second cross joint.
pub const BAND_EVERY_TILES: i64 = 2;
/// `JOIN_TOL` (:55): chord ends closer than this are one point.
pub const JOIN_TOL: f64 = 0.01;
/// `DRAIN_W` (:57): the grated channel's width.
pub const DRAIN_W: f64 = 1.0;
/// `TRAY_INSET` (:58): the tray's centreline off the right wall face.
pub const TRAY_INSET: f64 = 1.5;
/// `TRAY_DROP` (:59): the tray's underside under the lining.
pub const TRAY_DROP: f64 = 1.0;
/// `PIPE_DROP` (:60): the pipes' axis under the lining.
pub const PIPE_DROP: f64 = 1.2;
/// `PIPE_RUNS` (:61): (inset of the axis off the left wall face, radius, whether its finish is `hood` (else
/// `steel`)).
pub const PIPE_RUNS: [(f64, f64, bool); 3] = [(1.0, 0.4, false), (2.2, 0.3, true), (3.2, 0.25, false)];
/// `SERVICES_DEPTH` (:66): every overhead service hangs within this under the lining.
pub const SERVICES_DEPTH: f64 = 2.0;
/// `OPENING_MARGIN` (:67): wall fixtures and segment cuts keep this far from an opening's jamb.
pub const OPENING_MARGIN: f64 = 1.5;
/// `END_MARGIN` (:69): and this far from a corridor's end.
pub const END_MARGIN: f64 = 2.0;
/// `FIRE_STEP` (:70): the step a wall fixture's slot search moves by.
pub const FIRE_STEP: f64 = 0.5;
/// `CAB_W` (:72): the hose cabinet's width.
pub const CAB_W: f64 = 2.6;
/// `CAB_H` (:72): its height.
pub const CAB_H: f64 = 2.6;
/// `CAB_D` (:72): its depth.
pub const CAB_D: f64 = 0.7;
/// `CAB_Z` (:73): its bottom over the floor.
pub const CAB_Z: f64 = 2.8;
/// `CAB_SKIN` (:74): its sheet steel.
pub const CAB_SKIN: f64 = 0.1;
/// `CAB_FRAME` (:75): its door frame's face width.
pub const CAB_FRAME: f64 = 0.15;
/// `CAB_DOOR_T` (:76): its door's thickness.
pub const CAB_DOOR_T: f64 = 0.1;
/// `REEL_R` (:77): the hose reel's radius.
pub const REEL_R: f64 = 1.0;
/// `REEL_T` (:77): and width.
pub const REEL_T: f64 = 0.4;
/// `HANDLE` (:78): a handle's section.
pub const HANDLE: f64 = 0.15;
/// `HANDLE_L` (:79): and its length.
pub const HANDLE_L: f64 = 0.8;
/// `HOSE_EVERY_M` (:80): metres between hose cabinets.
pub const HOSE_EVERY_M: f64 = 45.0;
/// `EXT_R` (:82): the extinguisher's body radius.
pub const EXT_R: f64 = 0.3;
/// `EXT_H` (:82): its height.
pub const EXT_H: f64 = 1.8;
/// `EXT_HEAD` (:83): its valve head's height, part of `EXT_H`.
pub const EXT_HEAD: f64 = 0.35;
/// `EXT_Z` (:84): its foot over the floor.
pub const EXT_Z: f64 = 1.2;
/// `EXT_STANDOFF` (:85): the bracket between the wall's fit-out line and the body.
pub const EXT_STANDOFF: f64 = 0.15;
/// `EXT_BESIDE` (:86): its axis past the cabinet's edge when it stands beside one.
pub const EXT_BESIDE: f64 = 2.0;
/// `BLADE_T` (:88): a blade sign's fin thickness.
pub const BLADE_T: f64 = 0.2;
/// `BLADE_JAMB` (:89): its face off the opening's upstream jamb.
pub const BLADE_JAMB: f64 = 1.0;
/// `SIGN_OVER` (:90): a fixture's sign's centre over the fixture's top.
pub const SIGN_OVER: f64 = 1.0;
/// `LIGHT_KIND` (:115): the glow line's Kit.Light kind.
pub const LIGHT_KIND: &str = "HwaWalkDown";
/// `FIRE_HOSE` (:99).
pub const FIRE_HOSE: (&str, &str) = ("소화전", "FIRE HOSE");
/// `EXTINGUISHER` (:100).
pub const EXTINGUISHER: (&str, &str) = ("소화기", "EXTINGUISHER");
/// `COMPOUND_KO` (:98), around the compound.
pub const COMPOUND_KO: &str = " 구역";
/// `COMPOUND_EN` (:98), before the compound.
pub const COMPOUND_EN: &str = "COMPOUND ";
/// `COMPOUND_RE` (:110), `^t0[1-8]$`: its head and its digit range.
pub const COMPOUND_HEAD: &str = "t0";
/// The compound digits `COMPOUND_RE` takes.
pub const COMPOUND_DIGITS: std::ops::RangeInclusive<char> = '1'..='8';
/// `KEYWORDS` (:102): a `to` name's words and the destination key they sign, most specific first.
pub const KEYWORDS: [(&[&str], &str); 22] = [
    (&["stage"], "STAGE"),
    (&["needle"], "NEEDLE"),
    (&["gust"], "GUST"),
    (&["sky", "gate"], "SKY_GATE"),
    (&["skygate"], "SKY_GATE"),
    (&["dock"], "DOCK"),
    (&["loading"], "DOCK"),
    (&["plant"], "PLANT"),
    (&["entrance"], "ENTRANCE"),
    (&["concourse"], "CONCOURSE"),
    (&["control"], "CONTROL"),
    (&["store"], "STORES"),
    (&["stores"], "STORES"),
    (&["workshop"], "WORKSHOP"),
    (&["crew"], "CREW"),
    (&["staff"], "CREW"),
    (&["green"], "GREEN"),
    (&["exit"], "EXIT"),
    (&["street"], "EXIT"),
    (&["lift"], "LIFT"),
    (&["stair"], "STAIR"),
    (&["stairs"], "STAIR"),
];
/// `WAYFINDING` (`seoul_below_signs.py:17`): a destination key's plate words.
pub const WAYFINDING: [(&str, (&str, &str)); 16] = [
    ("STAGE", ("무대", "STAGE")),
    ("NEEDLE", ("바늘", "NEEDLE")),
    ("GUST", ("바람", "GUST")),
    ("SKY_GATE", ("하늘문", "SKY GATE")),
    ("DOCK", ("하역장", "DOCK")),
    ("PLANT", ("기계층", "PLANT")),
    ("EXIT", ("출구", "EXIT")),
    ("ENTRANCE", ("정문", "MAIN ENTRANCE")),
    ("CONCOURSE", ("콘코스", "CONCOURSE")),
    ("CONTROL", ("공연제어실", "SHOW CONTROL")),
    ("STORES", ("창고", "STORES")),
    ("WORKSHOP", ("작업장", "WORKSHOP")),
    ("CREW", ("직원실", "CREW")),
    ("GREEN", ("대기실", "GREEN ROOM")),
    ("LIFT", ("승강기", "LIFT")),
    ("STAIR", ("계단", "STAIRS")),
];

/// The layout's keys and the corridor record's names (`seoul_below_corridor_base.py:30` on).
pub mod key {
    /// `CORRIDORS`.
    pub const CORRIDORS: &str = "Corridors";
    /// `RISERS`.
    pub const RISERS: &str = "Risers";
    /// `ROOMS`.
    pub const ROOMS: &str = "Rooms";
    /// `STAIRS`.
    pub const STAIRS: &str = "Stairs";
    /// `LIFTS`.
    pub const LIFTS: &str = "Lifts";
    /// `DOCK`.
    pub const DOCK: &str = "Dock";
    /// A Dock's hall.
    pub const HALL: &str = "hall";
    /// A Riser's vestibule.
    pub const VESTIBULE: &str = "vestibule";
    /// A Riser's compound.
    pub const COMPOUND: &str = "compound";
    /// A Lift's stops.
    pub const STOPS: &str = "stops";
    /// A stop's lobby.
    pub const LOBBY: &str = "lobby";
    /// A Lift's id.
    pub const ID: &str = "id";
    /// A record's name.
    pub const NAME: &str = "name";
    /// A corridor's kind.
    pub const KIND: &str = "kind";
    /// Its level.
    pub const LEVEL: &str = "level";
    /// Its start.
    pub const A: &str = "a";
    /// Its end.
    pub const B: &str = "b";
    /// Its clear width.
    pub const WIDTH: &str = "width";
    /// Its floor.
    pub const Z: &str = "z";
    /// Its floor to lining.
    pub const H: &str = "h";
    /// Its openings.
    pub const OPENINGS: &str = "openings";
    /// Its class.
    pub const CLASS: &str = "class";
    /// An opening's side.
    pub const SIDE: &str = "side";
    /// An opening's s.
    pub const S: &str = "s";
    /// An opening's height.
    pub const HEIGHT: &str = "height";
    /// What an opening leads to.
    pub const TO: &str = "to";
    /// `OPENING_SIGN` (:37).
    pub const SIGN: &str = "sign";
    /// `SIGN_KO`.
    pub const KO: &str = "ko";
    /// `SIGN_EN`.
    pub const EN: &str = "en";
}

/// The archive roles whose objects' ids a collinear piece keeps (`seoul_below_corridor_base.py:42` on).
pub mod archive {
    /// `ROLE_WALL`.
    pub const WALL: &str = "service_tunnel_wall";
    /// `ROLE_FLOOR`.
    pub const FLOOR: &str = "service_tunnel_floor";
    /// `ROLE_CABLE`.
    pub const CABLE: &str = "buried_cable_route";
}

/// The corridor's finishes beyond the kit's names (`seoul_below_kit.FIN`, `seoul_below_kit.py:107`).
pub mod fin {
    /// `wall`: board-formed concrete.
    pub const WALL: &str = "P:Concrete";
    /// `black`.
    pub const BLACK: &str = "P:Black";
    /// `sign_plate` (Kit.Finish.SignPlate).
    pub const SIGN_PLATE: &str = "P:Brass";
    /// `sign_text` (Kit.Finish.SignText).
    pub const SIGN_TEXT: &str = "P:BlackStone";
}

/// The house ids' roles and components the corridor mints (`Run._metas`).
pub mod role {
    /// The side walls' role and component.
    pub const WALL: &str = "wall";
    /// The slab's role.
    pub const SLAB: &str = "slab";
    /// Its component.
    pub const FLOOR: &str = "floor";
    /// The tray's role.
    pub const TRAY: &str = "tray";
    /// Its component.
    pub const CABLE_TRAY: &str = "cable_tray";
    /// The rest, each its own component, in `_metas`' order.
    pub const HOUSE: [&str; 15] = [
        TILES,
        JOINT,
        DRAIN,
        END_WALL,
        ROOF,
        LINING,
        SKIRTING,
        GLOW,
        SERVICES,
        PIPE,
        FIRE_HOSE,
        EXTINGUISHER,
        SIGN,
        DOOR,
        ZONE,
    ];
    /// Tiles.
    pub const TILES: &str = "tiles";
    /// Joints.
    pub const JOINT: &str = "joint";
    /// The drain.
    pub const DRAIN: &str = "drain";
    /// End walls.
    pub const END_WALL: &str = "end_wall";
    /// The roof slab.
    pub const ROOF: &str = "roof";
    /// The lining.
    pub const LINING: &str = "lining";
    /// Skirting.
    pub const SKIRTING: &str = "skirting";
    /// The glow line.
    pub const GLOW: &str = "glow";
    /// Ceiling services.
    pub const SERVICES: &str = "services";
    /// Pipes.
    pub const PIPE: &str = "pipe";
    /// Hose cabinets.
    pub const FIRE_HOSE: &str = "fire_hose";
    /// Extinguishers.
    pub const EXTINGUISHER: &str = "extinguisher";
    /// Signs.
    pub const SIGN: &str = "sign";
    /// Doors.
    pub const DOOR: &str = "door";
    /// The interior zone.
    pub const ZONE: &str = "zone";
}

/// The kit's own sizes the corridor's helpers read (`seoul_below_kit._read_house`).
pub mod kit {
    /// `TRAY_W` (`seoul_below_kit.py:198`): a 450 mm ladder tray.
    pub const TRAY_W: f64 = 1.5;
    /// `CABLE_H` is `TRAY_RAIL_H * 2 / 3` (`seoul_below_kit.py:203`): the bundle lies below the rails' top. Its
    /// numerator.
    pub const CABLE_NUM: f64 = 2.0;
    /// Its denominator.
    pub const CABLE_DEN: f64 = 3.0;
    /// `HANG_STEP` and `PIPE_JOINT` are half a `LOWER_TILE` (`seoul_below_kit.py:201`, :202).
    pub const HALF: f64 = 2.0;
    /// `STYLE_PLATE` (`seoul_below_kit.py:75`).
    pub const STYLE_PLATE: &str = "plate";
    /// `FACE_FRONT` (`seoul_below_kit.py:71`).
    pub const FACE_FRONT: &str = "Front";
    /// A sign's frame turns from its face's normal to run along the face (`sub_frame(f, u, v, face_yaw - 90)`).
    pub const FACE_TURN: f64 = 90.0;
    /// The district's paving band (`district_plan.py:1295`, `DETAIL_PLACES` `band_w`).
    pub const BAND_W: f64 = 1.0;
}
