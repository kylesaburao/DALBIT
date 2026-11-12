//! What every piece placer shares: the piece kinds by name ([`TREE`] and the rest, `names::rows::PIECE_KINDS`' members),
//! a Pieces row ([`piece`]) and the placement rule that replaces the Python's skip (`seoul_landscape.py:317`, `put`): a
//! candidate within its reach of an owner's outline or one of the site's blocks isn't placed ([`put`]).

use geom::Vec2;
use poly::locate::dist_pt_poly;

use crate::facts::PieceRow;
use crate::names::rows::PIECE_KINDS;

/// `tree`.
pub const TREE: &str = PIECE_KINDS[0];
/// `grate`.
pub const GRATE: &str = PIECE_KINDS[1];
/// `lamp`.
pub const LAMP: &str = PIECE_KINDS[2];
/// `bench`.
pub const BENCH: &str = PIECE_KINDS[3];
/// `bollard`.
pub const BOLLARD: &str = PIECE_KINDS[4];
/// `bin`.
pub const BIN: &str = PIECE_KINDS[5];

/// A Pieces row: `kind` at `p`, `z` above the street, facing `yaw` degrees, with `seed` (a tree's draw, else 0).
#[must_use]
pub fn piece(kind: &str, p: Vec2, z: f64, yaw: f64, seed: u64) -> PieceRow {
    PieceRow {
        kind: kind.to_owned(),
        at: [p.x, p.y, z],
        yaw,
        seed,
    }
}

/// Whether `p` stands at least `reach` off every polygon of `keep` (`dist_pt_poly`, 0 inside one).
#[must_use]
pub fn clear_of(p: Vec2, keep: &[&[Vec2]], reach: f64) -> bool {
    !keep.iter().any(|q| dist_pt_poly(p, q) < reach)
}

/// A piece placed unless it would stand within `reach` of a polygon of `keep` (the owners' outlines and the site's
/// blocks): whether it was placed.
pub fn put(out: &mut Vec<PieceRow>, keep: &[&[Vec2]], row: PieceRow, reach: f64) -> bool {
    if !clear_of(Vec2::new(row.at[0], row.at[1]), keep, reach) {
        return false;
    }
    out.push(row);
    true
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_piece_within_its_reach_of_an_owner_is_not_placed() {
        let sq = [
            Vec2::new(0.0, 0.0),
            Vec2::new(10.0, 0.0),
            Vec2::new(10.0, 10.0),
            Vec2::new(0.0, 10.0),
        ];
        let keep: [&[Vec2]; 1] = [&sq];
        let mut out = Vec::new();
        assert!(!put(
            &mut out,
            &keep,
            piece(LAMP, Vec2::new(12.0, 5.0), 0.0, 0.0, 0),
            3.0
        ));
        assert!(put(
            &mut out,
            &keep,
            piece(LAMP, Vec2::new(13.0, 5.0), 0.0, 0.0, 0),
            3.0
        ));
        assert_eq!(out.len(), 1);
        assert_eq!(out[0].kind, "lamp");
    }
}
