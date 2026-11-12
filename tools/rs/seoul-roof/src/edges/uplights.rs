//! A beam's uplight housings (`seoul_roof_edges._uplights` and `_housing`): one per clear window between the wall's top
//! shoes (`seoul_roofshell::slides`), else on the picked lengths' middles.

use geom::{Vec2, Vec3};
use seoul_core::consts::RoofDims;
use seoul_core::facts::shell::ShellData;
use seoul_roofshell::slides::{self, Shoes, Span};

use crate::edges::consts::{EdgeKit, UPLIGHT_D, UPLIGHT_H, UPLIGHT_LIFT, UPLIGHT_W};
use crate::edges::error::{EdgesError, Result};
use crate::edges::vecs::{flat, left, unit, unit2, up_of};

/// The wall's top shoes on a beam: their centres along it and their stretches (each reach plus `LINE_REVEAL`).
pub fn wall_shoes(s: &ShellData, beam: &[Vec3], shoes: &Shoes, kit: &EdgeKit) -> (Vec<f64>, Vec<Span>) {
    let marks = slides::marks(beam);
    let at = slides::crossings(s.root, beam, &marks, &shoes.angles);
    let gaps = slides::shoe_spans(&at, shoes, kit.line_reveal());
    (at, gaps)
}

/// `_uplights`: the housings and the clear windows. With the shoes' stretches (`gaps`) on the beam, one housing per
/// window between them, on a length but a springing one; without them, on the picked lengths' middles, each kept
/// `reveal` (`LINE_REVEAL`) off the one before.
pub fn uplights(
    name: &str,
    (beam, lengths): (&[Vec3], &[[Vec3; 2]]),
    picks: &[usize],
    gaps: &[Span],
    reveal: f64,
) -> Result<(Vec<[Vec3; 2]>, Vec<Span>)> {
    let marks = slides::marks(beam);
    let mut spans: Vec<(usize, Span)> = Vec::new();
    for (j, l) in lengths.iter().enumerate().take(lengths.len() - 1).skip(1) {
        spans.push((
            j,
            (
                slides::along(beam, &marks, j + 1, l[0])?,
                slides::along(beam, &marks, j + 1, l[1])?,
            ),
        ));
    }
    let (Some(first), Some(last)) = (spans.first(), spans.last()) else {
        return Err(EdgesError::ZeroLength("a beam with no inner length"));
    };
    let wins = if gaps.is_empty() {
        Vec::new()
    } else {
        slides::windows(first.1.0, last.1.1, gaps)
    };
    let got_all = if wins.is_empty() {
        slides::place(picks, &spans, gaps, UPLIGHT_W / 2.0, reveal)?
    } else {
        slides::centred(&wins, &spans, gaps, UPLIGHT_W / 2.0)?
    };
    let mut out = Vec::with_capacity(got_all.len());
    for (n, got) in got_all.into_iter().enumerate() {
        let (j, shift) = got.ok_or_else(|| EdgesError::Uplight(name.to_owned(), n))?;
        out.push(housing(lengths[j], shift)?);
    }
    Ok((out, wins))
}

/// `_housing`: an uplight housing's axis on a length's inner face (its left, toward the stage), at the length's middle
/// moved `shift` along it.
pub fn housing(length: [Vec3; 2], shift: f64) -> Result<[Vec3; 2]> {
    let [a, b] = length;
    let u = unit(b - a, "a length")?;
    let inward = flat(left(unit2(Vec2::new(u.x, u.y), "a length's plan run")?), 0.0);
    let mut c = (a + b) * 0.5;
    if shift != 0.0 {
        c += u * shift;
    }
    c = c
        + inward * (RoofDims::EDGE_W / 2.0 + UPLIGHT_D / 2.0)
        + up_of(u)? * (-RoofDims::EDGE_H / 2.0 + UPLIGHT_LIFT + UPLIGHT_H / 2.0);
    Ok([c - u * (UPLIGHT_W / 2.0), c + u * (UPLIGHT_W / 2.0)])
}
