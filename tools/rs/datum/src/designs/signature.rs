//! Three of the near ring's designs: `hanji_lantern`, `dancheong_frame` and `jade_pagoda`.

use serde::{Deserialize, Serialize};

use crate::scalars::PLAIN_MULLION;

/// Hanji Lantern's crown (`lantern`): studs, with `size` and `core` as shares.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Lantern {
    /// Height.
    pub h: f64,
    /// The cap.
    pub cap: f64,
    /// Half side over the shaft top, a share.
    pub size: f64,
    /// The frame's section.
    pub frame: f64,
    /// A lattice bar's section.
    pub bar: f64,
    /// Lattice bars per face.
    pub lattice: u32,
    /// The translucent shell, a share.
    pub core: f64,
    /// The cap's overhang.
    pub eave: f64,
}

/// NW's Korean craft-paper house (`DESIGNS["hanji_lantern"]`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct HanjiLantern {
    /// The part estimate.
    pub target: u32,
    /// The glass finish.
    pub glass: String,
    /// The folds: (share of the height to the lantern base, half side just below, just above).
    pub profile: Vec<(f64, f64, f64)>,
    /// The chamfer leg, a share of the current half side.
    pub chamfer: f64,
    /// Floors per chamfer glass plate.
    pub chamfer_floors: u32,
    /// Brass seam width, studs.
    pub seam: f64,
    /// Crease band height, studs.
    pub crease: f64,
    /// The lantern crown.
    pub lantern: Lantern,
}

pub(super) fn hanji_lantern() -> HanjiLantern {
    HanjiLantern {
        target: 1590,
        glass: "SilverGlass".to_owned(),
        profile: vec![
            (0.0, 0.92, 0.92),
            (0.45, 0.84, 0.78),
            (0.7, 0.7, 0.62),
            (0.88, 0.54, 0.47),
            (1.0, 0.42, 0.42),
        ],
        chamfer: 0.16,
        chamfer_floors: 10,
        seam: 2.0,
        crease: 1.5,
        lantern: Lantern {
            h: 150.0,
            cap: 14.0,
            size: 1.15,
            frame: 3.0,
            bar: 1.2,
            lattice: 3,
            core: 0.6,
            eave: 4.0,
        },
    }
}

/// Dancheong Frame's corner bracket blocks (`gongpo`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Gongpo {
    /// Blocks per corner.
    pub n: u32,
    /// Each block this much wider each side.
    pub step: f64,
    /// A block's height.
    pub h: f64,
}

/// Dancheong Frame's ring beam (`ring`), studs.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct RingBeam {
    /// The beam's height.
    pub h: f64,
    /// The eave lip's overhang.
    pub lip: f64,
    /// The eave lip's thickness.
    pub lip_h: f64,
}

/// Dancheong Frame's junction floors (`junction`), studs.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct DancheongJunction {
    /// The deck's overhang past the box.
    pub out: f64,
    /// Columns in from the box face.
    pub col_in: f64,
    /// The columns' radius.
    pub col_r: f64,
    /// The inner room in from the box face.
    pub room_in: f64,
}

/// The NE twins' engineering house (`DESIGNS["dancheong_frame"]`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct DancheongFrame {
    /// The part estimate (the twins' mean).
    pub target: u32,
    /// The frame finish.
    pub frame: String,
    /// The glass box's half side.
    pub r#box: f64,
    /// The column side at the ground, a share of the slot side.
    pub col: f64,
    /// The column side at the top.
    pub col_top: f64,
    /// Belt spacing, studs.
    pub belt: f64,
    /// Belt depth, studs.
    pub belt_h: f64,
    /// The truss chord's section, studs.
    pub chord: f64,
    /// The V-brace's section, studs.
    pub brace: f64,
    /// The roof slab, studs.
    pub roof: f64,
    /// The corner brackets.
    pub gongpo: Gongpo,
    /// The columns' rise above the roof, a share of the slot side.
    pub frame_top: f64,
    /// The ring beam.
    pub ring: RingBeam,
    /// The junction floors.
    pub junction: DancheongJunction,
}

pub(super) fn dancheong_frame() -> DancheongFrame {
    DancheongFrame {
        target: 1560,
        frame: "FrameRed".to_owned(),
        r#box: 0.88,
        col: 0.12,
        col_top: 0.07,
        belt: 240.0,
        belt_h: 40.0,
        chord: 3.0,
        brace: 2.5,
        roof: 4.0,
        gongpo: Gongpo {
            n: 3,
            step: 2.5,
            h: 4.0,
        },
        frame_top: 0.25,
        ring: RingBeam {
            h: 8.0,
            lip: 4.0,
            lip_h: 1.5,
        },
        junction: DancheongJunction {
            out: 2.0,
            col_in: 14.0,
            col_r: 8.0,
            room_in: 26.0,
        },
    }
}

/// Jade Pagoda's eaves (`eave`), studs.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Eave {
    /// The eave slab.
    pub h: f64,
    /// The overhang.
    pub out: f64,
    /// The upturned corner wedge's length.
    pub corner: f64,
    /// Its width.
    pub corner_w: f64,
    /// Its rise.
    pub rise: f64,
    /// Its reach past the corner.
    pub tip: f64,
    /// A bracket's width.
    pub bracket_w: f64,
    /// A bracket's depth.
    pub bracket_h: f64,
}

/// Jade Pagoda's finial (`finial`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Finial {
    /// Height, studs.
    pub h: f64,
    /// Disc radii, shares of the top tier's half side.
    pub discs: Vec<f64>,
    /// Disc height, a share of `h`.
    pub disc_h: f64,
    /// The rod, studs.
    pub rod: f64,
}

/// E's southern trading house (`DESIGNS["jade_pagoda"]`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct JadePagoda {
    /// The part estimate.
    pub target: u32,
    /// The glass finish.
    pub glass: String,
    /// The podium, a share of the slot halves.
    pub base: f64,
    /// The podium's top z, studs.
    pub base_top: f64,
    /// Tiers.
    pub tiers: u32,
    /// Each tier this share of the one below's height.
    pub rise: f64,
    /// The first tier's half side, a share of the slot's smaller half.
    pub tier: f64,
    /// Each next tier's share.
    pub narrow: f64,
    /// Degrees, tier by tier in turn.
    pub yaws: Vec<f64>,
    /// Plates per tier.
    pub plates: u32,
    /// Each plate this many studs wider each side than the one below.
    pub flare: f64,
    /// Flaring rib spacing, studs.
    pub rib: f64,
    /// A rib's section.
    pub rib_w: f64,
    /// A rib's offset off the slab line.
    pub rib_out: f64,
    /// Podium mullion spacing.
    pub mullion: f64,
    /// The eaves.
    pub eave: Eave,
    /// The finial.
    pub finial: Finial,
}

pub(super) fn jade_pagoda() -> JadePagoda {
    JadePagoda {
        target: 1190,
        glass: "JadeGlass".to_owned(),
        base: 0.94,
        base_top: -200.0,
        tiers: 6,
        rise: 0.85,
        tier: 0.86,
        narrow: 0.8,
        yaws: vec![0.0, 45.0],
        plates: 5,
        flare: 2.0,
        rib: 16.0,
        rib_w: 1.5,
        rib_out: 0.5,
        mullion: PLAIN_MULLION,
        eave: Eave {
            h: 3.0,
            out: 6.0,
            corner: 16.0,
            corner_w: 3.0,
            rise: 7.0,
            tip: 4.0,
            bracket_w: 3.0,
            bracket_h: 5.0,
        },
        finial: Finial {
            h: 60.0,
            discs: vec![0.5, 0.36, 0.24, 0.14],
            disc_h: 0.12,
            rod: 2.0,
        },
    }
}
