//! The rule, by construction: NEEDLE's service lift moves east until its shaft and landing stand `CLEAR_PRIMARY`
//! behind the inner face of every tower door whose band (its frame-to-frame span along the glass, carried behind
//! the glass) they cross, and the B1 lobby keeps at least [`LOBBY`] of depth. Plan values are on the output lattice
//! (`Milli`), so the shift is exact and a second run finds it 0.

use geom::Milli;

use crate::doors::TowerDoor;
use crate::error::{Result, rule};

/// `seoul_below_base.py:162`: a lift lobby's least depth in front of the doors (the house's 12 lift lobby door).
pub const LOBBY: f64 = 12.0;

/// A plan rect on the lattice: x0, x1, y0, y1.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Rect {
    /// The low x.
    pub x0: Milli,
    /// The high x.
    pub x1: Milli,
    /// The low y.
    pub y0: Milli,
    /// The high y.
    pub y1: Milli,
}

impl Rect {
    /// The rect round plan points.
    pub fn of(points: &[(f64, f64)]) -> Result<Self> {
        let m = |v: f64| Milli::from_f64(v).map_err(|e| rule(format!("a head point off the lattice: {e}")));
        let xs = points.iter().map(|p| m(p.0)).collect::<Result<Vec<_>>>()?;
        let ys = points.iter().map(|p| m(p.1)).collect::<Result<Vec<_>>>()?;
        let lo = |v: &[Milli]| v.iter().copied().min().ok_or_else(|| rule("a head with no points"));
        let hi = |v: &[Milli]| v.iter().copied().max().ok_or_else(|| rule("a head with no points"));
        Ok(Self {
            x0: lo(&xs)?,
            x1: hi(&xs)?,
            y0: lo(&ys)?,
            y1: hi(&ys)?,
        })
    }

    /// The rect moved dx along x.
    #[must_use]
    pub fn moved(self, dx: Milli) -> Self {
        self.moved_by(dx, Milli(0))
    }

    /// The rect moved by (dx, dy).
    #[must_use]
    pub fn moved_by(self, dx: Milli, dy: Milli) -> Self {
        Self {
            x0: Milli(self.x0.0 + dx.0),
            x1: Milli(self.x1.0 + dx.0),
            y0: Milli(self.y0.0 + dy.0),
            y1: Milli(self.y1.0 + dy.0),
        }
    }
}

/// One door's band and the set-back a head keeps from its glass.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Band {
    /// The glass's inner face, plan x.
    pub glass_x: Milli,
    /// The band's low y (the frame's outer edge).
    pub y0: Milli,
    /// Its high y.
    pub y1: Milli,
    /// +1 when the hall is toward +x of the glass, -1 toward -x.
    pub inward: i64,
}

impl Band {
    /// A door's band; an error unless its glass runs along plan y (the east move keeps a head's place along it).
    pub fn of(door: &TowerDoor, inside_x: f64) -> Result<Self> {
        let m = |v: f64| Milli::from_f64(v).map_err(|e| rule(format!("a door value off the lattice: {e}")));
        let (a, b) = (door.glass.a, door.glass.b);
        let (gx, bx) = (m(a.x)?, m(b.x)?);
        if gx != bx {
            return Err(rule(
                "a tower door's glass isn't along plan y; the east move only handles that",
            ));
        }
        let half = door.clear / 2.0 + door.frame;
        Ok(Self {
            glass_x: gx,
            y0: m(door.centre.y - half)?,
            y1: m(door.centre.y + half)?,
            inward: if inside_x >= a.x { 1 } else { -1 },
        })
    }

    /// Whether a rect crosses the band along the glass (more than touching).
    #[must_use]
    pub fn crosses(&self, r: &Rect) -> bool {
        r.y0 < self.y1 && r.y1 > self.y0
    }

    /// A rect's least distance behind the glass, inward (negative when it pokes past it).
    #[must_use]
    pub fn behind(&self, r: &Rect) -> Milli {
        if self.inward > 0 {
            Milli(r.x0.0 - self.glass_x.0)
        } else {
            Milli(self.glass_x.0 - r.x1.0)
        }
    }
}

/// The least east shift (0 or more) that puts every head in `heads` `clear` behind each door band it crosses.
pub fn shift(bands: &[Band], heads: &[Rect], clear: Milli) -> Result<Milli> {
    let mut dx = 0;
    for band in bands {
        for r in heads.iter().filter(|r| band.crosses(r)) {
            if band.inward < 0 {
                return Err(rule(
                    "a door whose hall lies west of its glass: the east move can't clear it",
                ));
            }
            dx = dx.max(clear.0 - band.behind(r).0);
        }
    }
    Ok(Milli(dx))
}

/// Each crossing's set-back after the move: (the door's band index, the head's index, its distance behind the glass).
#[must_use]
pub fn clearances(bands: &[Band], heads: &[Rect]) -> Vec<(usize, usize, Milli)> {
    let mut out = Vec::new();
    for (i, band) in bands.iter().enumerate() {
        for (j, r) in heads.iter().enumerate().filter(|(_, r)| band.crosses(r)) {
            out.push((i, j, band.behind(r)));
        }
    }
    out
}

/// The assertion: every crossing keeps `clear`, and the lobby's depth is at least [`LOBBY`].
pub fn check(bands: &[Band], heads: &[Rect], clear: Milli, lobby_d: f64) -> Result<()> {
    for (i, j, d) in clearances(bands, heads) {
        if d < clear {
            return Err(rule(format!(
                "head {j} stands {} behind door {i}'s glass, under {}",
                d.to_f64(),
                clear.to_f64()
            )));
        }
    }
    if lobby_d < LOBBY {
        return Err(rule(format!("the B1 lobby's depth {lobby_d} is under LOBBY {LOBBY}")));
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]
    use super::*;
    use crate::doors::{FIXTURE, TowerDoor, read};

    /// The Python's shaft and landing (the committed Below Heads before the move).
    fn python_heads() -> [Rect; 2] {
        let shaft = Rect::of(&[(1993.507, -153.5), (2013.507, -138.5)]).unwrap();
        let landing = Rect::of(&[(2013.507, -153.5), (2025.507, -138.5)]).unwrap();
        [shaft, landing]
    }

    /// `CLEAR_PRIMARY`, from Kit.
    fn clear() -> Milli {
        let repo = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
        let house = crate::house::House::read(&kit::Kit::load(&repo).unwrap()).unwrap();
        Milli::from_f64(house.clear_primary).unwrap()
    }

    /// NEEDLE's doors, from the crate's copy of b6's fact.
    fn needle_doors() -> Vec<TowerDoor> {
        read(&std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join(FIXTURE)).unwrap()["Needle"]
            .doors
            .clone()
    }

    fn bands(inside: f64) -> Vec<Band> {
        needle_doors().iter().map(|d| Band::of(d, inside).unwrap()).collect()
    }

    #[test]
    fn the_python_shaft_moves_to_clear_primary_behind_the_north_door() {
        let heads = python_heads();
        let clear = clear();
        let b = bands(2003.507);
        assert_eq!(
            b.iter().filter(|band| band.crosses(&heads[0])).count(),
            1,
            "only the north door's band"
        );
        let dx = shift(&b, &heads, clear).unwrap();
        assert_eq!(dx, Milli(14_060));
        let moved = heads.map(|r| r.moved(dx));
        assert_eq!(
            shift(&b, &moved, clear).unwrap(),
            Milli(0),
            "a second run finds no shift"
        );
        assert!(check(&b, &moved, clear, LOBBY).is_ok());
        assert!(check(&b, &heads, clear, LOBBY).is_err());
    }

    #[test]
    fn a_head_off_every_band_stays() {
        let far = Rect::of(&[(1993.507, -120.0), (2013.507, -110.0)]).unwrap();
        let b = bands(2003.507);
        assert!(b.iter().all(|band| !band.crosses(&far)));
        assert_eq!(shift(&b, &[far], clear()).unwrap(), Milli(0));
    }
}
