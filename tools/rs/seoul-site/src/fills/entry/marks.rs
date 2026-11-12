//! The entry plaza's overlays (`seoul_landscape_entry.py:68-154`): the dark-stone borders over the ring's cut courses
//! ([`borders`]), the brass axis line broken by the inlay ([`axis`]) and the 한마당 CONVERGENCE inlay in brass strokes on
//! a dark-stone plate ([`wordmark`], its plate's x extent [`plate_x`]).

use geom::Vec2;
use geom::pymath::{degrees, hypot};
use poly::Rect;

use crate::consts::base::layer::{L_AXIS, L_BORDER, L_INLAY, L_LETTER};
use crate::consts::base::{D_BORDER, D_GLYPH, D_LAWN_RING, D_PLAZA_R, D_STROKE, D_TILE_T};
use crate::consts::entry::{GLYPH_GAP, PLATE_PAD_GLYPHS, PLATE_PADS, PLATE_SET_IN_GRIDS, PLATE_SIDE_PADS, WORDMARK};
use crate::consts::geom::MIN_PIECE;
use crate::facts::Surface;
use crate::fills::entry::paving::EntryFrame;
use crate::fills::plaza::slab::{Rules, Slab};
use crate::names::rows::family;
use crate::names::rows::finish as look;

fn mark(
    rect: Rect,
    z: (f64, f64),
    finish: &'static str,
    flags: &'static str,
    surface: Option<Surface>,
    base: bool,
) -> Slab {
    Slab {
        rect,
        z0: z.0,
        z1: z.1,
        finish,
        family: family::ENTRY,
        flags,
        surface,
        base,
    }
}

/// `site.entry.border`: dark-stone borders along the entry plaza's long edges, from the lawn ring's outer edge to the
/// drum (`entry_borders`).
#[must_use]
pub fn borders(f: &EntryFrame, rules: &Rules) -> Vec<Slab> {
    let ([y0, y1], c, j) = (f.y, f.c, rules.paving.joint);
    let w = D_BORDER;
    let outer = D_PLAZA_R + D_LAWN_RING;
    let inner = f.rin;
    [(y0 - w, y0 - j / 2.0), (y1 + j / 2.0, y1 + w)]
        .into_iter()
        .map(|(ya, yb)| {
            let near = (ya - c.y).abs().min((yb - c.y).abs());
            let xw = c.x - (outer * outer - near * near).sqrt();
            let xe = c.x - (inner * inner - near * near).sqrt();
            let r = Rect::new(
                Vec2::new((xw + xe) / 2.0, (ya + yb) / 2.0),
                (xe - xw) / 2.0,
                (yb - ya) / 2.0,
                0.0,
            );
            mark(
                r,
                (-D_TILE_T, rules.l(L_BORDER)),
                look::F_DARK,
                look::LOCKED,
                Some(Surface::Over),
                true,
            )
        })
        .collect()
}

/// The wordmark's rows' widths, the plate's width and depth, and its pad (studs).
fn plate_dims() -> ([f64; 2], f64, f64, f64) {
    let u = D_GLYPH;
    let widths = WORDMARK.map(|r| {
        #[allow(clippy::cast_precision_loss)]
        let n = r.text.chars().count() as f64;
        (n * r.cell_w + (n - 1.0) * GLYPH_GAP) * u
    });
    let pad = PLATE_PAD_GLYPHS * u;
    let plate_w = widths[0].max(widths[1]) + PLATE_SIDE_PADS * pad;
    let plate_d = WORDMARK.iter().fold(0.0, |acc, r| acc + r.cell_h * u) + PLATE_PADS * pad;
    (widths, plate_w, plate_d, pad)
}

/// The inlay plate's x extent `(xp0, xp1)` from the paving's start `x0` (`wordmark`'s return).
#[must_use]
pub fn plate_x(rules: &Rules, x0: f64) -> (f64, f64) {
    let (_, _, plate_d, _) = plate_dims();
    let xp0 = x0 + rules.paving.grid * PLATE_SET_IN_GRIDS;
    (xp0, xp0 + plate_d)
}

/// `site.entry.inlay`: 한마당 CONVERGENCE in brass strokes on a dark-stone plate on the axis, a glyph's up plan east and
/// its reading direction plan south, Korean over English (`wordmark`).
#[must_use]
pub fn wordmark(f: &EntryFrame, rules: &Rules) -> Vec<Slab> {
    let (u, st, cy) = (D_GLYPH, D_STROKE, f.c.y);
    let (widths, plate_w, plate_d, pad) = plate_dims();
    let (xp0, xp1) = plate_x(rules, f.x0);
    let mut out = vec![mark(
        Rect::new(Vec2::new((xp0 + xp1) / 2.0, cy), plate_d / 2.0, plate_w / 2.0, 0.0),
        (0.0, rules.l(L_INLAY)),
        look::F_DARK,
        look::LOCKED,
        Some(Surface::Over),
        false,
    )];
    let mut top = xp1 - pad;
    for (row, w) in WORDMARK.iter().zip(widths) {
        let mut left = cy + w / 2.0;
        for ch in row.text.chars() {
            let strokes = row.font.iter().find(|(c, _)| *c == ch).map_or(&[][..], |(_, s)| *s);
            for &(a, b) in strokes {
                let pa = (top - (row.cell_h - a.1) * u, left - a.0 * u);
                let pb = (top - (row.cell_h - b.1) * u, left - b.0 * u);
                let ln = hypot(pb.0 - pa.0, pb.1 - pa.1) + st;
                let yaw = degrees((pb.1 - pa.1).atan2(pb.0 - pa.0));
                let r = Rect::new(
                    Vec2::new((pa.0 + pb.0) / 2.0, (pa.1 + pb.1) / 2.0),
                    ln / 2.0,
                    st / 2.0,
                    yaw,
                );
                out.push(mark(
                    r,
                    (rules.l(L_INLAY), rules.l(L_LETTER)),
                    look::F_BRASS,
                    look::LOCKED_NO_SHADOW,
                    None,
                    false,
                ));
            }
            left -= (row.cell_w + GLYPH_GAP) * u;
        }
        top -= row.cell_h * u + pad;
    }
    out
}

/// `site.entry.axis`: the brass line on the arrival axis from the paving's start to the drum, broken by the inlay
/// (`axis_line`).
#[must_use]
pub fn axis(f: &EntryFrame, rules: &Rules) -> Vec<Slab> {
    let cy = f.c.y;
    let (ip0, ip1) = plate_x(rules, f.x0);
    let x1 = f.east(cy, cy);
    [(f.x0, ip0 - rules.paving.joint), (ip1 + rules.paving.joint, x1)]
        .into_iter()
        .filter(|(a, b)| b - a > MIN_PIECE)
        .map(|(a, b)| {
            let r = Rect::new(Vec2::new((a + b) / 2.0, cy), (b - a) / 2.0, rules.brass_w / 2.0, 0.0);
            mark(
                r,
                (0.0, rules.l(L_AXIS)),
                look::F_BRASS,
                look::LOCKED_NO_SHADOW,
                None,
                false,
            )
        })
        .collect()
}
