//! Private Residence 1 occupies the depth of GUST's painted rooms up to the
//! glass. The residence supplies opaque walls, reveals and floors. Only the
//! centre loggia, two corner screens and studio blinds also need exterior cuts.

use cache::FingerprintBuilder;
use geom::Vec3;
use kit::Kit;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;

use super::outlooks::{DATUM, Elements, split};
use super::{Result, RunError};
use crate::game::GameRow;
use crate::game::elements::Slices;
use crate::game::glazing::pieces::Basis;
use crate::game::rooms::{BACKING_FINISH, BACKING_SET};
use crate::game::skycar::keep::KeepOut;
use crate::game::strips::Host;
use crate::lower::limits::{EPS, MIN_THICKNESS, PANEL_DEPTH};
use crate::names::{ElementId, ElementKind};
use crate::study::Prim;
use crate::study::gust::sites::tier;

// Upper octagon edges in study winding, one-based as in ElementMap.
const EAST: u32 = 1;
const PRIMARY: u32 = 2;
const NORTH: u32 = 3;
const DINING: u32 = 8;
const PACKAGE: &str = "Residence";
const ENABLED: [&str; 2] = [PACKAGE, "Enabled"];
const SCALE: [&str; 2] = ["DataCentre", "MetresPerStud"];

type Span = [f64; 2];

pub(super) struct Cuts {
    shell: Span,
    loggia: Span,
    loggia_width: f64,
    corner_sill: f64,
    corner_width: f64,
    studios: Span,
    studio_edges: Span,
}

pub(super) fn read(kit: &Kit, tower: TowerKey, key: FingerprintBuilder) -> Result<(Option<Cuts>, FingerprintBuilder)> {
    if tower != TowerKey::Gust {
        return Ok((None, key));
    }
    let key = key.fingerprint(&kit.fingerprint(&ENABLED)?);
    if !kit.boolean(&ENABLED)? {
        return Ok((None, key));
    }
    let key = key
        .fingerprint(&kit.fingerprint(&[PACKAGE])?)
        .fingerprint(&kit.fingerprint(&SCALE)?)
        .fingerprint(&kit.fingerprint(&DATUM)?);
    let scale = kit.number(&SCALE)?;
    let floor = kit.number(&[PACKAGE, "GroundY"])? - kit.number(&DATUM)? - datum::GROUND_Z;
    let length = |k| kit.number(&[PACKAGE, k]).map(|v| v / scale);
    let height = |k| length(k).map(|v| floor + v);
    let cuts = Cuts {
        shell: [height("ShellBottom")?, height("ShellTop")?],
        loggia: [height("EastSill")?, height("EastHead")?],
        loggia_width: length("LoggiaWidth")?,
        corner_sill: height("ViewSill")?,
        corner_width: length("DiagonalWidth")?,
        studios: [height("NorthSill")?, height("ViewHead")?],
        studio_edges: [length("StudioInner")?, length("StudioOuter")?],
    };
    Ok((Some(cuts), key))
}

impl Cuts {
    pub(super) fn open(&self, elements: &mut Elements, prims: &[Prim], hanji: &FinishKey, set: f64) -> Result<()> {
        let slices = Slices::of(prims);
        let tier = slices
            .all()
            .iter()
            .find(|s| s.y0 <= self.shell[0] && s.y1 >= self.shell[1])
            .ok_or_else(|| RunError::Value("GUST: residence does not fit a glass tier".into()))?;
        let id = |kind, face| ElementId::new(TowerKey::Gust, kind, tier.block, face, tier.tier);
        for face in 1..=tier.outline.len() as u32 {
            let room = id(ElementKind::Rooms, face);
            let source = elements
                .get(&room)
                .and_then(|e| e.rows.iter().find(|r| r.part.finish.to_string() == BACKING_FINISH))
                .ok_or_else(|| RunError::Value(format!("GUST: missing residence backing {room}")))?;
            let host = Host::of_row(&source.part).map_err(|e| RunError::Value(e.to_string()))?;
            let [inward, along, _] = host.axes;
            let basis = Basis {
                origin: host.centre,
                along,
                up: Vec3::Z,
                out: inward * -1.0,
            };
            // At each corner the short returns of the two scenic panels intersect.
            // Recess the chamfer end faces beyond the slab and roof by the Kit set.
            let setback = if face.is_multiple_of(2) { set } else { 0.0 };
            let [bottom, top] = [self.shell[0] - setback, self.shell[1] + setback];
            let keep = KeepOut::of_box(
                [0.0, BACKING_SET / 2.0, (bottom + top) / 2.0 - host.centre.z],
                [host.size[1], BACKING_SET + PANEL_DEPTH, top - bottom],
            );
            for key in [room, id(ElementKind::Glazing, face)] {
                if let Some(e) = elements.get_mut(&key) {
                    split(&mut e.rows, basis, &keep)?;
                }
            }
        }
        for (kind, face, site, width) in [
            (ElementKind::Slice, EAST, tier::CORE_PANEL, self.loggia_width),
            (ElementKind::Detail, EAST, tier::CORE_LINE, self.loggia_width),
            (ElementKind::Detail, PRIMARY, tier::SLOT_HANJI, self.corner_width),
            (ElementKind::Detail, DINING, tier::SLOT_HANJI, self.corner_width),
            (
                ElementKind::Detail,
                NORTH,
                tier::CORE_LOGGIA,
                self.studio_edges[1] - self.studio_edges[0],
            ),
        ] {
            let key = id(kind, face);
            let rows = &mut elements
                .get_mut(&key)
                .ok_or_else(|| RunError::Value(format!("GUST: missing {key}")))?
                .rows;
            let levels = match face {
                PRIMARY => [self.corner_sill, self.studios[1]],
                DINING => [self.corner_sill, self.loggia[1]],
                NORTH => self.studios,
                _ => self.loggia,
            };
            let offset = if face == NORTH {
                self.studio_edges.iter().sum::<f64>() / 2.0
            } else {
                0.0
            };
            let hit = |row: &GameRow| row.part.tag.site == site && (face != NORTH || row.part.finish == *hanji);
            open_panels(rows, hit, levels, width, offset)?;
            if matches!(face, PRIMARY | DINING) {
                lattice(rows, levels)?;
            }
        }
        Ok(())
    }
}

/// A centred opening in a flat panel, or a pair mirrored about the loggia centre.
fn open_panels(
    rows: &mut Vec<GameRow>,
    hit: impl Fn(&GameRow) -> bool,
    [lo, hi]: Span,
    width: f64,
    offset: f64,
) -> Result<()> {
    let mut opened = false;
    for row in std::mem::take(rows) {
        let p = &row.part;
        if !hit(&row) || p.centre.z + p.size.z / 2.0 <= lo || p.centre.z - p.size.z / 2.0 >= hi {
            rows.push(row);
            continue;
        }
        let host = Host::of_row(p).map_err(|e| RunError::Value(e.to_string()))?;
        let [along, out, _] = host.axes;
        let basis = Basis {
            origin: p.centre,
            along,
            up: Vec3::Z,
            out,
        };
        let mut parts = vec![row];
        for x in [offset, -offset] {
            let keep = KeepOut::of_box(
                [x, 0.0, (lo + hi) / 2.0 - host.centre.z],
                [width, host.size[1], hi - lo],
            );
            split(&mut parts, basis, &keep)?;
            if offset == 0.0 {
                break;
            }
        }
        rows.extend(parts);
        opened = true;
    }
    if !opened {
        return Err(RunError::Value("GUST: missing residence screen".into()));
    }
    Ok(())
}

/// Keep the existing steel jambs. Match the screen's own horizontal rail at
/// sill and head, seating the clipped diagonal ends inside those two rails.
fn lattice(rows: &mut Vec<GameRow>, [lo, hi]: Span) -> Result<()> {
    let rail = rows
        .iter()
        .find(|r| {
            let p = &r.part;
            p.tag.site == tier::SLOT_BITSAL && p.angles[1].abs() < EPS && p.size.x > p.size.z
        })
        .ok_or_else(|| RunError::Value("GUST: missing lattice frame".into()))?
        .clone();
    for row in std::mem::take(rows) {
        let p = &row.part;
        if p.tag.site != tier::SLOT_BITSAL || p.angles[1].abs() < EPS {
            rows.push(row);
            continue;
        }
        let host = Host::of_row(p).map_err(|e| RunError::Value(e.to_string()))?;
        let axis = host.axes[2];
        let run = axis.z.abs();
        let half = p.size.z * run / 2.0;
        let (start, end) = (p.centre.z - half, p.centre.z + half);
        // Keep the full bar section outside the aperture, including its inclined end.
        let bevel = host.axes[0].z.abs() * p.size.x / 2.0;
        if end + bevel <= lo || start - bevel >= hi {
            rows.push(row);
            continue;
        }
        for [a, b] in [[start, lo - bevel], [hi + bevel, end]] {
            let length = (b - a) / run;
            if length >= MIN_THICKNESS {
                let mut piece = row.clone();
                piece.part.centre = p.centre + axis * (((a + b) / 2.0 - p.centre.z) / axis.z);
                piece.part.size.z = length;
                rows.push(piece);
            }
        }
    }
    for z in [lo - rail.part.size.z / 2.0, hi + rail.part.size.z / 2.0] {
        let mut member = rail.clone();
        member.part.centre.z = z;
        rows.push(member);
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    //! cargo test -p seoul-facades --lib run::residence
    use super::*;
    use crate::game::RowFlags;
    use crate::lower::PartRow;
    use crate::lower::finish::finish;
    use crate::lower::solid::cuboid;
    use crate::names::{Builder, Helper, Mat};
    use crate::study::PieceTag;
    use std::path::Path;

    fn row(y: f64, angle: f64, size: [f64; 3]) -> Result<GameRow> {
        let tag = PieceTag {
            builder: Builder::Gust,
            helper: Helper::DiagBars,
            site: tier::SLOT_BITSAL,
            call: 0,
        };
        let axis = Vec3::new(angle.cos(), 0.0, angle.sin());
        let solid = cuboid(Vec3::Z * y, axis, Vec3::Y, size);
        Ok(GameRow {
            part: PartRow::of(&solid, &finish(Mat::Bronze, TowerKey::Gust), tag)?,
            flags: RowFlags::default(),
            name: None,
        })
    }

    #[test]
    fn switch_and_floor_are_gust_only() -> Result<()> {
        let kit = Kit::load(&Path::new(env!("CARGO_MANIFEST_DIR")).join("../../.."))?;
        let key = || FingerprintBuilder::new(PACKAGE);
        let (other, hash) = read(&kit, TowerKey::Needle, key())?;
        assert!(other.is_none());
        assert_eq!(hash.finish(), key().finish());
        let (cuts, _) = read(&kit, TowerKey::Gust, key())?;
        let c = cuts.ok_or_else(|| RunError::Value("residence must be enabled for this test".into()))?;
        let floor = kit.number(&[PACKAGE, "GroundY"])? - datum::GROUND_Z - kit.number(&DATUM)?;
        assert!(c.shell[0] < floor && c.loggia[1] < c.shell[1]);
        assert!(floor < c.corner_sill && c.corner_sill < c.studios[1]);
        Ok(())
    }

    #[test]
    fn studio_reveals_preserve_the_central_blind_and_top() -> Result<()> {
        let original = row(0.0, 0.0, [16.0, PANEL_DEPTH, 8.0])?;
        let mut rows = vec![original];
        open_panels(&mut rows, |_| true, [-4.0, 2.0], 4.0, 6.0)?;
        assert_eq!(rows.len(), 3);
        for r in &rows {
            let host = Host::of_row(&r.part).map_err(|e| RunError::Value(e.to_string()))?;
            let extent = |axis: Vec3| {
                host.axes
                    .iter()
                    .zip(host.size)
                    .map(|(v, s)| v.dot(axis).abs() * s / 2.0)
                    .sum::<f64>()
            };
            assert!(host.centre.z - extent(Vec3::Z) >= 2.0 - EPS || host.centre.x.abs() + extent(Vec3::X) <= 4.0 + EPS);
        }
        Ok(())
    }

    #[test]
    fn diagonal_ends_land_in_matching_rails_and_keep_jambs() -> Result<()> {
        let rail = row(10.0, 0.0, [12.0, 2.0, 1.0])?;
        let jamb = row(0.0, 0.0, [1.0, 2.0, 20.0])?;
        let mut rows = vec![rail.clone(), jamb.clone()];
        for sign in [-1.0, 1.0] {
            rows.push(row(0.0, sign * std::f64::consts::FRAC_PI_4, [0.5, 1.0, 16.0])?);
        }
        let [lo, hi] = [-2.0, 3.0];
        lattice(&mut rows, [lo, hi])?;
        assert_eq!(&rows[..2], &[rail, jamb]);
        assert_eq!(rows.len(), 8);
        for r in &rows[2..] {
            let host = Host::of_row(&r.part).map_err(|e| RunError::Value(e.to_string()))?;
            let dz = host
                .axes
                .iter()
                .zip(host.size)
                .map(|(v, s)| v.z.abs() * s / 2.0)
                .sum::<f64>();
            assert!((host.centre.z + dz - lo).abs() < EPS || (host.centre.z - dz - hi).abs() < EPS);
        }
        Ok(())
    }
}
