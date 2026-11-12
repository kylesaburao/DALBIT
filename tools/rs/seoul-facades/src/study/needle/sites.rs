//! The html line of each of `buildNeedle`'s drawing calls: the site the tag cursor carries while the call draws
//! (`oracle/recorder.js` attributes a piece to the first frame inside the builder's lines).

/// `T.prism('glass', g, g, ya, y1, { uv: 0.4 })`: a course's glass.
pub const COURSE_GLASS: u32 = 652;
/// `T.ring('oak', poly, roofs[k] - 14, ...)`: the oak spandrel ring at a pagoda tier.
pub const SPANDREL: u32 = 653;
/// `fbox(T, 'stone', f, u, yc, -t / 2, pw, h, t)`: a whole pier.
pub const PIER: u32 = 659;
/// `fbox(T, 'stone', ...)` in the feathering steps: a pier's step.
pub const PIER_STEP: u32 = 662;
/// `bracket(T, f, u, roofs[k], 1.3)`: a pier's bracket under a pagoda tier.
pub const PIER_BRACKET: u32 = 665;
/// The two `vline` calls: the light lines on the corner piers.
pub const CORNER_LINE: u32 = 666;
/// `fbox(T, 'hanji', ...)`: the hanji behind a corner's ajasal.
pub const AJASAL_HANJI: u32 = 672;
/// `ajaCell(T, 'bronze', ...)`: a corner's ajasal cell.
pub const AJASAL: u32 = 674;
/// `loggia(T, f, ua, ub, ya, y1 - 3, rec)`: a main face's loggia in the top zone.
pub const LOGGIA: u32 = 677;
/// `fbox(T, 'bronze', ...)`: a fine vertical.
pub const FINE: u32 = 682;
/// `louvres(T, f, p[0], p[1], rec, 0, f.L)`: a plant floor's louvres.
pub const LOUVRES: u32 = 684;
/// A wedge of fin: its tapered stone prism, its seven nose strips in order (the near and far nose edges, the near and
/// far lines, the near and far black insets, the oak), and its flank's glass and rib.
pub struct WedgeSites {
    /// `T.prism('stone', ...)`.
    pub prism: u32,
    /// The strips' `fbox` calls.
    pub strips: [u32; 7],
    /// `quad(T.tb('glassBox'), ...)`.
    pub flank_glass: u32,
    /// `fbox(T, 'dark', f, uf, ...)`.
    pub flank_rib: u32,
}

/// The buttress fin's course (html lines 735 to 751).
pub const FIN: WedgeSites = WedgeSites {
    prism: 735,
    strips: [739, 740, 741, 742, 743, 744, 745],
    flank_glass: 750,
    flank_rib: 751,
};
/// A tier of the drum-side fin's feathered foot (`seg`, html lines 689 to 705).
pub const FOOT_TIER: WedgeSites = WedgeSites {
    prism: 689,
    strips: [693, 694, 695, 696, 697, 698, 699],
    flank_glass: 704,
    flank_rib: 705,
};
/// `fbox(T, 'giwa', ...)` under a foot tier: its drip course.
pub const FOOT_DRIP: u32 = 700;
/// `fbox(T, 'line', ...)` along the drip's edge.
pub const FOOT_DRIP_LINE: u32 = 701;
/// The keel's `fbox` and `vline` calls in order: the stone, the near and far nose edges, the two lines (one line), the
/// oak, the near and far joints (`keel`, html lines 709 to 715).
pub const KEEL: [u32; 7] = [709, 710, 711, 712, 713, 714, 715];
/// The foot's near and far joints where its tiers meet the shaft (html lines 728 and 729).
pub const FOOT_JOINTS: [u32; 2] = [728, 729];
/// `fbox(T, 'dark', f, u0 - 4, ...)`: the near joint where the fin meets the shaft.
pub const JOINT_NEAR: u32 = 753;
/// `fbox(T, 'dark', f, u1 + 4, ...)`: the far joint.
pub const JOINT_FAR: u32 = 754;
/// `fbox(T, 'giwa', ...)`: the fin's eave at a pagoda tier.
pub const FIN_EAVE: u32 = 757;
/// `fbox(T, 'green', ...)`: the planter on a corner's roof stone.
pub const PLANTER: u32 = 761;
/// The two `T.tree.apply` calls on a corner's roof stone, in order.
pub const ROOF_TREES: [u32; 2] = [762, 763];
/// `band(T, poly, roofs[k], ...)`: a pagoda tier's band.
pub const TIER_BAND: u32 = 766;
/// `seal(T, fs[6], ...)`: the seal.
pub const SEAL: u32 = 767;
/// `T.prism('glass', g, g, y0 + 10, rt - 14, { uv: 0.55 })`: a crown tier's glass.
pub const CROWN_GLASS: u32 = 772;
/// `T.prism('stone', poly, poly, y0, y0 + 10)`: a crown tier's plinth.
pub const CROWN_PLINTH: u32 = 773;
/// `T.prism('stone', poly, poly, rt - 14, rt + 19)`: a crown tier's roof stone.
pub const CROWN_ROOF: u32 = 774;
/// `band(T, poly, rt, ...)`: a crown tier's band.
pub const CROWN_BAND: u32 = 775;
/// The crown's pier `fbox` and `bracket`, on one line.
pub const CROWN_PIER: u32 = 778;
/// `fbox(T, 'hanji', ...)`: a crown face's hanji.
pub const CROWN_HANJI: u32 = 780;
/// The crown face's lower and upper `ajaCell` calls, in order.
pub const CROWN_AJASAL: [u32; 2] = [781, 782];
/// `fbox(T, 'bronze', ...)`: a crown face's fine vertical.
pub const CROWN_FINE: u32 = 785;
/// `T.tree(tp[0], y1 + 1, tp[1], 6)`: a crown face's tree.
pub const CROWN_TREE: u32 = 787;
/// `T.prism('sig_abronze', o1, o1, 3290, 3333)`: the finial.
pub const FINIAL: u32 = 791;
/// `T.prism('sig_abronze', o2, o2, 3305, 3314)`: the finial's ring.
pub const FINIAL_RING: u32 = 792;
/// `collar(T, basePoly, 'needle', REC[0])`: the base collar.
pub const COLLAR: u32 = 793;
