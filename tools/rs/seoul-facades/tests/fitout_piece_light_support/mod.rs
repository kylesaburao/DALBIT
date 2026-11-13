//! Shared by the lit pieces' tests (`fitout_piece_<name>.rs` for the seokdeung, the lanterns, the table lamp and the
//! raft), beside `fitout_piece_support`: each light's kind, part and place, and the yaw turn of a piece with lights
//! (`fitout_piece_support::turned_a_quarter` compares the lights unturned, so it takes the rows alone).
#![allow(clippy::unwrap_used, clippy::expect_used, dead_code)]

use geom::Vec3;
use kit::Kit;
use seoul_core::rows::names::LIGHT_KIT;
use seoul_facades::game::fitout::pieces::{KitLight, PieceOut};

use crate::fitout_piece_support as s;

/// The `Kit.Light` table.
const LIGHT: &str = "Light";
/// A kind's class and shadows keys.
const CLASS: &str = "class";
const SHADOWS: &str = "Shadows";

/// `out`'s rows alone.
pub fn rows_only(out: &PieceOut) -> PieceOut {
    PieceOut {
        rows: out.rows.clone(),
        lights: Vec::new(),
    }
}

/// Each light of `out` is `light`'s kind, a kind `Kit.Light` has, on row `parts[k]` with no face, at that row's
/// centre, with the kind's shadows (Kit's `Shadows` where the kind names it), and on at build.
pub fn lights_on(out: &PieceOut, kit: &Kit, light: &KitLight, parts: &[usize]) {
    assert_eq!(out.lights.len(), parts.len(), "the light count");
    assert!(
        kit.str(&[LIGHT, light.kind, CLASS]).is_ok(),
        "Kit.Light.{} exists",
        light.kind
    );
    for (l, &part) in out.lights.iter().zip(parts) {
        assert_eq!(l.class, format!("{LIGHT_KIT}{}", light.kind));
        assert_eq!(l.part, part);
        assert!(l.face.is_empty(), "the kind's own face");
        assert!(
            (l.at - out.rows[part].part.centre).length() < s::EPS,
            "at its part's centre"
        );
        assert_eq!(l.shadows, light.shadows);
        if let Ok(named) = kit.boolean(&[LIGHT, light.kind, SHADOWS]) {
            assert_eq!(l.shadows, named, "Kit.Light.{}.Shadows", light.kind);
        }
        assert!(l.enabled);
    }
}

/// `turned` is `still` turned a quarter about `origin`: its rows as `fitout_piece_support::turned_a_quarter` checks
/// them, and each light on the same part, its place turned, nothing else changed.
pub fn turned_a_quarter(still: &PieceOut, turned: &PieceOut, origin: Vec3) {
    s::turned_a_quarter(&rows_only(still), &rows_only(turned), origin);
    assert_eq!(still.lights.len(), turned.lights.len());
    for (a, b) in still.lights.iter().zip(&turned.lights) {
        let d = a.at - origin;
        let want = origin + Vec3::new(-d.y, d.x, d.z);
        assert!((b.at - want).length() < s::EPS, "{:?} to {:?}", a.at, b.at);
        let (mut a, mut b) = (a.clone(), b.clone());
        a.at = Vec3::ZERO;
        b.at = Vec3::ZERO;
        assert_eq!(a, b);
    }
}
