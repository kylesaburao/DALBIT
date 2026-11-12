//! The spine caps' strips and the crown cap (`seoul_roof_skin._caps`): a CAP_W cap along each spine's plan line over
//! the seam where two lobes' courses meet, `cap_lift` over the boards' line, from the crown's start to the domain's
//! edge in pieces of at most CAP_SEG_OF_PITCH rib pitches; and the crown, a disc over the caps' meeting at the root.

use geom::pymath::dist;
use geom::{Vec2, Vec3};
use seoul_core::consts::RoofDims;
use seoul_core::facts::shell::ShellData;
use seoul_roofshell::ShellEval;
use seoul_roofshell::plane::unit2;

use crate::error::RoofError;
use crate::skin::consts::{CAP_SEG_OF_PITCH, CAP_W, CLIP_INSET, SkinRules};
use crate::skin::crown::Crown;
use crate::skin::part::{PartKind, Shape, SkinPart, StripId, Tag};
use crate::skin::stretch::Cut;
use crate::skin::strip::{Line, Strip};

/// The tag of a part with no lobe, course or cell.
#[must_use]
pub fn bare(strip: StripId) -> Tag {
    Tag {
        strip,
        lobe: None,
        course: None,
        cell: None,
    }
}

/// Spine `i`'s cap strip: CAP_W wide along the spine's plan line, `cap_lift` over the boards' line, from the crown's
/// start; and its cuts, evenly to the spine's foot, at most CAP_SEG_OF_PITCH rib pitches apart.
pub fn cap_strip(crown: &Crown, rules: &SkinRules, i: usize) -> Result<(Strip, Vec<Cut>), RoofError> {
    let &(root, foot) = crown
        .spines
        .get(i)
        .ok_or(RoofError::Fact("a spine cap's spine is missing"))?;
    let d = unit2(foot - root, "skin spine cap")?;
    let hc = CAP_W / 2.0 - CLIP_INSET;
    let edge = |s: f64| Line {
        o: Vec2::new(root.x - d.y * s * hc, root.y + d.x * s * hc),
        e: d,
    };
    let n = u32::try_from(i + 1).map_err(|_| RoofError::Fact("a spine cap's number overflows"))?;
    let strip = Strip {
        edges: [edge(-1.0), edge(1.0)],
        lift: rules.cap_lift(),
        t_min: crown.start,
        tag: bare(StripId::Cap(n)),
        kind: PartKind::Cap,
        whole: false,
        split: None,
    };
    let length = dist(root, foot) - crown.start;
    let seg = CAP_SEG_OF_PITCH * RoofDims::RIB_PITCH;
    // A piece count: a spine's length over a rib pitch, a few dozen.
    #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
    let m = (length / seg).ceil() as u32;
    let cuts = (1..m)
        .map(|j| (crown.start + length * f64::from(j) / f64::from(m), None))
        .collect();
    Ok((strip, cuts))
}

/// The crown cap: a disc about the root, `crown_t` thick, its top the skin's top.
pub fn crown_part(shell: &ShellData, crown: &Crown, rules: &SkinRules) -> Result<SkinPart, RoofError> {
    let t = rules.crown_t();
    let root = shell.root;
    let z = shell.height(root)? + RoofDims::DECK_T + rules.cap_lift() + RoofDims::SHINGLE_T + t / 2.0;
    Ok(SkinPart {
        kind: PartKind::Crown,
        shape: Shape::Cylinder,
        centre: root.at_z(z),
        size: Vec3::new(t, 2.0 * crown.hub_r, 2.0 * crown.hub_r),
        x_axis: Vec3::new(0.0, 0.0, 1.0),
        y_axis: Vec3::new(-1.0, 0.0, 0.0),
        tag: bare(StripId::Crown),
    })
}
