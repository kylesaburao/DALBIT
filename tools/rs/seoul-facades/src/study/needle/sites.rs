//! The html line of each of `buildNeedle`'s drawing calls: the site the tag cursor carries while the call draws
//! (`oracle/recorder.js` attributes a piece to the first frame inside the builder's lines).

/// `T.prism('glass', g, g, ya, y1, { uv: 0.4 })`: a course's glass.
pub const COURSE_GLASS: u32 = 880;
/// `T.ring('oak', poly, roofs[k] - 14, ...)`: the oak spandrel ring at a pagoda tier.
pub const SPANDREL: u32 = 881;
/// `fbox(T, 'stone', f, u, yc, -t / 2, pw, h, t)`: a whole pier.
pub const PIER: u32 = 887;
/// `fbox(T, 'stone', ...)` in the feathering steps: a pier's step.
pub const PIER_STEP: u32 = 890;
/// `bracket(T, f, u, roofs[k], 1.3)`: a pier's bracket under a pagoda tier.
pub const PIER_BRACKET: u32 = 893;
/// The two `vline` calls: the light lines on the corner piers.
pub const CORNER_LINE: u32 = 894;
/// `fbox(T, 'hanji', ...)`: the hanji behind a corner's ajasal.
pub const AJASAL_HANJI: u32 = 900;
/// `ajaCell(T, 'bronze', ...)`: a corner's ajasal cell.
pub const AJASAL: u32 = 902;
/// `loggia(T, f, ua, ub, ya, y1 - 3, rec)`: a main face's loggia in the top zone.
pub const LOGGIA: u32 = 905;
/// `fbox(T, 'bronze', ...)`: a fine vertical.
pub const FINE: u32 = 910;
/// `louvres(T, f, p[0], p[1], rec, 0, f.L)`: a plant floor's louvres.
pub const LOUVRES: u32 = 912;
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

/// The buttress fin's course (html lines 963 to 979).
pub const FIN: WedgeSites = WedgeSites {
    prism: 963,
    strips: [967, 968, 969, 970, 971, 972, 973],
    flank_glass: 978,
    flank_rib: 979,
};
/// A tier of the drum-side fin's feathered foot (`seg`, html lines 917 to 933).
pub const FOOT_TIER: WedgeSites = WedgeSites {
    prism: 917,
    strips: [921, 922, 923, 924, 925, 926, 927],
    flank_glass: 932,
    flank_rib: 933,
};
/// `fbox(T, 'giwa', ...)` under a foot tier: its drip course.
pub const FOOT_DRIP: u32 = 928;
/// `fbox(T, 'line', ...)` along the drip's edge.
pub const FOOT_DRIP_LINE: u32 = 929;
/// The keel's `fbox` and `vline` calls in order: the stone, the near and far nose edges, the two lines (one line), the
/// oak, the near and far joints (`keel`, html lines 937 to 943).
pub const KEEL: [u32; 7] = [937, 938, 939, 940, 941, 942, 943];
/// The foot's near and far joints where its tiers meet the shaft (html lines 956 and 957).
pub const FOOT_JOINTS: [u32; 2] = [956, 957];
/// `fbox(T, 'dark', f, u0 - 4, ...)`: the near joint where the fin meets the shaft.
pub const JOINT_NEAR: u32 = 981;
/// `fbox(T, 'dark', f, u1 + 4, ...)`: the far joint.
pub const JOINT_FAR: u32 = 982;
/// `fbox(T, 'giwa', ...)`: the fin's eave at a pagoda tier.
pub const FIN_EAVE: u32 = 985;
/// `fbox(T, 'green', ...)`: the planter on a corner's roof stone.
pub const PLANTER: u32 = 989;
/// The two `T.tree.apply` calls on a corner's roof stone, in order.
pub const ROOF_TREES: [u32; 2] = [990, 991];
/// `band(T, poly, roofs[k], ...)`: a pagoda tier's band.
pub const TIER_BAND: u32 = 994;
/// `seal(T, fs[6], ...)`: the seal.
pub const SEAL: u32 = 995;
/// `T.prism('glass', g, g, y0 + 10, rt - 14, { uv: 0.55 })`: a crown tier's glass.
pub const CROWN_GLASS: u32 = 1000;
/// `T.prism('stone', poly, poly, y0, y0 + 10)`: a crown tier's plinth.
pub const CROWN_PLINTH: u32 = 1001;
/// `T.prism('stone', poly, poly, rt - 14, rt + 19)`: a crown tier's roof stone.
pub const CROWN_ROOF: u32 = 1002;
/// `band(T, poly, rt, ...)`: a crown tier's band.
pub const CROWN_BAND: u32 = 1003;
/// The crown's pier `fbox` and `bracket`, on one line.
pub const CROWN_PIER: u32 = 1006;
/// `fbox(T, 'hanji', ...)`: a crown face's hanji.
pub const CROWN_HANJI: u32 = 1008;
/// The crown face's lower and upper `ajaCell` calls, in order.
pub const CROWN_AJASAL: [u32; 2] = [1009, 1010];
/// `fbox(T, 'bronze', ...)`: a crown face's fine vertical.
pub const CROWN_FINE: u32 = 1013;
/// `T.tree(tp[0], y1 + 1, tp[1], 6)`: a crown face's tree.
pub const CROWN_TREE: u32 = 1015;
/// `T.prism('sig_abronze', o1, o1, 3290, 3333)`: the finial.
pub const FINIAL: u32 = 1019;
/// `T.prism('sig_abronze', o2, o2, 3305, 3314)`: the finial's ring.
pub const FINIAL_RING: u32 = 1020;
/// `collar(T, basePoly, 'needle', REC[0])`: the base collar.
pub const COLLAR: u32 = 1021;
/// `collarSeat(T, basePoly, 'needle', REC[0])`: the junction seat, drawn last.
pub const SEAT: u32 = 1022;
