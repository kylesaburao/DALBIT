//! The ring plaza's courses (`seoul_landscape.py:138-215`), one function per node key: the slabs and bands
//! ([`paving`]), the kerb ring ([`kerb`]), the joint bed ([`bed`]), the drum's foot course and its brass line
//! ([`foot`]) and the columns' collars ([`collars`]).

use geom::Vec2;
use geom::pymath::{degrees, hypot, radians};
use poly::Rect;
use poly::fit::{carve_all, clip_all, fit_all};

use crate::consts::base::layer::{L_COLLAR, L_FOOT};
use crate::consts::base::{D_BED_ARC, D_BED_RING, D_COLLAR, D_FOOT, D_FRAME, D_PLAZA_R, D_TILE_T, GRID_MULTIPLES};
use crate::consts::geom::MIN_PIECE;
use crate::consts::landscape::BED_EDGE_EPS;
use crate::error::SiteError;
use crate::facts::Surface;
use crate::fills::cut::tower_cut;
use crate::fills::plaza::ring::{chords, ring_cut, ring_lines, ring_pieces, sag};
use crate::fills::plaza::slab::{Rules, Slab, polys};
use crate::names::rows::family;
use crate::names::rows::finish as look;
use crate::primaries::view::{SiteView, poly_center};

/// A `D` entry that is a multiple of the grid (`kerb_arc`, `foot_arc`, `band_arc`, `lawn_strip`), in studs; an error
/// for a key `GRID_MULTIPLES` doesn't hold.
pub fn grid_arc(rules: &Rules, key: &str) -> Result<f64, SiteError> {
    GRID_MULTIPLES
        .iter()
        .find(|(k, _, _)| *k == key)
        .map(|(_, _, m)| m * rules.paving.grid)
        .ok_or_else(|| SiteError::Name(format!("no grid multiple D[{key:?}]")))
}

/// `D["kerb_arc"]`'s key.
pub const KERB_ARC: &str = "kerb_arc";
/// `D["foot_arc"]`'s key.
pub const FOOT_ARC: &str = "foot_arc";
/// `D["band_arc"]`'s key.
pub const BAND_ARC: &str = "band_arc";
/// `D["lawn_strip"]`'s key.
pub const LAWN_STRIP: &str = "lawn_strip";

fn slab(
    rect: Rect,
    z: (f64, f64),
    finish: &'static str,
    fam: &'static str,
    surface: Option<Surface>,
    base: bool,
) -> Slab {
    Slab {
        rect,
        z0: z.0,
        z1: z.1,
        finish,
        family: fam,
        flags: look::LOCKED,
        surface,
        base,
    }
}

/// The radii and widths of the ring's courses: the drum's edge less a joint, then each grid line with its width.
fn courses(s: &SiteView, rules: &Rules) -> (Vec<f64>, Vec<f64>, Vec<(f64, bool)>) {
    let lines = ring_lines(s, rules);
    let mut radii = vec![s.drum_r + rules.paving.joint];
    radii.extend(lines.iter().map(|(rr, _)| *rr));
    let mut widths = vec![0.0];
    widths.extend(
        lines
            .iter()
            .map(|(_, b)| if *b { rules.paving.band } else { rules.paving.joint }),
    );
    (radii, widths, lines)
}

/// `site.plaza.paving`: Stone slabs in polar courses on the grid, a Paving band at every band line (`plaza`).
pub fn paving(s: &SiteView, rules: &Rules) -> Result<Vec<Slab>, SiteError> {
    let (radii, widths, lines) = courses(s, rules);
    let z = (-D_TILE_T, 0.0);
    let mut out = Vec::new();
    for k in 0..radii.len() - 1 {
        let (r0, r1) = (radii[k] + widths[k] / 2.0, radii[k + 1] - widths[k + 1] / 2.0);
        for p in ring_pieces(s, r0, r1, rules.paving.grid, rules.paving.joint, false) {
            for rect in ring_cut(s, rules, &p.rect, rules.paving.joint) {
                out.push(slab(
                    rect,
                    z,
                    look::F_SLAB,
                    family::PLAZA_SLABS,
                    Some(Surface::Pave),
                    false,
                ));
            }
        }
    }
    let band_arc = grid_arc(rules, BAND_ARC)?;
    for (rr, is_band) in lines {
        if is_band {
            for p in ring_pieces(
                s,
                rr - rules.paving.band / 2.0,
                rr + rules.paving.band / 2.0,
                band_arc,
                rules.paving.joint,
                false,
            ) {
                for rect in ring_cut(s, rules, &p.rect, rules.paving.joint) {
                    out.push(slab(
                        rect,
                        z,
                        look::F_BAND,
                        family::PLAZA_BANDS,
                        Some(Surface::Pave),
                        false,
                    ));
                }
            }
        }
    }
    Ok(out)
}

/// `site.plaza.kerb`: the dark-stone kerb ring at the plaza's edge (`plaza`).
pub fn kerb(s: &SiteView, rules: &Rules) -> Result<Vec<Slab>, SiteError> {
    let (radii, _, _) = courses(s, rules);
    let last = radii.last().copied().unwrap_or(s.drum_r + rules.paving.joint);
    let mut out = Vec::new();
    let pieces = ring_pieces(
        s,
        last + rules.paving.joint / 2.0,
        D_PLAZA_R,
        grid_arc(rules, KERB_ARC)?,
        rules.paving.joint,
        false,
    );
    for p in pieces {
        for rect in ring_cut(s, rules, &p.rect, rules.paving.joint) {
            out.push(slab(
                rect,
                (-D_TILE_T, 0.0),
                look::F_DARK,
                family::PLAZA_KERB,
                Some(Surface::Pave),
                true,
            ));
        }
    }
    Ok(out)
}

/// `site.plaza.bed`: the joint bed under the ring, overlapping outer-chord pieces at four tops by ring and piece
/// parity, cut round Below's openings and the heads with every cut end within the kerb round them (`plaza_bed`).
#[must_use]
pub fn bed(s: &SiteView, rules: &Rules) -> Vec<Slab> {
    let parts = polys(&s.solid_parts);
    let columns = polys(&s.columns);
    let small = polys(&s.small_blocks);
    let mut long = vec![s.entry_band.as_slice()];
    long.extend(polys(&s.long_blocks));
    let mut out = Vec::new();
    let (mut r, mut k) = (s.drum_r + rules.paving.joint, 0_u32);
    while r < D_PLAZA_R - BED_EDGE_EPS {
        let r1 = D_PLAZA_R.min(r + D_BED_RING);
        let n = chords(r1, D_BED_ARC);
        for p in ring_pieces(s, r, D_PLAZA_R.min(r1 + sag(r1, n)), D_BED_ARC, 0.0, true) {
            #[allow(clippy::cast_precision_loss)]
            let lv = ((k % 2) * 2 + (p.i % 2) as u32) as f64 * rules.paving.set;
            let cut = clip_all(&p.rect, &long, rules.paving.joint, MIN_PIECE);
            for piece in tower_cut(cut.as_ref(), &parts, rules.paving.joint) {
                let carved = carve_all(&[piece], &columns, rules.paving.joint, MIN_PIECE);
                for q in fit_all(&carved, &small, rules.paving.joint, D_FRAME, MIN_PIECE) {
                    out.push(slab(
                        q,
                        (rules.paving.road_z - lv, -D_TILE_T - lv),
                        look::F_BED,
                        family::PLAZA_BED,
                        None,
                        true,
                    ));
                }
            }
        }
        r = r1;
        k += 1;
    }
    out
}

/// `site.plaza.foot`: the dark-stone foot course round the drum's foot and the brass line on its outer edge
/// (`foot_course`).
pub fn foot(s: &SiteView, rules: &Rules) -> Result<Vec<Slab>, SiteError> {
    let parts = polys(&s.solid_parts);
    let columns = polys(&s.columns);
    let arc = grid_arc(rules, FOOT_ARC)?;
    let (r0, r1) = (s.drum_r + rules.paving.joint, s.drum_r + D_FOOT);
    let mut out = Vec::new();
    for p in ring_pieces(s, r0, r1, arc, rules.paving.joint, false) {
        let cut = clip_all(&p.rect, &columns, rules.paving.joint, MIN_PIECE);
        for q in tower_cut(cut.as_ref(), &parts, rules.paving.joint) {
            out.push(slab(
                q,
                (-D_TILE_T, rules.l(L_FOOT)),
                look::F_DARK,
                family::PLAZA_FOOT,
                Some(Surface::Over),
                true,
            ));
        }
    }
    let half = rules.brass_w / 2.0;
    for p in ring_pieces(s, r1 - half, r1 + half, arc, 0.0, false) {
        let cut = clip_all(&p.rect, &columns, rules.paving.joint, MIN_PIECE);
        for q in tower_cut(cut.as_ref(), &parts, rules.paving.joint) {
            out.push(Slab {
                flags: look::LOCKED_NO_SHADOW,
                ..slab(
                    q,
                    (0.0, rules.l(L_FOOT + 1)),
                    look::F_BRASS,
                    family::PLAZA_FOOT,
                    None,
                    false,
                )
            });
        }
    }
    Ok(out)
}

/// `site.plaza.collar`: a dark-stone collar round each portal column, square to it: two strips the full width past
/// the corners, two between them, each cut clear of the footprints (`collars`).
#[must_use]
pub fn collars(s: &SiteView, rules: &Rules) -> Vec<Slab> {
    let parts = polys(&s.solid_parts);
    let w = D_COLLAR;
    let mut out = Vec::new();
    for poly in &s.columns {
        let (Some(p0), Some(p1)) = (poly.first(), poly.get(1)) else {
            continue;
        };
        let c = poly_center(poly);
        let e = *p1 - *p0;
        let h = hypot(e.x, e.y) / 2.0 + rules.paving.joint;
        let yaw = degrees(e.y.atan2(e.x));
        let a = radians(yaw);
        let (u, v) = (Vec2::new(a.cos(), a.sin()), Vec2::new(-a.sin(), a.cos()));
        let m = h + w / 2.0;
        for sg in [-1.0, 1.0] {
            let strips = [
                Rect::new(Vec2::new(c.x + v.x * sg * m, c.y + v.y * sg * m), h + w, w / 2.0, yaw),
                Rect::new(Vec2::new(c.x + u.x * sg * m, c.y + u.y * sg * m), w / 2.0, h, yaw),
            ];
            for strip in strips {
                for q in tower_cut(Some(&strip), &parts, rules.paving.joint) {
                    out.push(slab(
                        q,
                        (-D_TILE_T, rules.l(L_COLLAR)),
                        look::F_DARK,
                        family::PLAZA_FOOT,
                        Some(Surface::Over),
                        true,
                    ));
                }
            }
        }
    }
    out
}
