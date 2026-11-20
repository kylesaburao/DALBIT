//! The lower floor's HWA lounge, nooks and wraps (render_plan.py:3273 to 3451): the bar lounge's horseshoe booths, the
//! open-floor tables, the UMBRA door's nook, the column wraps (benches, ledges, corner tables, art, the tea alcove and
//! the art screen), the west nook at A2, A1's lounge pocket, and HWA's extras (lit cases, shelving, screens, planters,
//! sideboards, folding screens, the downlights, the coat racks, the ceiling services and the exit signs). Drawn,
//! registered and given walk targets.

use crate::attrs;
use crate::consts::{
    _CS, _TM, A1_LOUNGE_CHAIRS, A1_LOUNGE_LAMP, A1_LOUNGE_TABLE, AGING_CABINET, ART_SCREEN, BRASS, BYEONGPUNG,
    CLEAR_AISLE, CLUB_CHAIR_HALF, CLUB_CHAIR_OFF, CLUB_HIGHTOP_R, CLUB_TABLE_HALF, COL_A2, COL_ART_PANELS,
    COL_BENCH_ARCS, COL_BENCH_BACK, COL_CROSS_BENCHES, COL_CROSS_CORNERS, COL_CROSS_LEDGES, COL_LEDGE_ARCS, CROSS,
    DARK_STONE, EMBER, FACE_N, FACE_S, FAINT, FLOOR_CUSHION, GLASS, HWA_CEILING_SERVICES, HWA_DOWN_SEATING,
    HWA_DOWN_WALK, HWA_DUCT, HWA_EXIT_SIGNS, HWA_INLAY, HWA_LOUVRES, HWA_OPEN_TABLES, HWA_PIECE_GAP, HWA_PLANTER,
    HWA_PLANTERS, HWA_SCREENS, HWA_SHELVES, INK, KIMCHI_FRIDGE, LIGHT, LOUNGE_BOOTH_BACK, LOUNGE_BOOTH_OPEN,
    LOUNGE_BOOTH_SEATS, LOUNGE_BOOTH_TABLE_R, LOUNGE_BOOTH_WRAP, LOUNGE_GROUPS, LOWER_WALL, NOOK_BENCH, NOOK_DISPLAYS,
    NOOK_READING, NOOK_RUG, OAK, OAK_LT, PLANT, ROOM_COAT_RACK, ROOM_COAT_RACKS, ROOM_DOWNLIGHTS, ROOM_SIDEBOARDS,
    SOJU_FRIDGE, TEA_ALCOVE, TEA_CUSHIONS, TEA_SOBAN, WALNUT, WEST_NOOK_CHAIRS, WEST_NOOK_LEDGES, WEST_NOOK_PANEL,
    WEST_NOOK_SHELVES, WEST_NOOK_SIDE_R, WEST_NOOK_SIDES, WEST_NOOK_TABLES,
};
use crate::draw::eclipse::standing_box;
use crate::num::{Float, Int, Num};
use crate::py;
use crate::registry::{Compass, Group, Kind, Level, Registry, TableOpts, front_point};
use crate::sector::{Sector, lounge_booth, sector_outline};
use crate::svg::View;

/// The function the grouping data names as the caller of this module's targets.
const FN: &str = "lower_plan";
/// A rug's colour.
const RUG: &str = "#8a6a4a";
/// A low table's dark top.
const LOW_TABLE: &str = "#3d3a37";
/// An armchair's leather.
const ARMCHAIR: &str = "#8a5a3a";

/// `wrap_target` of `lower_plan`: a target half an aisle off the middle of a wrap's front, `off` from (x, y) along
/// `deg`.
fn wrap_target(reg: &mut Registry, name: &str, x: Num, y: Num, deg: Num, off: Num) {
    let a = py::radians(deg);
    reg.target(
        Level::Lower,
        name,
        &[[x + off * py::cos(a), y + off * py::sin(a)]],
        Group::of("wrap_target"),
    );
}

/// The first half of an outline (the outer arc, there only; a polygon would close it with a chord).
fn first_half(pts: &[[Num; 2]]) -> &[[Num; 2]] {
    &pts[..pts.len() / 2]
}

/// The bar lounge's horseshoe booths (a charcoal banquette, its back darker, its front piped in brass, round a round
/// low table, the seats marked; each registered as its real footprint with one target in its opening, at the table:
/// a guest steps straight in) and the open-floor grill tables.
fn bar_lounge(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let lower = Level::Lower;
    for ([tx, ty], od) in LOUNGE_GROUPS.iter().zip(LOUNGE_BOOTH_OPEN.iter()) {
        let (tx, ty, od) = (*tx, *ty, *od);
        let (bench, top) = lounge_booth(tx, ty, od);
        let [_, _, rf, rb, a0, a1] = bench;
        let back: Sector = [tx, ty, rb - LOUNGE_BOOTH_BACK, rb, a0, a1];
        out.push(v.poly(
            &sector_outline(&bench, Int(2)),
            attrs![fill = "#4a4743", stroke = INK, stroke_width = 0.6],
        ));
        out.push(v.poly(
            &sector_outline(&back, Int(2)),
            attrs![fill = "#2f2c2a", stroke = INK, stroke_width = 0.4],
        ));
        let front = sector_outline(&[tx, ty, rf, rf, a0, a1], Int(2)); // the piping: the seat front's arc, there and back
        out.push(v.poly(
            first_half(&front),
            attrs![fill = "none", stroke = BRASS, stroke_width = 0.8],
        ));
        for k in py::range(Int(1), LOUNGE_BOOTH_SEATS, Int(1)) {
            // the seams between the seats
            let a = py::radians(a0 + LOUNGE_BOOTH_WRAP * k / LOUNGE_BOOTH_SEATS);
            out.push(v.line(
                tx + rf * py::cos(a),
                ty + rf * py::sin(a),
                tx + (rb - LOUNGE_BOOTH_BACK) * py::cos(a),
                ty + (rb - LOUNGE_BOOTH_BACK) * py::sin(a),
                attrs![stroke = INK, stroke_width = 0.4],
            ));
        }
        out.push(v.circle(
            tx,
            ty,
            LOUNGE_BOOTH_TABLE_R,
            attrs![fill = LOW_TABLE, stroke = INK, stroke_width = 0.8],
        ));
        reg.reg_sector(lower, "bar lounge booth", bench);
        reg.reg_sector(lower, "bar lounge booth table", top);
        let d = LOUNGE_BOOTH_TABLE_R + CLEAR_AISLE / 2;
        reg.target(
            lower,
            "bar lounge booth (in its opening)",
            &[[tx + d * py::cos(py::radians(od)), ty + d * py::sin(py::radians(od))]],
            Group::of(FN),
        );
    }
    for [tx, ty] in HWA_OPEN_TABLES {
        // grill tables on the open floor
        let k = TableOpts {
            seats: Int(4),
            ..TableOpts::default()
        };
        out.extend(reg.table(v, lower, "HWA open-floor table", tx, ty, k));
    }
}

/// The UMBRA bookcase door's surroundings on the HWA side: rug, display framing it, reading nook, waiting bench.
fn nook(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let lower = Level::Lower;
    out.push(v.rect4(
        &*NOOK_RUG,
        attrs![fill = RUG, opacity = "0.35", stroke = BRASS, stroke_width = 0.5],
    ));
    for ((r, name), fill) in NOOK_DISPLAYS
        .iter()
        .zip(["nook glass case", "nook plant group"])
        .zip([GLASS, PLANT])
    {
        out.push(v.rect4(r, attrs![fill = fill, stroke = INK, stroke_width = 0.6]));
        reg.reg(lower, name, *r);
    }
    let [nx, ny_] = *NOOK_READING;
    let (co, ch) = (*CLUB_CHAIR_OFF, CLUB_CHAIR_HALF);
    for s_ in [-1, 1] {
        // the two armchairs, facing the side table
        out.push(v.rect(
            nx - ch,
            ny_ + s_ * co - ch,
            nx + ch,
            ny_ + s_ * co + ch,
            attrs![fill = WALNUT, stroke = INK, stroke_width = 0.6],
        ));
    }
    out.push(v.circle(
        nx,
        ny_,
        CLUB_TABLE_HALF,
        attrs![fill = LOW_TABLE, stroke = BRASS, stroke_width = 0.6],
    ));
    reg.reg(
        lower,
        "nook reading chairs",
        [nx - ch, ny_ - co - ch, nx + ch, ny_ + co + ch],
    );
    // beside the table, between them
    reg.target(
        lower,
        "nook reading chairs",
        &[[nx - ch - CLEAR_AISLE / 2, ny_]],
        Group::of(FN),
    );
    out.push(v.rect4(&*NOOK_BENCH, attrs![fill = WALNUT, stroke = INK, stroke_width = 0.6]));
    reg.reg(lower, "nook bench", *NOOK_BENCH);
    reg.target(
        lower,
        "nook bench",
        &[[NOOK_BENCH[0] - CLEAR_AISLE / 2, (NOOK_BENCH[1] + NOOK_BENCH[3]) / 2]],
        Group::of(FN),
    );
}

/// Brief 21: the column wraps (benches walnut with a brass front, their back pads charcoal; ledges brass), each
/// registered solid on its column with a target half an aisle off the middle of its front; the art panels (brass
/// ticks on the column faces, overhead: not registered); the tea alcove (raised, its sobans and cushions blocking, a
/// target between the sobans and one before each); the art screen (registered, no target).
fn wraps(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let lower = Level::Lower;
    for sec in *COL_BENCH_ARCS {
        let [cx_, cy_, r0, r1, a0, a1] = sec;
        out.push(v.poly(
            &sector_outline(&sec, Int(2)),
            attrs![fill = WALNUT, stroke = INK, stroke_width = 0.5],
        ));
        out.push(v.poly(
            &sector_outline(&[cx_, cy_, r0, r0 + COL_BENCH_BACK, a0, a1], Int(2)),
            attrs![fill = LOW_TABLE, stroke = "none"],
        ));
        let front = sector_outline(&[cx_, cy_, r1, r1, a0, a1], Int(2));
        let front = first_half(&front); // the outer arc (a polygon would close it with a chord)
        for k in 0..front.len() - 1 {
            out.push(v.line(
                front[k][0],
                front[k][1],
                front[k + 1][0],
                front[k + 1][1],
                attrs![stroke = BRASS, stroke_width = 0.8],
            ));
        }
        reg.reg_sector_kind(lower, "column wrap bench", sec, Kind::Solid);
        wrap_target(reg, "column wrap bench", cx_, cy_, (a0 + a1) / 2, r1 + CLEAR_AISLE / 2);
    }
    for sec in *COL_LEDGE_ARCS {
        let [cx_, cy_, _r0, r1, a0, a1] = sec;
        out.push(v.poly(
            &sector_outline(&sec, Int(2)),
            attrs![fill = BRASS, opacity = "0.75", stroke = INK, stroke_width = 0.4],
        ));
        reg.reg_sector_kind(lower, "column wrap ledge", sec, Kind::Solid);
        wrap_target(reg, "column wrap ledge", cx_, cy_, (a0 + a1) / 2, r1 + CLEAR_AISLE / 2);
    }
    for &[x0, y0, x1, y1, f] in COL_CROSS_BENCHES.iter() {
        out.push(v.rect(x0, y0, x1, y1, attrs![fill = WALNUT, stroke = INK, stroke_width = 0.5]));
        reg.reg_kind(lower, "column wrap bench", [x0, y0, x1, y1], Kind::Solid);
        let front = if f == 90 {
            [x0, y1, x1, y1]
        } else if f == 270 {
            [x0, y0, x1, y0]
        } else if f == 0 {
            [x1, y0, x1, y1]
        } else if f == 180 {
            [x0, y0, x0, y1]
        } else {
            panic!("KeyError: {f}")
        };
        out.push(v.line4(&front, attrs![stroke = BRASS, stroke_width = 0.8]));
    }
    for r in COL_CROSS_CORNERS.iter() {
        // an inside corner is narrower than an aisle between its two legs: its target is at its mouth, the cross's
        // square's corner
        out.push(v.rect4(r, attrs![fill = WALNUT, stroke = BRASS, stroke_width = 0.5]));
        reg.reg_kind(lower, "column wrap corner table", *r, Kind::Solid);
        let (sx, sy) = (
            py::copysign(Int(1), r[0] - CROSS[0]),
            py::copysign(Int(1), r[1] - CROSS[1]),
        );
        reg.target(
            lower,
            "column wrap bench (an inside corner's mouth)",
            &[[CROSS[0] + sx * *_CS, CROSS[1] + sy * *_CS]],
            Group::of(FN),
        );
    }
    for [x0, y0, x1, y1, f] in *COL_CROSS_LEDGES {
        out.push(v.rect(
            x0,
            y0,
            x1,
            y1,
            attrs![fill = BRASS, opacity = "0.75", stroke = INK, stroke_width = 0.4],
        ));
        reg.reg_kind(lower, "column wrap ledge", [x0, y0, x1, y1], Kind::Solid);
        wrap_target(
            reg,
            "column wrap ledge",
            (x0 + x1) / 2,
            (y0 + y1) / 2,
            f,
            (y1 - y0) / 2 + CLEAR_AISLE / 2,
        );
    }
    for &[x, y, f] in COL_ART_PANELS.iter() {
        let a = py::radians(f);
        out.push(v.line(
            x - 1.5 * py::sin(a),
            y + 1.5 * py::cos(a),
            x + 1.5 * py::sin(a),
            y - 1.5 * py::cos(a),
            attrs![stroke = BRASS, stroke_width = 2.2],
        ));
    }
    out.push(v.rect4(
        &*TEA_ALCOVE,
        attrs![fill = OAK, fill_opacity = "0.55", stroke = WALNUT, stroke_width = 1.2],
    ));
    reg.reg_kind(lower, "tea alcove", *TEA_ALCOVE, Kind::Raised);
    let fh = FLOOR_CUSHION / 2;
    for &[x, y, _f] in TEA_CUSHIONS.iter() {
        // each cushion with its target behind it, on the platform
        out.push(v.rect(
            x - fh,
            y - fh,
            x + fh,
            y + fh,
            attrs![fill = OAK_LT, stroke = INK, stroke_width = 0.6],
        ));
        reg.target(
            lower,
            "tea cushion",
            &[[x + py::copysign(fh + CLEAR_AISLE / 2, x - _TM[0]), y]],
            Group::of(FN),
        );
    }
    out.push(v.rect4(&*TEA_SOBAN, attrs![fill = WALNUT, stroke = INK, stroke_width = 0.8]));
    let xs: Vec<Num> = TEA_CUSHIONS.iter().map(|c| c[0]).collect();
    let (lo, hi) = (
        py::min_from(xs[0], xs[1..].iter().copied()),
        py::max_from(xs[0], xs[1..].iter().copied()),
    );
    reg.reg(
        lower,
        "tea soban + floor cushions",
        [lo - fh, TEA_SOBAN[1], hi + fh, TEA_SOBAN[3]],
    );
    out.push(v.rect4(
        &*ART_SCREEN,
        attrs![
            fill = OAK_LT,
            stroke = INK,
            stroke_width = 0.6,
            stroke_dasharray = "2 1"
        ],
    ));
    reg.reg(lower, "art screen", *ART_SCREEN);
}

/// The west nook at A2: ledges (solid, with targets, in wraps_report), the high-top (its top, as ECLIPSE's standing
/// tops, with a target at it), the reading chair and its side table (one footprint, a target before the chair), the
/// library shelving (targets off their faces), the panel (overhead); and A1's lounge pocket: each chair with a target
/// on its open (west) side, the round low table, the lamp.
fn west_nook(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let lower = Level::Lower;
    for sec in *WEST_NOOK_LEDGES {
        let [cx_, cy_, _r0, r1, a0, a1] = sec;
        out.push(v.poly(
            &sector_outline(&sec, Int(2)),
            attrs![fill = BRASS, opacity = "0.75", stroke = INK, stroke_width = 0.4],
        ));
        reg.reg_sector_kind(lower, "column wrap ledge", sec, Kind::Solid);
        wrap_target(reg, "column wrap ledge", cx_, cy_, (a0 + a1) / 2, r1 + CLEAR_AISLE / 2);
    }
    for &[tx_, ty_] in WEST_NOOK_TABLES.iter() {
        out.push(v.circle(
            tx_,
            ty_,
            CLUB_HIGHTOP_R,
            attrs![fill = DARK_STONE, stroke = BRASS, stroke_width = 0.6],
        ));
        reg.reg(lower, "west nook high-top", standing_box([tx_, ty_]));
        // its standing room on A2's side, above the shelves' end
        let x = py::round_to(
            tx_ - py::copysign(CLUB_HIGHTOP_R + CLEAR_AISLE / 2 + HWA_PIECE_GAP, tx_ - COL_A2[0]),
            2,
        );
        reg.target(
            lower,
            "west nook high-top",
            &[[x, ty_ + CLEAR_AISLE / 2]],
            Group::of(FN),
        );
    }
    let ch = CLUB_CHAIR_HALF;
    for (&[hx, hy, _], &[sx_, sy_]) in WEST_NOOK_CHAIRS.iter().zip(WEST_NOOK_SIDES.iter()) {
        out.push(v.rect(
            hx - ch,
            hy - ch,
            hx + ch,
            hy + ch,
            attrs![fill = ARMCHAIR, stroke = INK, stroke_width = 0.6],
        ));
        out.push(v.circle(
            sx_,
            sy_,
            *WEST_NOOK_SIDE_R,
            attrs![fill = LOW_TABLE, stroke = BRASS, stroke_width = 0.6],
        ));
        reg.reg(lower, "west nook reading chair", [hx - ch, hy - ch, hx + ch, hy + ch]);
        reg.reg_sector(
            lower,
            "west nook side table",
            [sx_, sy_, Int(0), *WEST_NOOK_SIDE_R, Int(0), Int(360)],
        ); // round
        reg.target(
            lower,
            "west nook reading chair",
            &[[hx, hy - ch - CLEAR_AISLE / 2]],
            Group::of(FN),
        ); // before it
    }
    for [x0, y0, x1, y1, f] in *WEST_NOOK_SHELVES {
        out.push(v.rect(x0, y0, x1, y1, attrs![fill = OAK, stroke = WALNUT, stroke_width = 0.5]));
        reg.reg(lower, "west nook library shelving", [x0, y0, x1, y1]);
        let face = if f == 90 { Compass::N } else { Compass::S };
        reg.target(
            lower,
            "west nook library shelving",
            &[front_point(&[x0, y0, x1, y1], face, CLEAR_AISLE)],
            Group::of(FN),
        );
    }
    let [x, y, _f] = *WEST_NOOK_PANEL;
    out.push(v.line(x, y - 1.5, x, y + 1.5, attrs![stroke = BRASS, stroke_width = 2.2]));
    // A1's lounge pocket
    for [hx, hy, _] in *A1_LOUNGE_CHAIRS {
        out.push(v.rect(
            hx - ch,
            hy - ch,
            hx + ch,
            hy + ch,
            attrs![fill = ARMCHAIR, stroke = INK, stroke_width = 0.6],
        ));
        reg.reg(lower, "A1 lounge chair", [hx - ch, hy - ch, hx + ch, hy + ch]);
        reg.target(
            lower,
            "A1 lounge chair",
            &[[hx - ch - CLEAR_AISLE / 2, hy]],
            Group::of(FN),
        );
    }
    let [tx_, ty_] = *A1_LOUNGE_TABLE;
    out.push(v.circle(
        tx_,
        ty_,
        CLUB_TABLE_HALF,
        attrs![fill = WALNUT, stroke = BRASS, stroke_width = 0.6],
    ));
    reg.reg_sector(
        lower,
        "A1 lounge low table",
        [tx_, ty_, Int(0), CLUB_TABLE_HALF, Int(0), Int(360)],
    );
    out.push(v.rect4(&*A1_LOUNGE_LAMP, attrs![fill = BRASS, stroke = INK, stroke_width = 0.4]));
    reg.reg(lower, "A1 lounge floor lamp", *A1_LOUNGE_LAMP);
}

/// A downlight: a faint halo and a small brass-ringed lamp.
fn downlight(v: &View, out: &mut Vec<String>, x: Num, y: Num) {
    out.push(v.circle(x, y, 1.6, attrs![fill = LIGHT, opacity = "0.35"]));
    out.push(v.circle(x, y, 0.6, attrs![fill = LIGHT, stroke = BRASS, stroke_width = 0.4]));
}

/// HWA extras: lit cases, shelving, screens, planters, sideboards and folding screens (registered; each display
/// piece and sideboard with a target off its open face); the stair-foot inlay and the trench duct (not registered),
/// the downlights, the coat racks, the ceiling services and the exit signs.
fn extras(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let lower = Level::Lower;
    for (r, name, face, fill) in [
        (*AGING_CABINET, "aging cabinet", Compass::S, EMBER),
        (*SOJU_FRIDGE, "soju fridge", Compass::S, GLASS),
        (*KIMCHI_FRIDGE, "kimchi fridge", Compass::W, GLASS),
    ] {
        out.push(v.rect4(
            &r,
            attrs![fill = fill, opacity = "0.75", stroke = BRASS, stroke_width = 0.6],
        ));
        reg.reg(lower, name, r);
        reg.target(lower, name, &[front_point(&r, face, CLEAR_AISLE)], Group::of(FN));
    }
    for (r, face) in HWA_SHELVES.iter().zip([Compass::N, Compass::S, Compass::E]) {
        out.push(v.rect4(r, attrs![fill = OAK, stroke = WALNUT, stroke_width = 0.5]));
        reg.reg(lower, "HWA shelving", *r);
        reg.target(
            lower,
            "HWA shelving",
            &[front_point(r, face, CLEAR_AISLE)],
            Group::of(FN),
        );
    }
    for r in HWA_SCREENS.iter() {
        out.push(v.rect4(
            r,
            attrs![
                fill = WALNUT,
                stroke = OAK,
                stroke_width = 0.4,
                stroke_dasharray = "1.5 1"
            ],
        ));
        reg.reg(lower, "HWA screen", *r);
    }
    for [x, y] in *HWA_PLANTERS {
        let h = HWA_PLANTER / 2;
        out.push(v.rect(
            x - h,
            y - h,
            x + h,
            y + h,
            attrs![fill = WALNUT, stroke = INK, stroke_width = 0.4],
        ));
        out.push(v.circle(x, y, HWA_PLANTER * 0.8, attrs![fill = PLANT, opacity = "0.55"]));
        reg.reg(lower, "HWA planter", [x - h, y - h, x + h, y + h]);
    }
    for r in ROOM_SIDEBOARDS.iter() {
        // on a north room's back wall (facing south) or a west room's (east)
        out.push(v.rect4(r, attrs![fill = WALNUT, stroke = BRASS, stroke_width = 0.5]));
        reg.reg(lower, "room sideboard", *r);
        let face = if r[0] > LOWER_WALL[1] { Compass::S } else { Compass::E };
        reg.target(
            lower,
            "room sideboard",
            &[front_point(r, face, CLEAR_AISLE)],
            Group::of(FN),
        );
    }
    for r in BYEONGPUNG.iter() {
        out.push(v.rect4(
            r,
            attrs![
                fill = OAK_LT,
                stroke = WALNUT,
                stroke_width = 0.5,
                stroke_dasharray = "2 1"
            ],
        ));
        reg.reg(lower, "byeongpung", *r);
    }
    out.push(v.rect4(
        &*HWA_INLAY,
        attrs![fill = BRASS, fill_opacity = "0.15", stroke = BRASS, stroke_width = 0.8],
    ));
    out.push(v.rect4(
        &*HWA_DUCT,
        attrs![
            fill = "none",
            stroke = FAINT,
            stroke_width = 0.8,
            stroke_dasharray = "3 2"
        ],
    ));
    for r in HWA_LOUVRES.iter() {
        out.push(v.rect4(r, attrs![fill = FAINT, opacity = "0.35"]));
    }
    for &[x, y] in HWA_DOWN_SEATING.iter().chain(HWA_DOWN_WALK.iter()) {
        // hidden ceiling downlights (not registered: overhead)
        downlight(v, out, x, y);
    }
    for &[x, y] in ROOM_DOWNLIGHTS.iter() {
        // one per private room, drawn as the HWA downlights
        downlight(v, out, x, y);
    }
    for r in ROOM_COAT_RACKS.iter() {
        // inside each room's screen, by its walk-in gap
        out.push(v.rect4(r, attrs![fill = WALNUT, stroke = BRASS, stroke_width = 0.5]));
        out.push(v.circle(
            (r[0] + r[2]) / 2,
            (r[1] + r[3]) / 2,
            ROOM_COAT_RACK / 4,
            attrs![fill = BRASS],
        ));
        reg.reg(lower, "room coat rack", *r);
    }
    for &[x, y] in HWA_CEILING_SERVICES.iter() {
        // sprinklers, detectors, speakers, diffusers (overhead)
        out.push(v.circle(x, y, 0.5, attrs![fill = "none", stroke = FAINT, stroke_width = 0.4]));
    }
    for [x, y, face] in *HWA_EXIT_SIGNS {
        // hung from the ceiling at the ways out (overhead)
        let h = Float(1.5);
        let (w, d) = if face == FACE_N || face == FACE_S {
            (h, Float(0.4))
        } else {
            (Float(0.4), h)
        };
        out.push(v.rect(
            x - w,
            y - d,
            x + w,
            y + d,
            attrs![fill = "#3a9a5a", stroke = INK, stroke_width = 0.4],
        ));
    }
}

/// The bar lounge, nooks, wraps and HWA extras, in the Python's order.
pub fn lounge_and_extras(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    bar_lounge(reg, v, out);
    nook(reg, v, out);
    wraps(reg, v, out);
    west_nook(reg, v, out);
    extras(reg, v, out);
}
