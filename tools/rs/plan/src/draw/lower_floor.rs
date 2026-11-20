//! The lower floor plan as `lower_plan` draws it before the restroom wrapper (render_plan.py:2930, the "02 lower
//! floor" sheet): the slab and walls, the façade glass, the night club (vestibule, sunken dance pit, DJ platform,
//! service bar, VIP ledge and booths, then `eclipse_fitout`), the speakeasy, the HWA rooms and counters, the stair and
//! core, the staff route, the columns, the labels and the section mark. Everything it draws it registers.

use crate::consts::{
    AXIS_X, BAR_DOOR, BAR_GLASS, BAR_STOOL_SET, BLACK, BOOTH, BRASS, CLEAR_AISLE, CLEAR_PRIMARY, CLUB, CLUB_AXIS_Y,
    CLUB_DOOR, CLUB_INK, COAT_CHECK, DANCE, DANCE_STEP, DJ_CLUB, DJ_CLUB_SPEAKERS, DJ_PLATFORM, EMBER, FLIGHT_W, GLASS,
    GLASS_IN, INK, INT_WALL, INT_X, LANDING_Y, LIGHT, LOBBY, LOWER_WALL, PARTITION_T, PARTITION_Y, PIT_DEPTH, PLATE,
    POCHE, SECURITY_PODIUM, SERVICE_BACK, SERVICE_BAR, SERVICE_BAR_PICKUP, SERVICE_STOOLS, SHAFT, SPEAK_DOOR,
    SPEAKEASY, STAFF_ROUTE, STOOL_HALF, TINTED_GLASS, UMBRA_DOOR, UMBRA_SPINE, VESTIBULE, VESTIBULE_WALL, VIP_BOOTH_X,
    VIP_BOOTH_Y, VIP_LEDGE, VIP_RISE, VOID, WALK_UNDER_LANE, WALNUT, pit_rail_segments,
};
use crate::draw::eclipse::eclipse_fitout;
use crate::draw::furniture::{columns, reg_core};
use crate::draw::hwa_lounge::lounge_and_extras;
use crate::draw::hwa_rooms::rooms_and_counters;
use crate::draw::shell::{core, facade_fins, stair_plan};
use crate::draw::umbra::{Booth, u_booth, umbra_section};
use crate::num::{Int, Num};
use crate::py;
use crate::pyfmt::fixed;
use crate::registry::{Group, Kind, Level, Registry};
use crate::svg::View;
use crate::{attrs, text};

/// The function the grouping data names as the caller of this module's targets.
const FN: &str = "lower_plan";
/// A door leaf's colour.
const LEAF: &str = "#57504a";
/// A club table's dark top.
const TABLE_TOP: &str = "#2a2624";
/// A club ledge or banquette edge.
const EDGE_BROWN: &str = "#6b5a48";
/// A bar stool's seat.
const STOOL: &str = "#8a7560";
/// A dim club caption's colour.
const CAPTION: &str = "#b9a98f";

/// The slab, the walls, the doors and the façade glass.
fn shell(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let lower = Level::Lower;
    out.push(v.rect(
        0,
        0,
        PLATE,
        PLATE,
        attrs![fill = "#d9d1c4", stroke = POCHE, stroke_width = 2],
    ));
    let [wo, wi] = LOWER_WALL;
    out.push(v.rect(wi, wi, INT_X, PLATE - wi, attrs![fill = "#cbc1b2"]));
    out.push(v.rect(INT_X, PARTITION_Y, PLATE - wi, PLATE - wi, attrs![fill = CLUB]));
    out.push(v.rect(INT_X, wi, PLATE - wi, PARTITION_Y, attrs![fill = SPEAKEASY]));
    // solid perimeter wall (no façade views); ECLIPSE sits behind a 2-stage door; UMBRA has its own hidden
    // door from the bar lounge and a second hidden door from ECLIPSE
    let [c0, c1] = *CLUB_DOOR;
    let [s0, s1] = SPEAK_DOOR;
    let [u0, u1] = UMBRA_DOOR;
    let (iw, pw) = (INT_X + INT_WALL, PARTITION_Y + PARTITION_T);
    // east of INT_X the lower facade has no solid wall (ECLIPSE north and east, UMBRA east and south): black-tinted
    // facade glass instead
    let perimeter = [
        [wo, wo, wi, PLATE - wo],
        [wo, PLATE - wi, INT_X, PLATE - wo],
        [wo, wo, INT_X, wi],
    ];
    let walls = [
        [INT_X, wo, iw, u0],
        [INT_X, u1, iw, c0],
        [INT_X, c1, iw, PLATE - wo],
        [INT_X, PARTITION_Y, s0, pw],
        [s1, PARTITION_Y, PLATE - wo, pw],
    ];
    for r in perimeter.iter().chain(walls.iter()) {
        out.push(v.rect4(r, attrs![fill = POCHE]));
    }
    out.push(v.rect(INT_X, c0, iw, c1, attrs![fill = LEAF])); // outer flush door
    out.push(v.rect(s0, PARTITION_Y, s1, pw, attrs![fill = WALNUT])); // hidden door ECLIPSE -> UMBRA
    out.push(v.rect(INT_X, u0, iw, u1, attrs![fill = WALNUT])); // hidden door bar lounge -> UMBRA
    for r in perimeter {
        reg.reg_kind(lower, "perimeter wall", r, Kind::Solid);
    }
    let edge = |c: Num| if c < PLATE / 2 { Int(0) } else { PLATE };
    for r in *TINTED_GLASS {
        out.push(v.line4(&r, attrs![stroke = BLACK, stroke_width = 2.4]));
        let [x0, y0, x1, y1] = r; // the glass line closes the floor to the plate edge beyond it
        if y0 == y1 {
            reg.reg_kind(
                lower,
                "tinted facade glass",
                [x0, py::min(y0, edge(y0)), x1, py::max(y0, edge(y0))],
                Kind::Solid,
            );
        } else {
            reg.reg_kind(
                lower,
                "tinted facade glass",
                [py::min(x0, edge(x0)), y0, py::max(x0, edge(x0)), y1],
                Kind::Solid,
            );
        }
    }
    reg.wall_with_openings(lower, [INT_X, wo, iw, PLATE - wo], &[UMBRA_DOOR, *CLUB_DOOR], false);
    reg.wall_with_openings(lower, [INT_X, PARTITION_Y, PLATE - wo, pw], &[SPEAK_DOOR], true);
    reg_core(reg, lower);
    reg.target_w(
        lower,
        "lower lift lobby",
        &[[*AXIS_X, (LOBBY[1] + LOBBY[3]) / 2]],
        CLEAR_PRIMARY,
        Group::of(FN),
    );
    reg.reg_kind(lower, "light shaft", SHAFT, Kind::Solid);
    reg.reg_kind(
        lower,
        "east flight",
        [FLIGHT_W[1][0], LANDING_Y, FLIGHT_W[1][1], VOID[3]],
        Kind::Solid,
    );
    let g = GLASS_IN;
    out.extend(facade_fins(v, g, g, g, PLATE - g, (-1, 0)));
    out.extend(facade_fins(v, g, PLATE - g, PLATE - g, PLATE - g, (0, 1)));
    out.extend(facade_fins(v, g, g, PLATE - g, g, (0, -1)));
    out.extend(facade_fins(v, PLATE - g, g, PLATE - g, PLATE - g, (1, 0)));
}

/// The night club (top two thirds): vestibule on the entry axis, stepped dance floor and DJ at the façade wall, bar
/// to the north, raised VIP behind a low wall to the south.
fn club(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let lower = Level::Lower;
    let [c0, c1] = *CLUB_DOOR;
    let [vx0, vy0, vx1, vy1] = *VESTIBULE;
    out.push(v.rect(vx0, vy0, vx1, vy1, attrs![fill = TABLE_TOP]));
    let vt = VESTIBULE_WALL;
    for r in [
        [vx0, vy1 - vt, vx1, vy1],
        [vx0, vy0, vx1, vy0 + vt],
        [vx1 - vt, vy0, vx1, c0],
        [vx1 - vt, c1, vx1, vy1],
    ] {
        out.push(v.rect4(&r, attrs![fill = POCHE]));
        reg.reg_kind(lower, "vestibule wall", r, Kind::Solid);
    }
    out.push(v.rect4(&*COAT_CHECK, attrs![fill = WALNUT])); // coat check
    out.push(v.rect4(&*SECURITY_PODIUM, attrs![fill = BRASS])); // security podium
    for y in [c0, c1] {
        out.push(v.line(
            vx1,
            y,
            vx1 + 4,
            CLUB_AXIS_Y,
            attrs![stroke = CLUB_INK, stroke_width = 1],
        )); // inner door
    }
    reg.reg(lower, "coat check", *COAT_CHECK);
    reg.target_w(
        lower,
        "club flush door (outside)",
        &[[INT_X - 6, CLUB_AXIS_Y]],
        CLEAR_PRIMARY,
        Group::of(FN),
    );
    reg.target(
        lower,
        "club vestibule",
        &[[(vx0 + vx1) / 2, CLUB_AXIS_Y]],
        Group::of(FN),
    );

    // sunken dance pit: rim, two steps down, polished black floor; rail on the rim, open toward the entry and the DJ
    let [px0, py0, px1, py1] = DANCE;
    let st = DANCE_STEP;
    out.push(v.rect(
        px0,
        py0,
        px1,
        py1,
        attrs![fill = "#3a3430", stroke = STOOL, stroke_width = 1.2],
    ));
    out.push(v.rect(
        px0 + st,
        py0 + st,
        px1 - st,
        py1 - st,
        attrs![fill = "#2f2a27", stroke = EDGE_BROWN, stroke_width = 0.8],
    ));
    out.push(v.rect(
        px0 + 2 * st,
        py0 + 2 * st,
        px1 - 2 * st,
        py1 - 2 * st,
        attrs![fill = "#4a4038", stroke = EDGE_BROWN, stroke_width = 1],
    ));
    let cx_mid = (px0 + px1) / 2;
    for seg in pit_rail_segments() {
        out.push(v.line4(&seg, attrs![stroke = CLUB_INK, stroke_width = 1.2, opacity = "0.7"]));
    }
    let arrow = format!("stroke=\"{CLUB_INK}\" stroke-width=\"1.2\" marker-end=\"url(#arr)\" opacity=\"0.8\"");
    for ([x0, y0], [x1, y1]) in [
        ([px0 - 0.5, CLUB_AXIS_Y], [px0 + 2 * st + 1, CLUB_AXIS_Y]),
        ([cx_mid, py1 + 0.5], [cx_mid, py1 - 2 * st - 1]),
        ([cx_mid, py0 - 0.5], [cx_mid, py0 + 2 * st + 1]),
    ] {
        out.push(v.path([x0, y0], [x1, y1], &arrow));
    }
    reg.target(lower, "dance floor", &[[(px0 + px1) / 2, CLUB_AXIS_Y]], Group::of(FN));
    reg.target(
        lower,
        "club DJ (front)",
        &[[(px1 + DJ_CLUB[0]) / 2, CLUB_AXIS_Y]],
        Group::of(FN),
    );

    // DJ platform against the façade wall: console in front, DJ behind it, speakers closing both sides
    let [jx0, jy0, jx1, jy1] = DJ_CLUB;
    out.push(v.rect4(
        &*DJ_PLATFORM,
        attrs![fill = TABLE_TOP, stroke = EDGE_BROWN, stroke_width = 0.8],
    ));
    out.push(v.rect4(&DJ_CLUB, attrs![fill = POCHE, stroke = INK, stroke_width = 1]));
    out.push(v.line(
        jx0 - 0.4,
        jy0,
        jx0 - 0.4,
        jy1,
        attrs![stroke = BRASS, stroke_width = 1.6],
    ));
    out.push(v.circle((jx1 + DJ_PLATFORM[2]) / 2, CLUB_AXIS_Y, 1.2, attrs![fill = CLUB_INK]));
    for r in *DJ_CLUB_SPEAKERS {
        out.push(v.rect4(&r, attrs![fill = BLACK, stroke = EDGE_BROWN, stroke_width = 0.6]));
    }
    reg.reg(lower, "club DJ platform", *DJ_PLATFORM);

    // small service bar tucked against the west wall, north of the vestibule
    let (sb, sk) = (*SERVICE_BAR, *SERVICE_BACK);
    out.push(v.rect4(&sk, attrs![fill = LIGHT, opacity = "0.45"]));
    out.push(v.rect4(&sb, attrs![fill = WALNUT, stroke = INK, stroke_width = 1]));
    let stool_x = sb[2] + BAR_STOOL_SET;
    out.push(v.line(
        sb[2] + 0.4,
        sb[1],
        sb[2] + 0.4,
        sb[3],
        attrs![stroke = "#f4f6f8", stroke_width = 1.2],
    ));
    for &y in SERVICE_STOOLS.iter() {
        out.push(v.rect(
            stool_x - STOOL_HALF,
            y - STOOL_HALF,
            stool_x + STOOL_HALF,
            y + STOOL_HALF,
            attrs![fill = STOOL, stroke = INK, stroke_width = 0.6],
        ));
    }
    reg.reg(
        lower,
        "service bar + stools",
        [sb[0], sb[1], stool_x + STOOL_HALF, sb[3]],
    );
    reg.reg(lower, "service back-bar", sk);
    // stools' edge + half an aisle
    reg.target(
        lower,
        "service bar",
        &[[stool_x + STOOL_HALF + CLEAR_AISLE / 2, (sk[1] + sk[3]) / 2]],
        Group::of(FN),
    );
    reg.target(
        lower,
        "service bar (behind)",
        &[[(sk[2] + sb[0]) / 2, (sb[1] + sb[3]) / 2]],
        Group::of(FN),
    );
    reg.target(lower, "service bar pickup", &[*SERVICE_BAR_PICKUP], Group::of(FN));

    // raised VIP ledge to the south, rail overlooking the pit, two booths against the speakeasy wall
    out.push(v.rect4(&*VIP_LEDGE, attrs![fill = "#3f3530"]));
    for r in crate::consts::vip_rails() {
        out.push(v.rect4(&r, attrs![fill = STOOL]));
        reg.reg_kind(lower, "VIP rail", r, Kind::Solid);
    }
    for x0 in *VIP_BOOTH_X {
        let booth = Booth {
            at: [x0, *VIP_BOOTH_Y],
            opens_north: true,
            name: "club VIP booth",
            round_table: false,
            fill: BLACK,
        };
        u_booth(reg, v, out, &booth);
        reg.target(
            lower,
            "club VIP booth",
            &[[x0 + BOOTH / 2, *VIP_BOOTH_Y + BOOTH + CLEAR_AISLE / 2]],
            Group::of(FN).with("x0", x0),
        );
    }
    out.extend(eclipse_fitout(reg, v));
}

/// render_plan.py:2930 `_lower_plan_orig` (the original `lower_plan`, which the 5c3 restroom wrapper calls): the lower floor's elements.
pub fn lower_plan(reg: &mut Registry, v: &View, sec_y: Num) -> Vec<String> {
    let lower = Level::Lower;
    let mut out = Vec::new();
    shell(reg, v, &mut out);
    club(reg, v, &mut out);
    umbra_section(reg, v, &mut out);
    rooms_and_counters(reg, v, &mut out);
    lounge_and_extras(reg, v, &mut out);

    out.extend(stair_plan(v, lower));
    out.extend(core(v, false, false));
    // staff route: service lift (north door) -> west lane -> along the landing -> bar door
    let mut route: Vec<[Num; 2]> = STAFF_ROUTE.to_vec();
    route.push([py::sum(*BAR_DOOR) / 2, BAR_GLASS[3]]);
    let staff = route
        .iter()
        .map(|&[x, y]| format!("{},{}", fixed(v.x(x), 1), fixed(v.y(y), 1)))
        .collect::<Vec<_>>()
        .join(" L");
    out.push(format!(
        "<path d=\"M{staff}\" fill=\"none\" stroke=\"{EMBER}\" stroke-width=\"1.4\" stroke-dasharray=\"5 4\"/>"
    ));
    reg.target(
        lower,
        "staff route (west lane)",
        &[STAFF_ROUTE[STAFF_ROUTE.len() / 2]],
        Group::of(FN),
    );
    reg.target_w(
        lower,
        "walk-under lane (west flight)",
        &[WALK_UNDER_LANE[1]],
        CLEAR_PRIMARY,
        Group::of(FN),
    );
    out.extend(columns(v));

    out.push(text!(v, *AXIS_X, 34, "BAR", size = 11, weight = 700, spacing = 3));
    out.push(text!(
        v,
        *AXIS_X,
        30.5,
        "glass-enclosed",
        size = 7,
        fill = GLASS,
        weight = 700,
        spacing = 0.8
    ));
    out.push(text!(
        v,
        *AXIS_X,
        13.8,
        "back-lit back-bar",
        size = 7,
        fill = WALNUT,
        spacing = 0.5
    ));
    out.push(text!(
        v,
        84,
        194.5,
        "COMMUNAL GRILL COUNTER",
        size = 8.5,
        weight = 700,
        spacing = 1.5
    ));
    out.push(text!(
        v,
        74,
        230,
        "PRIVATE ROOMS · walnut · glowing sliding screens",
        size = 7.5,
        weight = 700,
        spacing = 0.8
    ));
    out.push(text!(v, 114, 96, "BAR LOUNGE", size = 8.5, weight = 700, spacing = 1.5));
    out.push(text!(
        v,
        40,
        128,
        "staff route",
        size = 7,
        fill = EMBER,
        rotate = -90,
        spacing = 0.5
    ));
    out.push(text!(
        v,
        *AXIS_X,
        (SHAFT[1] + SHAFT[3]) / 2,
        "LIGHT SHAFT BASE",
        size = 7,
        fill = "#7a4e12",
        weight = 700,
        spacing = 0.5,
        rotate = -90,
        halo = false
    ));
    out.push(text!(
        v,
        195,
        197,
        "ECLIPSE",
        size = 11,
        weight = 700,
        fill = CLUB_INK,
        spacing = 3,
        halo = false
    ));
    out.push(text!(
        v,
        195,
        192.5,
        "night club · top ⅔ · dimly lit",
        size = 7,
        fill = CAPTION,
        spacing = 0.4,
        halo = false
    ));
    out.push(text!(
        v,
        195,
        172,
        "DANCE FLOOR",
        size = 9,
        weight = 700,
        fill = CLUB_INK,
        spacing = 2,
        halo = false
    ));
    out.push(text!(
        v,
        195,
        167.5,
        "sunken · 2 steps down",
        size = 7,
        fill = "#e9dcc4",
        spacing = 0.4,
        halo = false
    ));
    out.push(text!(
        v,
        231.5,
        176,
        "DJ",
        size = 8,
        weight = 700,
        fill = CLUB_INK,
        spacing = 1.5,
        halo = false
    ));
    out.push(text!(
        v,
        INT_X + 21,
        209,
        "SERVICE BAR",
        size = 6.5,
        weight = 700,
        fill = CLUB_INK,
        spacing = 1,
        rotate = -90,
        halo = false
    ));
    out.push(text!(
        v,
        189,
        114,
        "VIP · raised ledge",
        size = 7,
        weight = 700,
        fill = CLUB_INK,
        spacing = 1,
        halo = false
    ));
    out.push(text!(
        v,
        156,
        CLUB_AXIS_Y,
        "ENTRY",
        size = 7,
        weight = 700,
        fill = CLUB_INK,
        spacing = 1.5,
        halo = false
    ));
    out.push(text!(
        v,
        156,
        CLUB_AXIS_Y + 11,
        "coat check",
        size = 6,
        fill = CAPTION,
        spacing = 0.3,
        halo = false
    ));
    out.push(text!(
        v,
        158,
        CLUB_AXIS_Y - 9.5,
        "security",
        size = 6,
        fill = CAPTION,
        spacing = 0.3,
        halo = false
    ));
    out.push(text!(
        v,
        INT_X - 3.5,
        CLUB_AXIS_Y,
        "FLUSH DOOR",
        size = 6.5,
        weight = 700,
        fill = INK,
        rotate = -90,
        spacing = 1,
        halo = false
    ));
    out.push(text!(
        v,
        195,
        163.5,
        &format!("−{} · two 1-stud risers", PIT_DEPTH),
        size = 6.5,
        fill = CAPTION,
        spacing = 0.3,
        halo = false
    ));
    out.push(text!(
        v,
        189,
        101,
        &format!("+{} · one 1-stud riser at the gap", VIP_RISE),
        size = 6,
        fill = CAPTION,
        spacing = 0.3,
        halo = false
    ));

    // section mark A-A
    out.push(v.line(
        -6,
        sec_y,
        PLATE + 4,
        sec_y,
        attrs![stroke = INK, stroke_width = 1.2, stroke_dasharray = "14 4 2 4"],
    ));
    for x in [Int(-6), PLATE + 4] {
        let rest = format!("stroke=\"{INK}\" stroke-width=\"1.6\" marker-end=\"url(#arr)\"");
        out.push(v.path([x, sec_y], [x, sec_y + 7], &rest));
        out.push(text!(v, x, sec_y - 4, "A", size = 11, weight = 800, halo = false));
    }
    let [s0, s1] = SPEAK_DOOR;
    out.push(text!(
        v,
        (s0 + s1) / 2,
        PARTITION_Y + 6,
        "hidden door",
        size = 6,
        weight = 700,
        fill = CLUB_INK,
        spacing = 0.5,
        halo = false
    ));
    out.push(text!(
        v,
        INT_X + 4.5,
        py::sum(UMBRA_DOOR) / 2,
        "hidden door",
        size = 6,
        weight = 700,
        fill = CLUB_INK,
        spacing = 0.5,
        rotate = -90,
        halo = false
    ));
    out.push(text!(
        v,
        UMBRA_SPINE[1] - CLEAR_PRIMARY / 2,
        70,
        "UMBRA",
        size = 10,
        weight = 700,
        fill = CLUB_INK,
        spacing = 3,
        halo = false
    ));
    out.push(text!(
        v,
        UMBRA_SPINE[1] - CLEAR_PRIMARY / 2,
        66.5,
        "speakeasy",
        size = 7,
        fill = CAPTION,
        spacing = 0.4,
        halo = false
    ));

    out
}
