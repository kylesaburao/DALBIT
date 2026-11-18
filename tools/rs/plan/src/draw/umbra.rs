//! UMBRA's drawing (render_plan.py:3057 to 3167, the speakeasy in `lower_plan`) and its footprint helpers (the club
//! clusters' boxes, the piano corner, the U-shaped booth): the bar, the clusters, the banquettes, the booths, the
//! plants, the library wall with its fireplace, the humidor, the piano, the gramophone, the card table, the fans, the
//! art and the hidden doors. Drawn, registered and given walk targets.

use crate::attrs;
use crate::consts::{
    BANQUETTE_REACH, BAR_STOOL_SET, BLACK, BOOTH, BOOTH_ARM, BOOTH_TABLE_HALF, BRASS, CHAIR_DEPTH, CHAIR_W,
    CLEAR_AISLE, CLEAR_PRIMARY, CLUB_CHAIR_GAP, CLUB_CHAIR_HALF, CLUB_CHAIR_OFF, CLUB_INK, CLUB_TABLE_HALF, Cluster,
    EMBER, FACE_N, FACE_W, GLASS, INK, INT_WALL, INT_X, LIGHT, OAK_LT, PARTITION_Y, SPEAK_DOOR, SPEAK_DOOR_LEAF,
    STONE_LO, STOOL_HALF, UMBRA_AISLE, UMBRA_ART, UMBRA_BACK, UMBRA_BANQUETTE_TABLES, UMBRA_BANQUETTES, UMBRA_BAR,
    UMBRA_BAR_PICKUP, UMBRA_BOOTH_X, UMBRA_BOOTH_Y, UMBRA_CARD_TABLE, UMBRA_CLUSTERS, UMBRA_DOOR, UMBRA_DOOR_LEAF,
    UMBRA_FAN_R, UMBRA_FANS, UMBRA_FIREPLACE, UMBRA_GRAMOPHONE, UMBRA_GRAMOPHONE_S, UMBRA_HUMIDOR, UMBRA_LAMP_S,
    UMBRA_LIBRARY, UMBRA_LIBRARY_D, UMBRA_PIANO, UMBRA_PIANO_L, UMBRA_PIANO_W, UMBRA_PLANTS, UMBRA_POT, UMBRA_STOOLS,
    WALNUT,
};
use crate::num::{Float, Int, Num};
use crate::py;
use crate::registry::{Compass, Group, Kind, Level, Registry, front_point};
use crate::svg::View;

/// The function the grouping data names as the caller of this module's targets.
const FN: &str = "lower_plan";
/// UMBRA's teal velvet.
const TEAL: &str = "#184e52";
/// A table's dark top.
const TABLE_TOP: &str = "#2a2624";
/// A bar stool's seat.
const STOOL: &str = "#8a7560";
/// A rug's colour.
const RUG: &str = "#8a6a4a";

/// A seat's box data: centre, facing angle, box half extents, turn, and half length and depth.
pub struct SeatBox {
    /// Seat centre x.
    pub px: Num,
    /// Seat centre y.
    pub py: Num,
    /// The angle from the table to the seat, radians.
    pub t: Num,
    /// The box's half extent along x.
    pub ex: Num,
    /// The box's half extent along y.
    pub ey: Num,
    /// The seat's own turn, radians.
    pub r: Num,
    /// Half the seat along the table's tangent.
    pub hl: Num,
    /// Half the seat toward the table.
    pub hd: Num,
}

/// render_plan.py:1429 `club_parts`: the axis-aligned bounding boxes of a cluster's table and each seat, as the
/// checks see them (a turned seat registers its box, which is larger than the seat), plus each seat's centre, facing
/// angle and box half.
#[must_use]
pub fn club_parts(cluster: &Cluster) -> (Vec<[Num; 4]>, Vec<SeatBox>) {
    let (cx, cy, yaw, seats) = cluster;
    let (th, ch) = (CLUB_TABLE_HALF, CLUB_CHAIR_HALF);
    let mut boxes = vec![[*cx - th, *cy - th, *cx + th, *cy + th]];
    let mut out = Vec::new();
    for &[a, d, n, tw] in seats {
        let t = py::radians(a + *yaw);
        let (px, py_) = (*cx + d * py::cos(t), *cy + d * py::sin(t));
        let r = py::radians(a + *yaw + tw);
        let (hl, hd) = (ch * n, ch); // half along the table's tangent, half toward it
        let ex = (hl * py::sin(r)).abs() + (hd * py::cos(r)).abs();
        let ey = (hl * py::cos(r)).abs() + (hd * py::sin(r)).abs();
        boxes.push([px - ex, py_ - ey, px + ex, py_ + ey]);
        out.push(SeatBox {
            px,
            py: py_,
            t: Float(t),
            ex,
            ey,
            r: Float(r),
            hl,
            hd,
        });
    }
    (boxes, out)
}

/// render_plan.py:1479 `umbra_piano_parts`: the piano corner's footprints (x0, y0, x1, y1) from (x, y, yaw), keyboard
/// north or south: the case; the bench at the keyboard, as wide and deep as a chair; the floor lamp beside the bench
/// on the case's west edge; the rug under them, a chair's depth past the bench (walkable).
#[must_use]
pub fn umbra_piano_parts(p: &[Num; 3]) -> ([Num; 4], [Num; 4], [Num; 4], [Num; 4]) {
    let [cx, cy, yaw] = *p;
    let s = if yaw == FACE_N { Int(1) } else { Int(-1) };
    let case = [
        cx - UMBRA_PIANO_W / 2,
        cy - UMBRA_PIANO_L / 2,
        cx + UMBRA_PIANO_W / 2,
        cy + UMBRA_PIANO_L / 2,
    ];
    let k = cy + s * UMBRA_PIANO_L / 2; // the keyboard edge
    let bench = [
        cx - CHAIR_W / 2,
        py::min(k, k + s * CHAIR_DEPTH),
        cx + CHAIR_W / 2,
        py::max(k, k + s * CHAIR_DEPTH),
    ];
    let lamp = [
        case[0],
        py::min(k, k + s * UMBRA_LAMP_S),
        case[0] + UMBRA_LAMP_S,
        py::max(k, k + s * UMBRA_LAMP_S),
    ];
    let far = k + s * 2 * CHAIR_DEPTH;
    let rug = [
        case[0],
        py::min(cy - s * UMBRA_PIANO_L / 2, far),
        case[2],
        py::max(cy - s * UMBRA_PIANO_L / 2, far),
    ];
    (case, bench, lamp, rug)
}

/// A U-shaped booth of `lower_plan`'s `u_booth`: where it stands and how it is dressed.
pub struct Booth<'a> {
    /// The booth's west-south corner (x0, y0).
    pub at: [Num; 2],
    /// Whether the open side faces north.
    pub opens_north: bool,
    /// The registered footprint's name.
    pub name: &'a str,
    /// A round table (UMBRA's) rather than a square one.
    pub round_table: bool,
    /// The arms' fill.
    pub fill: &'a str,
}

/// `u_booth` of `lower_plan`: a U-shaped booth of three arms round a table, registered as its square.
pub fn u_booth(reg: &mut Registry, v: &View, out: &mut Vec<String>, booth: &Booth) {
    let Booth {
        at: [x0, y0],
        opens_north,
        name,
        round_table,
        fill,
    } = *booth;
    let (b, t) = (BOOTH, BOOTH_ARM);
    let yb = if opens_north { y0 } else { y0 + b - t };
    out.push(v.rect(x0, yb, x0 + b, yb + t, attrs![fill = fill]));
    out.push(v.rect(x0, y0, x0 + t, y0 + b, attrs![fill = fill]));
    out.push(v.rect(x0 + b - t, y0, x0 + b, y0 + b, attrs![fill = fill]));
    let tcx = x0 + b / 2;
    let tcy = if opens_north {
        (yb + t + y0 + b) / 2
    } else {
        (y0 + yb) / 2
    };
    let th = BOOTH_TABLE_HALF;
    if round_table {
        // UMBRA's tables are round (README section 8's exception)
        out.push(v.circle(
            tcx,
            tcy,
            th,
            attrs![fill = TABLE_TOP, stroke = BRASS, stroke_width = 0.8],
        ));
    } else {
        out.push(v.rect(
            tcx - th,
            tcy - th,
            tcx + th,
            tcy + th,
            attrs![fill = TABLE_TOP, stroke = "#6b5a48", stroke_width = 0.8],
        ));
    }
    reg.reg(Level::Lower, name, [x0, y0, x0 + b, y0 + b]);
}

/// `club` of `lower_plan`: a round club table (UMBRA only) at (tx, ty) with chairs at the offsets.
fn club(v: &View, out: &mut Vec<String>, at: [Num; 2], offs: &[[Num; 2]]) {
    let [tx, ty] = at;
    let ch = CLUB_CHAIR_HALF;
    for [dx, dy] in offs {
        out.push(v.rect(
            tx + *dx - ch,
            ty + *dy - ch,
            tx + *dx + ch,
            ty + *dy + ch,
            attrs![fill = TEAL, stroke = INK, stroke_width = 0.6],
        ));
    }
    out.push(v.circle(
        tx,
        ty,
        CLUB_TABLE_HALF,
        attrs![fill = TABLE_TOP, stroke = BRASS, stroke_width = 0.8],
    ));
}

/// The cluster seats' corners and targets.
fn clusters(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let (th, ua) = (CLUB_TABLE_HALF, UMBRA_AISLE);
    for (k, cl) in py::enumerate(UMBRA_CLUSTERS.iter()) {
        let (boxes, seats) = club_parts(cl);
        let (cx, cy) = (cl.0, cl.1);
        for s in seats {
            let (ux, uy, vx, vy) = (py::cos(s.r.f()), py::sin(s.r.f()), -py::sin(s.r.f()), py::cos(s.r.f()));
            let corners: Vec<[Num; 2]> = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
                .into_iter()
                .map(|(sx, sy): (i64, i64)| {
                    [
                        s.px + sx * s.hd * ux + sy * s.hl * vx,
                        s.py + sx * s.hd * uy + sy * s.hl * vy,
                    ]
                })
                .collect();
            out.push(v.poly(&corners, attrs![fill = TEAL, stroke = INK, stroke_width = 0.6]));
            let (c, sn) = (py::cos(s.t.f()), py::sin(s.t.f()));
            let mut reach = vec![[
                if c.abs() > 0.5 {
                    s.px + (s.ex + ua / 2) * py::copysign(Int(1), Float(c))
                } else {
                    s.px
                },
                if sn.abs() > 0.5 {
                    s.py + (s.ey + ua / 2) * py::copysign(Int(1), Float(sn))
                } else {
                    s.py
                },
            ]];
            reach.extend([
                [s.px + s.ex + ua / 2, s.py],
                [s.px - s.ex - ua / 2, s.py],
                [s.px, s.py + s.ey + ua / 2],
                [s.px, s.py - s.ey - ua / 2],
            ]);
            let group = Group::of(FN).with("k", k);
            reg.target_w(Level::Lower, "speakeasy cluster seat", &reach, ua, group);
        }
        out.push(v.circle(cx, cy, th, attrs![fill = TABLE_TOP, stroke = BRASS, stroke_width = 0.8]));
        for b in boxes {
            reg.reg(Level::Lower, "speakeasy cluster", b);
        }
    }
}

/// The bar side's banquettes and their tables.
fn banquettes(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let (th, ch, cg, ua, co) = (
        CLUB_TABLE_HALF,
        CLUB_CHAIR_HALF,
        CLUB_CHAIR_GAP,
        UMBRA_AISLE,
        *CLUB_CHAIR_OFF,
    );
    for (run, tables) in UMBRA_BANQUETTES.iter().zip(UMBRA_BANQUETTE_TABLES.iter()) {
        let [x0, y0, x1, y1, side] = *run;
        out.push(v.rect(x0, y0, x1, y1, attrs![fill = TEAL, stroke = INK, stroke_width = 0.6]));
        let front = if side == FACE_W { x0 } else { y0 }; // the bench's seat front
        for &t in tables {
            let tc = front - cg - th; // table centre, off the bench front
            let cc = tc - co; // the chair opposite
            let reach = cc - ch - ua / 2; // its back, plus half the aisle
            let group = Group::of(FN).with("x0", x0).with("y0", y0);
            if side == FACE_W {
                club(v, out, [tc, t], &[[-co, Int(0)]]);
                reg.target_w(Level::Lower, "speakeasy banquette", &[[reach, t]], ua, group);
            } else {
                club(v, out, [t, tc], &[[Int(0), -co]]);
                reg.target_w(Level::Lower, "speakeasy banquette", &[[t, reach]], ua, group);
            }
        }
        let far = front - *BANQUETTE_REACH;
        if side == FACE_W {
            reg.reg(Level::Lower, "speakeasy banquette", [far, y0, x1, y1]);
        } else {
            reg.reg(Level::Lower, "speakeasy banquette", [x0, far, x1, y1]);
        }
    }
}

/// UMBRA's extras: the library wall with its fireplace, the humidor, the piano corner, the gramophone, the card
/// table, the fans and the art (overhead and wall-hung).
fn extras(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let lower = Level::Lower;
    let (th, ua) = (CLUB_TABLE_HALF, UMBRA_AISLE);
    let lb = *UMBRA_LIBRARY;
    out.push(v.rect4(&lb, attrs![fill = WALNUT, stroke = BRASS, stroke_width = 0.5]));
    for y in py::range(py::ceil(lb[1]), py::floor(lb[3]), Int(2)) {
        // shelf bays, drawn only
        out.push(v.line(
            lb[0],
            y,
            lb[2],
            y,
            attrs![stroke = OAK_LT, stroke_width = 0.3, opacity = "0.6"],
        ));
    }
    reg.reg(lower, "UMBRA library", lb);
    reg.target(
        lower,
        "UMBRA library",
        &[front_point(
            &[lb[0], lb[1], lb[2], (lb[1] + lb[3]) / 2],
            Compass::E,
            CLEAR_AISLE,
        )],
        Group::of(FN),
    );
    let fp = *UMBRA_FIREPLACE;
    let on_west = fp[0] <= INT_X + INT_WALL; // set into the west wall's library, or on the partition
    out.push(v.rect4(&fp, attrs![fill = STONE_LO, stroke = BRASS, stroke_width = 0.6]));
    let firebox = if on_west {
        [fp[0], fp[1] + 1, fp[0] + UMBRA_LIBRARY_D, fp[3] - 1]
    } else {
        [fp[0] + 1, fp[3] - UMBRA_LIBRARY_D, fp[2] - 1, fp[3]]
    }; // the firebox in the surround (drawn only)
    out.push(v.rect4(&firebox, attrs![fill = BLACK]));
    out.push(v.rect(
        firebox[0] + 0.3,
        firebox[1] + 0.3,
        firebox[2] - 0.3,
        firebox[3] - 0.3,
        attrs![fill = EMBER],
    ));
    reg.reg(lower, "UMBRA fireplace", fp);
    let face = if on_west { Compass::E } else { Compass::S };
    reg.target(
        lower,
        "UMBRA fireplace",
        &[front_point(&fp, face, CLEAR_AISLE)],
        Group::of(FN),
    );
    out.push(v.rect4(
        &*UMBRA_HUMIDOR,
        attrs![fill = GLASS, opacity = "0.8", stroke = BRASS, stroke_width = 0.6],
    ));
    reg.reg(lower, "UMBRA humidor", *UMBRA_HUMIDOR);
    let face = if UMBRA_HUMIDOR[0] <= INT_X + INT_WALL {
        Compass::E
    } else {
        Compass::S
    };
    reg.target(
        lower,
        "UMBRA humidor",
        &[front_point(&UMBRA_HUMIDOR, face, CLEAR_AISLE)],
        Group::of(FN),
    );
    let (case, bench, lamp, rug) = umbra_piano_parts(&UMBRA_PIANO);
    out.push(v.rect4(
        &rug,
        attrs![fill = RUG, opacity = "0.35", stroke = BRASS, stroke_width = 0.5],
    ));
    out.push(v.rect4(&case, attrs![fill = BLACK, stroke = BRASS, stroke_width = 0.6]));
    out.push(v.rect4(&bench, attrs![fill = TEAL, stroke = INK, stroke_width = 0.5]));
    out.push(v.rect4(&lamp, attrs![fill = LIGHT, stroke = BRASS, stroke_width = 0.4]));
    for (r, name) in [
        (case, "UMBRA piano"),
        (bench, "UMBRA piano bench"),
        (lamp, "UMBRA piano lamp"),
    ] {
        reg.reg(lower, name, r);
    }
    let bench_face = if UMBRA_PIANO[2] == FACE_N {
        Compass::N
    } else {
        Compass::S
    };
    reg.target_w(
        lower,
        "UMBRA piano bench",
        &[front_point(&bench, bench_face, ua)],
        ua,
        Group::of(FN),
    );
    let gr = *UMBRA_GRAMOPHONE;
    out.push(v.rect4(&gr, attrs![fill = WALNUT, stroke = BRASS, stroke_width = 0.5]));
    out.push(v.circle(
        (gr[0] + gr[2]) / 2,
        (gr[1] + gr[3]) / 2,
        UMBRA_GRAMOPHONE_S / 3,
        attrs![fill = BRASS],
    ));
    reg.reg(lower, "UMBRA gramophone", gr);
    reg.target_w(
        lower,
        "UMBRA gramophone",
        &[front_point(&gr, Compass::W, ua)],
        ua,
        Group::of(FN),
    );
    out.push(v.rect(
        UMBRA_CARD_TABLE[0] - th,
        UMBRA_CARD_TABLE[1] - th,
        UMBRA_CARD_TABLE[0] + th,
        UMBRA_CARD_TABLE[1] + th,
        attrs![fill = TEAL, stroke = BRASS, stroke_width = 0.8],
    ));
    for &[x, y] in UMBRA_FANS.iter() {
        out.push(v.circle(
            x,
            y,
            UMBRA_FAN_R,
            attrs![
                fill = "none",
                stroke = CLUB_INK,
                stroke_width = 0.6,
                opacity = "0.6",
                stroke_dasharray = "2 1.5"
            ],
        ));
    }
    for r in *UMBRA_ART {
        out.push(v.line4(
            &r,
            attrs![stroke = BRASS, stroke_width = 1.6, stroke_dasharray = "2.5 1.2"],
        ));
    }
    // an aisle in from the partition, through a 6-wide door
    reg.target(
        lower,
        "UMBRA hidden door (speak door, inside)",
        &[[py::sum(SPEAK_DOOR) / 2, PARTITION_Y - CLEAR_AISLE]],
        Group::of(FN),
    );
    reg.target_w(
        lower,
        "UMBRA hidden door (outside)",
        &[[INT_X - 6, py::sum(UMBRA_DOOR) / 2]],
        CLEAR_PRIMARY,
        Group::of(FN),
    );
    // through a 6-wide door
    reg.target(
        lower,
        "UMBRA hidden door (inside)",
        &[[INT_X + 6, py::sum(UMBRA_DOOR) / 2]],
        Group::of(FN),
    );
    for r in [*UMBRA_DOOR_LEAF, *SPEAK_DOOR_LEAF] {
        // bookcase leaves parked open
        out.push(v.rect4(&r, attrs![fill = WALNUT, stroke = INK, stroke_width = 0.6]));
        reg.reg_kind(lower, "bookcase door (open)", r, Kind::Solid);
    }
}

/// The speakeasy (the bottom third of the lower floor): bar against the partition, armchairs, booths along the south
/// wall, then UMBRA's extras.
pub fn umbra_section(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let lower = Level::Lower;
    let (ub, uk) = (*UMBRA_BAR, *UMBRA_BACK);
    let stool_y = ub[1] - BAR_STOOL_SET;
    out.push(v.rect4(&uk, attrs![fill = LIGHT, opacity = "0.5"]));
    out.push(v.rect4(&ub, attrs![fill = WALNUT, stroke = INK, stroke_width = 1]));
    out.push(v.line(
        ub[0],
        ub[1] - 0.4,
        ub[2],
        ub[1] - 0.4,
        attrs![stroke = BRASS, stroke_width = 1.4],
    ));
    for &x in UMBRA_STOOLS.iter() {
        out.push(v.rect(
            x - STOOL_HALF,
            stool_y - STOOL_HALF,
            x + STOOL_HALF,
            stool_y + STOOL_HALF,
            attrs![fill = STOOL, stroke = INK, stroke_width = 0.6],
        ));
    }
    reg.reg(lower, "speakeasy bar", [ub[0], stool_y - STOOL_HALF, ub[2], ub[3]]);
    reg.reg(lower, "speakeasy back-bar", uk);
    reg.target(lower, "speakeasy bar", &[[(uk[0] + uk[2]) / 2, Int(56)]], Group::of(FN));
    reg.target(
        lower,
        "speakeasy bar (behind)",
        &[[(ub[0] + ub[2]) / 2, (ub[3] + uk[1]) / 2]],
        Group::of(FN),
    );
    reg.target(lower, "speakeasy bar pickup", &[*UMBRA_BAR_PICKUP], Group::of(FN));
    let ua = UMBRA_AISLE;

    clusters(reg, v, out); // organic clusters: turned seats round small round tables
    banquettes(reg, v, out);
    for x0 in UMBRA_BOOTH_X {
        // teal velvet
        let booth = Booth {
            at: [x0, UMBRA_BOOTH_Y],
            opens_north: true,
            name: "speakeasy booth",
            round_table: true,
            fill: TEAL,
        };
        u_booth(reg, v, out, &booth);
        reg.target_w(
            lower,
            "speakeasy booth",
            &[[x0 + BOOTH / 2, UMBRA_BOOTH_Y + BOOTH + ua / 2]],
            ua,
            Group::of(FN).with("x0", x0),
        );
    }
    for [px, py_] in *UMBRA_PLANTS {
        // potted trees, solid pots
        let h = UMBRA_POT / 2;
        out.push(v.rect(
            px - h,
            py_ - h,
            px + h,
            py_ + h,
            attrs![fill = "#22252b", stroke = BRASS, stroke_width = 0.6],
        ));
        out.push(v.circle(px, py_, UMBRA_POT, attrs![fill = "#4a6a3c", opacity = "0.5"]));
        reg.reg(lower, "speakeasy plant", [px - h, py_ - h, px + h, py_ + h]);
    }
    extras(reg, v, out);
}
