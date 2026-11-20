//! ECLIPSE's furniture, dressing and overhead rig (render_plan.py:2767 to 2927), and the club's footprint helpers it
//! uses (render_plan.py:1712 to 1770 and 1979): ledge boxes, standing and high-top boxes and the halo's oval points.
//! Drawn, registered and given walk targets.

use crate::consts::{
    BLACK, BRASS, CLEAR_AISLE, CLUB_ACOUSTIC_RUNS, CLUB_ARRAYS, CLUB_BANQUETTE_TABLES, CLUB_BANQUETTES,
    CLUB_BAR_SPEAKER, CLUB_COCKTAIL_R, CLUB_COFFEE_HALF, CLUB_COL_RING_R, CLUB_COL_RINGS, CLUB_DOOR_LEAF,
    CLUB_DOOR_PLAQUE, CLUB_E, CLUB_HAZE, CLUB_HAZE_FLOOR, CLUB_HIGHTOP_R, CLUB_HIGHTOP_REACH, CLUB_HIGHTOPS, CLUB_INK,
    CLUB_LASERS, CLUB_LASERS_BOOTH, CLUB_LASERS_WALL, CLUB_LED_WALL, CLUB_LOUNGE, CLUB_LOUNGE_DROP, CLUB_SOFA_GROUPS,
    CLUB_STANDING_TOPS, CLUB_SW_CORNER_SPEAKER, CLUB_SW_SPEAKER, CLUB_TX, CLUB_TY, CLUB_VIP_DANCE, CLUB_VIP_SPEAKERS,
    CLUB_WALL_LEDGES, CORONA, CORONA_LIGHTS, DOOR_LEAF_T, FACE_E, FACE_N, FACE_W, FAINT, HALO_INNER, HALO_INNER_CABLES,
    HALO_INNER_HEADS, HALO_INNER_STROBES, HALO_OUTER, HALO_OUTER_CABLES, HALO_OUTER_HEADS, HALO_OUTER_STROBES, INK,
    INT_X, LEDGE_D, LEDGE_FOOT_SET, LIGHT, PARTITION_T, PARTITION_Y, PHOTO_WALL, PIT_LEDGES, SECURITY_PODIUM,
    SPEAK_DOOR, STAND_REACH, STOOL_HALF, VESTIBULE, VESTIBULE_WALL, VIP_CHAMPAGNE_WALL, VIP_DANCE_TILE,
    VIP_DANCE_TILES, VIP_HOST_STAND, VIP_RAIL_STOOL_Y, VIP_RAIL_STOOLS, VIP_RAIL_TABLE, VIP_RESTROOM_DOOR,
    hightop_stools, sofa_group,
};
use crate::num::{Float, Int, Num};
use crate::py;
use crate::pyfmt::{fixed, general};
use crate::registry::{Compass, Group, Kind, Level, Registry};
use crate::svg::View;
use crate::{attrs, text};

/// The function the grouping data names as the caller of this module's targets.
const FN: &str = "eclipse_fitout";
/// Black leather.
const LEATHER: &str = BLACK;
/// The white edge light.
const EDGE: &str = "#f4f6f8";
/// The violet accent.
const VIOLET: &str = "#9b7bd8";
/// A leaning ledge's wood.
const LEDGE_WOOD: &str = "#6b5a48";
/// A club table's dark top.
const TABLE_TOP: &str = "#2a2624";
/// A bar stool's seat.
const STOOL: &str = "#8a7560";
/// A faint overhead line.
const OVERHEAD: &str = "#9a9389";
/// A club caption's colour.
const CAPTION: &str = "#b9a98f";
/// The parked door leaf's colour.
const LEAF: &str = "#57504a";

/// render_plan.py:1712 `ledge_box`: the footprint of a ledge on the wall line or rail line (x0, y0)-(x1, y1),
/// LEDGE_D deep toward its front.
///
/// # Panics
/// When `face` is not one of the four yaws, as the Python's dict lookup raises `KeyError`.
#[must_use]
pub fn ledge_box(x0: Num, y0: Num, x1: Num, y1: Num, face: Num) -> [Num; 4] {
    let d = LEDGE_D;
    match Compass::from_yaw(face) {
        Compass::E => [x0, y0, x0 + d, y1],
        Compass::W => [x0 - d, y0, x0, y1],
        Compass::N => [x0, y0, x1, y0 + d],
        Compass::S => [x0, y0 - d, x1, y0],
    }
}

/// render_plan.py:1719 `pit_ledge_face`: the club-floor side of a pit ledge: west runs face west, north runs north.
#[must_use]
pub fn pit_ledge_face(seg: &[Num; 4]) -> Num {
    if seg[0] == seg[2] { FACE_W } else { FACE_N }
}

/// render_plan.py:1755 `standing_box`: the footprint of a standing high-top: the top alone.
#[must_use]
pub fn standing_box(top: [Num; 2]) -> [Num; 4] {
    let [x, y] = top;
    [
        x - CLUB_HIGHTOP_R,
        y - CLUB_HIGHTOP_R,
        x + CLUB_HIGHTOP_R,
        y + CLUB_HIGHTOP_R,
    ]
}

/// render_plan.py:1761 `hightop_box`: the axis-aligned footprint of a high-top and its stools.
#[must_use]
pub fn hightop_box(top: &[Num; 4]) -> [Num; 4] {
    let (x, y) = (top[0], top[1]);
    let stools = hightop_stools(top);
    let mut xs = vec![x - CLUB_HIGHTOP_R, x + CLUB_HIGHTOP_R];
    let mut ys = vec![y - CLUB_HIGHTOP_R, y + CLUB_HIGHTOP_R];
    for s in &stools {
        for d in [Int(-1), Int(1)] {
            xs.push(s[0] + d * STOOL_HALF);
        }
    }
    for s in &stools {
        for d in [Int(-1), Int(1)] {
            ys.push(s[1] + d * STOOL_HALF);
        }
    }
    let lo = |v: &[Num]| py::min_from(v[0], v[1..].iter().copied());
    let hi = |v: &[Num]| py::max_from(v[0], v[1..].iter().copied());
    [
        py::round_to(lo(&xs), 2),
        py::round_to(lo(&ys), 2),
        py::round_to(hi(&xs), 2),
        py::round_to(hi(&ys), 2),
    ]
}

/// render_plan.py:1979 `halo_point`: the plan point of oval `o` (cx, cy, rx, ry) at parametric angle `deg`.
#[must_use]
pub fn halo_point(o: &[Num; 4], deg: Num) -> [Num; 2] {
    let t = py::radians(deg);
    [o[0] + o[2] * py::cos(t), o[1] + o[3] * py::sin(t)]
}

/// An oval's outline as a polyline element with the given stroke attributes.
fn halo_ring(v: &View, o: &[Num; 4], style: &str) -> String {
    let mut ring: Vec<[Num; 2]> = py::upto(Int(360)).into_iter().map(|d| halo_point(o, d)).collect();
    ring.push(ring[0]);
    format!("<polyline points=\"{}\" fill=\"none\" {style}/>", v.points(&ring, " "))
}

/// render_plan.py:2767 `eclipse_fitout`: ECLIPSE's furniture, dressing and overhead rig: drawn, registered and given
/// walk targets.
pub fn eclipse_fitout(reg: &mut Registry, v: &View) -> Vec<String> {
    let lower = Level::Lower;
    let mut out = Vec::new();
    let lw = Float(0.6);
    let ga = CLEAR_AISLE / 2;

    // the flush door's leaf parked open on the HWA face, and the backlit plaque south of the door
    out.push(v.rect4(&*CLUB_DOOR_LEAF, attrs![fill = LEAF]));
    reg.reg_kind(lower, "club flush door (parked open)", *CLUB_DOOR_LEAF, Kind::Solid);
    out.push(v.rect(
        INT_X - DOOR_LEAF_T,
        CLUB_DOOR_PLAQUE[0],
        INT_X,
        CLUB_DOOR_PLAQUE[1],
        attrs![fill = EDGE],
    ));

    // vestibule: the security podium registered, the lit wordmark photo wall with room to stand before it
    reg.reg(lower, "security podium", *SECURITY_PODIUM);
    let [pw0, pw1, _] = *PHOTO_WALL;
    let py_ = VESTIBULE[1] + VESTIBULE_WALL;
    out.push(v.rect(pw0, py_, pw1, py_ + 0.5, attrs![fill = EDGE]));
    reg.target(lower, "club photo wall", &[[(pw0 + pw1) / 2, py_ + ga]], Group::of(FN));

    // leaning ledges: on the pit's west and north rails and along the walls, a foot rail under each
    let mut ledges: Vec<([Num; 4], Num)> = PIT_LEDGES.iter().map(|s| (*s, pit_ledge_face(s))).collect();
    ledges.extend(CLUB_WALL_LEDGES.iter().map(|l| ([l[0], l[1], l[2], l[3]], l[4])));
    for (seg, face) in ledges {
        let b = ledge_box(seg[0], seg[1], seg[2], seg[3], face);
        out.push(v.rect4(&b, attrs![fill = LEDGE_WOOD, stroke = INK, stroke_width = lw]));
        let f: (Num, Num) = match Compass::from_yaw(face) {
            Compass::E => (Int(1), Int(0)),
            Compass::W => (Int(-1), Int(0)),
            Compass::N => (Int(0), Int(1)),
            Compass::S => (Int(0), Int(-1)),
        };
        let [x0, y0, x1, y1] = seg;
        out.push(v.line(
            x0 + f.0 * LEDGE_FOOT_SET,
            y0 + f.1 * LEDGE_FOOT_SET,
            x1 + f.0 * LEDGE_FOOT_SET,
            y1 + f.1 * LEDGE_FOOT_SET,
            attrs![stroke = BRASS, stroke_width = 0.8],
        ));
        reg.reg(lower, "club ledge", b);
    }
    for &[x, y] in CLUB_COL_RINGS.iter() {
        // drink-ledge rings round C2 and C3
        out.push(v.circle(
            x,
            y,
            *CLUB_COL_RING_R - LEDGE_D / 2,
            attrs![fill = "none", stroke = LEDGE_WOOD, stroke_width = LEDGE_D * v.sc],
        ));
    }

    // high-tops: round counter-height tops with a brass footring, stools round them
    for top in CLUB_HIGHTOPS {
        let (x, y) = (top[0], top[1]);
        for [sx, sy, _] in hightop_stools(&top) {
            out.push(v.rect(
                sx - STOOL_HALF,
                sy - STOOL_HALF,
                sx + STOOL_HALF,
                sy + STOOL_HALF,
                attrs![fill = STOOL, stroke = INK, stroke_width = lw],
            ));
            let d = py::hypot(sx - x, sy - y);
            let r = *CLUB_HIGHTOP_REACH + ga; // every stool reachable from its own side
            reg.target(
                lower,
                "club high-top stool",
                &[[x + (sx - x) / d * r, y + (sy - y) / d * r]],
                Group::of(FN).with("x", x).with("y", y),
            );
        }
        out.push(v.circle(
            x,
            y,
            CLUB_HIGHTOP_R,
            attrs![fill = TABLE_TOP, stroke = BRASS, stroke_width = 1],
        ));
        reg.reg(lower, "club high-top", hightop_box(&top));
    }
    for [x, y] in *CLUB_STANDING_TOPS {
        // standing tops: the guests' reach drawn dashed, as the hall's
        out.push(v.circle(
            x,
            y,
            CLUB_HIGHTOP_R + STAND_REACH,
            attrs![
                fill = "none",
                stroke = FAINT,
                stroke_width = 0.6,
                stroke_dasharray = "3 2"
            ],
        ));
        out.push(v.circle(
            x,
            y,
            CLUB_HIGHTOP_R,
            attrs![fill = TABLE_TOP, stroke = BRASS, stroke_width = 1],
        ));
        reg.reg(lower, "club standing top", standing_box([x, y]));
        let r = CLUB_HIGHTOP_R + ga; // any side
        reg.target(
            lower,
            "club standing top",
            &[[x, y - r], [x, y + r], [x - r, y], [x + r, y]],
            Group::of(FN).with("x", x).with("y", y),
        );
    }

    // low black-leather banquettes, edge-lit white, with cocktail tables (the west one is the lounge alcove)
    for (run, tables) in CLUB_BANQUETTES.iter().zip(CLUB_BANQUETTE_TABLES.iter()) {
        let [x0, y0, x1, y1, face] = *run;
        out.push(v.rect(
            x0,
            y0,
            x1,
            y1,
            attrs![fill = LEATHER, stroke = LEDGE_WOOD, stroke_width = lw],
        ));
        let fx = match Compass::from_yaw(face) {
            // the lit seat front
            Compass::W => [x0, y0, x0, y1],
            Compass::E => [x1, y0, x1, y1],
            Compass::N | Compass::S => panic!("KeyError: {face}"),
        };
        out.push(v.line4(&fx, attrs![stroke = EDGE, stroke_width = 1]));
        reg.reg(lower, "club banquette", [x0, y0, x1, y1]);
        for &[tx, ty] in tables {
            out.push(v.circle(
                tx,
                ty,
                CLUB_COCKTAIL_R,
                attrs![fill = TABLE_TOP, stroke = EDGE, stroke_width = 0.6],
            ));
            reg.reg(
                lower,
                "club cocktail table",
                [
                    tx - CLUB_COCKTAIL_R,
                    ty - CLUB_COCKTAIL_R,
                    tx + CLUB_COCKTAIL_R,
                    ty + CLUB_COCKTAIL_R,
                ],
            );
            let s = if face == FACE_E { Int(1) } else { Int(-1) }; // toward the room
            reg.target(
                lower,
                "club banquette",
                &[[tx + s * (CLUB_COCKTAIL_R + ga), ty]],
                Group::of(FN).with("x0", x0).with("y0", y0),
            );
        }
    }

    // sunken sofa lounge along the north glass, one riser down, open to the city
    out.push(v.rect4(
        &*CLUB_LOUNGE,
        attrs![fill = "#2f2a27", stroke = STOOL, stroke_width = 1],
    ));
    for g in *CLUB_SOFA_GROUPS {
        for [x0, y0, x1, y1, _face] in sofa_group(&g) {
            out.push(v.rect(
                x0,
                y0,
                x1,
                y1,
                attrs![fill = LEATHER, stroke = LEDGE_WOOD, stroke_width = lw],
            ));
            reg.reg(lower, "club lounge sofa", [x0, y0, x1, y1]);
        }
        let [hx, hy] = *CLUB_COFFEE_HALF;
        out.push(v.rect(
            g[0] - hx,
            g[1] - hy,
            g[0] + hx,
            g[1] + hy,
            attrs![fill = LIGHT, opacity = "0.55", stroke = EDGE, stroke_width = 0.6],
        ));
        reg.reg(
            lower,
            "club lounge coffee table",
            [g[0] - hx, g[1] - hy, g[0] + hx, g[1] + hy],
        );
        // in through the U's open north side
        reg.target(
            lower,
            "club lounge sofa group",
            &[[g[0], g[1] + hy + ga]],
            Group::of(FN).with("g", g),
        );
    }
    let gap = (CLUB_SOFA_GROUPS[0][0] + CLUB_SOFA_GROUPS[1][0]) / 2;
    reg.target(
        lower,
        "club lounge (step opening)",
        &[[gap, CLUB_LOUNGE[1]]],
        Group::of(FN),
    );

    // VIP: rail tables with stools looking down at the pit, the host stand at the gap, the restroom door and the
    // champagne wall on the partition
    for (t, xs) in VIP_RAIL_TABLE.iter().zip(VIP_RAIL_STOOLS.iter()) {
        out.push(v.rect4(t, attrs![fill = TABLE_TOP, stroke = BRASS, stroke_width = 0.8]));
        for &x in xs {
            out.push(v.rect(
                x - STOOL_HALF,
                *VIP_RAIL_STOOL_Y - STOOL_HALF,
                x + STOOL_HALF,
                *VIP_RAIL_STOOL_Y + STOOL_HALF,
                attrs![fill = STOOL, stroke = INK, stroke_width = lw],
            ));
        }
        reg.reg(lower, "VIP rail table", *t);
        reg.reg(
            lower,
            "VIP rail stools",
            [
                xs[0] - STOOL_HALF,
                *VIP_RAIL_STOOL_Y - STOOL_HALF,
                xs[xs.len() - 1] + STOOL_HALF,
                *VIP_RAIL_STOOL_Y + STOOL_HALF,
            ],
        );
        reg.target(
            lower,
            "VIP rail stools",
            &[[(t[0] + t[2]) / 2, *VIP_RAIL_STOOL_Y - STOOL_HALF - ga]],
            Group::of(FN).with("t", *t),
        );
    }
    // the VIP dance inlay: lit tiles flush in the ledge, a dancer's spot on each; its dancers block the aisles' way,
    // so it registers as an item, reached from the aisle on either long side
    let [dx0, dy0, dx1, dy1] = *CLUB_VIP_DANCE;
    out.push(v.rect4(
        &*CLUB_VIP_DANCE,
        attrs![
            fill = "#dee4ec",
            opacity = "0.35",
            stroke = CLUB_INK,
            stroke_width = 0.8
        ],
    ));
    for i in py::range(Int(1), VIP_DANCE_TILES[0], Int(1)) {
        out.push(v.line(
            dx0 + i * VIP_DANCE_TILE,
            dy0,
            dx0 + i * VIP_DANCE_TILE,
            dy1,
            attrs![stroke = CLUB_INK, stroke_width = 0.4],
        ));
    }
    for j in py::range(Int(1), VIP_DANCE_TILES[1], Int(1)) {
        out.push(v.line(
            dx0,
            dy0 + j * VIP_DANCE_TILE,
            dx1,
            dy0 + j * VIP_DANCE_TILE,
            attrs![stroke = CLUB_INK, stroke_width = 0.4],
        ));
    }
    reg.reg(lower, "VIP dance inlay", *CLUB_VIP_DANCE);
    reg.target(
        lower,
        "VIP dance inlay",
        &[[(dx0 + dx1) / 2, dy1 + ga], [(dx0 + dx1) / 2, dy0 - ga]],
        Group::of(FN),
    );
    let hs = *VIP_HOST_STAND;
    out.push(v.rect4(&hs, attrs![fill = BRASS]));
    reg.reg(lower, "VIP host stand", hs);
    reg.target(
        lower,
        "VIP host stand (host)",
        &[[(hs[0] + hs[2]) / 2, hs[1] - ga]],
        Group::of(FN),
    );
    let pw = PARTITION_Y + PARTITION_T;
    out.push(v.rect(
        VIP_RESTROOM_DOOR[0],
        PARTITION_Y,
        VIP_RESTROOM_DOOR[1],
        pw,
        attrs![fill = LEAF],
    ));
    reg.target(
        lower,
        "VIP restroom door",
        &[[py::sum(*VIP_RESTROOM_DOOR) / 2, pw + ga]],
        Group::of(FN),
    );
    out.push(v.line(
        VIP_CHAMPAGNE_WALL[0],
        PARTITION_Y + 0.5,
        VIP_CHAMPAGNE_WALL[1],
        PARTITION_Y + 0.5,
        attrs![stroke = LIGHT, stroke_width = 2],
    ));
    reg.target(
        lower,
        "UMBRA hidden door (ECLIPSE side)",
        &[[py::sum(SPEAK_DOOR) / 2, pw + ga]],
        Group::of(FN),
    );

    // acoustic panels on the wall faces
    for [x0, y0, x1, y1, face] in *CLUB_ACOUSTIC_RUNS {
        let d = Float(0.5); // drawn depth only (wall-mounted, not registered)
        let r = if face == FACE_E {
            [x0, y0, x0 + d, y1]
        } else {
            [x0, y0, x1, y0 + d]
        };
        out.push(v.rect4(&r, attrs![fill = "#1a1817", stroke = LEAF, stroke_width = 0.4]));
    }

    // overhead (not registered; nothing hangs below CLUB_RIG_MIN_Z over a walkable floor): the corona flush
    // under the ceiling (dashed, as a ceiling feature) with its 8 lights, the halo's two rings with their heads,
    // strobes and cables, the line arrays, the VIP and bar speakers; on the DJ platform the LED wall, lasers and
    // haze machines
    out.push(halo_ring(
        v,
        &CORONA,
        &format!(
            "stroke=\"{EDGE}\" stroke-width=\"{}\" opacity=\"0.7\" stroke-dasharray=\"6 3\"",
            fixed(0.5 * v.sc, 2)
        ),
    ));
    for &d in CORONA_LIGHTS.iter() {
        let [x, y] = halo_point(&CORONA, d);
        out.push(v.circle(x, y, 0.4, attrs![fill = EDGE, opacity = "0.85"]));
    }
    for (o, heads, strobes, cables) in [
        (
            &*HALO_OUTER,
            HALO_OUTER_HEADS.as_slice(),
            HALO_OUTER_STROBES.as_slice(),
            HALO_OUTER_CABLES.as_slice(),
        ),
        (
            &*HALO_INNER,
            HALO_INNER_HEADS.as_slice(),
            HALO_INNER_STROBES.as_slice(),
            HALO_INNER_CABLES.as_slice(),
        ),
    ] {
        out.push(halo_ring(
            v,
            o,
            &format!(
                "stroke=\"{OVERHEAD}\" stroke-width=\"{}\" opacity=\"0.7\"",
                fixed(v.sc, 2)
            ),
        )); // drawn a stud wide
        for &d in heads {
            let [x, y] = halo_point(o, d);
            out.push(v.circle(x, y, 1, attrs![fill = VIOLET, stroke = INK, stroke_width = 0.5]));
        }
        for &d in strobes {
            let [x, y] = halo_point(o, d);
            out.push(v.rect(
                x - 0.7,
                y - 0.7,
                x + 0.7,
                y + 0.7,
                attrs![fill = EDGE, stroke = INK, stroke_width = 0.5],
            ));
        }
        for &d in cables {
            let [x, y] = halo_point(o, d);
            out.push(v.circle(x, y, 0.35, attrs![fill = EDGE]));
        }
    }
    for [x, y] in CLUB_ARRAYS.iter().chain(CLUB_VIP_SPEAKERS.iter()).copied() {
        out.push(v.rect(
            x - 1,
            y - 1,
            x + 1,
            y + 1,
            attrs![fill = BLACK, stroke = CLUB_INK, stroke_width = 0.6],
        ));
    }
    for [bx, by] in [*CLUB_BAR_SPEAKER, *CLUB_SW_SPEAKER, *CLUB_SW_CORNER_SPEAKER] {
        out.push(v.rect(
            bx,
            by - 1,
            bx + 1,
            by + 1,
            attrs![fill = BLACK, stroke = CLUB_INK, stroke_width = 0.6],
        ));
    }
    out.push(v.rect4(&*CLUB_LED_WALL, attrs![fill = EDGE, opacity = "0.85"]));
    for [x, y] in *CLUB_LASERS {
        out.push(v.circle(x, y, 0.8, attrs![fill = VIOLET]));
    }
    // brief 51's sets, a tick along each yaw
    for row in CLUB_LASERS_BOOTH.iter().chain(CLUB_LASERS_WALL.iter()) {
        let (x, y, yaw) = (row[0], row[1], row[3]);
        let t = py::radians(yaw);
        out.push(v.line(
            x,
            y,
            x + Int(2) * py::cos(t),
            y + Int(2) * py::sin(t),
            attrs![stroke = VIOLET, stroke_width = 0.4],
        ));
        out.push(v.circle(x, y, 0.8, attrs![fill = VIOLET]));
    }
    for [x, y] in CLUB_HAZE.iter().chain(CLUB_HAZE_FLOOR.iter()).copied() {
        out.push(v.circle(x, y, 0.7, attrs![fill = OVERHEAD]));
    }

    out.push(text!(
        v,
        (CLUB_LOUNGE[0] + CLUB_LOUNGE[2]) / 2,
        *CLUB_E - 2,
        &format!("sunken lounge −{}", general(*CLUB_LOUNGE_DROP)),
        size = 5.5,
        fill = CAPTION,
        spacing = 0.3,
        halo = false
    ));
    out.push(text!(
        v,
        (CLUB_TX[0] + CLUB_TX[1]) / 2,
        CLUB_TY[0] - 1.6,
        "halo overhead · 8 heads · 6 strobes",
        size = 5,
        fill = CAPTION,
        spacing = 0.2,
        halo = false
    ));
    out
}
