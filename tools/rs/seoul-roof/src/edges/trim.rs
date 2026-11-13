//! A mouth's trim as Stadium's forks read it (`seoul_stadium_wall_forks.keep_of` and `line_rows`,
//! `seoul_stadium_wall_forks_checks._roof_lines` and `_fronts`): [`MouthTrim`], read from the mouth model's rows as
//! written, and the keep-outs it adds to the node's.
//!
//! Every row of the mouth's model is the edge beam ([`BEAM_COMPONENTS`]: its lengths, cores, end plates and springer
//! wedges) or its trim (the light line, its corner fills and the uplights' housings); a row of any other component is
//! an error. The arrival's return rows, in another model of the same element, are neither.
//!
//! The node's keep-outs stay one list: its `structure` entries first, one a part in the rows' order (so a beam row's
//! part index is its `structure` entry's index, which [`MouthTrim::beam`] holds); then the trim's solids again as
//! `mouth-trim`, grown by `LINE_REVEAL` (the line, its fills, the housings, in that order); then `line-front`, the space
//! under each Soffit-lit strip: its lowest face swept `FRONT_DEPTH` straight down, built at that depth and grown by
//! nothing more. The trim's own setback from that space (the Python keeps `LINE_REVEAL` off it) is the consumer's.

use geom::solid::ConvexHull;
use geom::{Solid, Vec3};
use graph::NodeId;
use keepout::{Clearance, KeepOut, KeepOutClass};
use seoul_core::ElementRows;
use seoul_core::consts::forks::FRONT_DEPTH;
use seoul_core::consts::kit_refs::LINE_LIGHT_KIND;
use seoul_core::facts::mouth::MouthTrim;
use seoul_core::keepouts::{self, LINE_FRONT, MOUTH_TRIM};
use seoul_core::rows::Part;
use seoul_core::rows::geometry::{AXIS_CORNER, corners, solid_of};
use seoul_core::rows::names::LIGHT_KIT;
use seoul_core::rows::schema::{Cell, RowKey};
use seoul_core::rows::value::Ref;

use crate::edges::consts::{EdgeKit, LINE_LIGHT_FACE};
use crate::error::RoofError;
use crate::names::rows::component;

/// The edge beam's own components (`seoul_stadium_wall_forks_checks.BEAM_COMPONENTS`).
pub const BEAM_COMPONENTS: [&str; 4] = [
    component::EDGE_BEAM,
    component::EDGE_CORE,
    component::END_PLATE,
    component::SPRINGER,
];

/// A box row's corner count, by `seoul_rows.corners`.
const BOX_CORNERS: usize = 8;
/// A box face's corner count.
const FACE_CORNERS: usize = 4;
/// `line-front`'s growth past its solid: none, the solid is built swept `FRONT_DEPTH` down.
const SWEPT: f64 = 0.0;

/// What one of the mouth model's rows is.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Kind {
    /// The edge beam.
    Beam,
    /// A light-line strip.
    Line,
    /// A glow wedge or pad at a line bend.
    LineFill,
    /// An uplight's housing.
    Housing,
}

/// A row's kind by its component; `None` for a component a mouth doesn't lay.
fn kind(comp: &str) -> Option<Kind> {
    if BEAM_COMPONENTS.contains(&comp) {
        return Some(Kind::Beam);
    }
    match comp {
        c if c == component::LIGHT_LINE => Some(Kind::Line),
        c if c == component::LIGHT_FILL => Some(Kind::LineFill),
        c if c == component::UPLIGHT => Some(Kind::Housing),
        _ => None,
    }
}

/// A mouth's trim and the keep-outs it adds after the node's `structure` entries (module doc).
#[derive(Clone, Debug)]
pub struct Trimmed {
    /// The fact.
    pub trim: MouthTrim,
    /// The `mouth-trim` entries, then the `line-front` entries.
    pub keep_outs: Vec<KeepOut>,
}

/// The mouth's model in `rows`, as its parts refer to it.
fn model_ref(rows: &ElementRows, name: &str) -> Result<Ref, RoofError> {
    let at = rows
        .models
        .iter()
        .position(|m| m.name == name)
        .ok_or(RoofError::Fact("a mouth's trim: its model isn't among the element's"))?;
    Ok(Ref::Local(
        u32::try_from(at + 1).map_err(|_| RoofError::Fact("a mouth's trim: a model number"))?,
    ))
}

/// The parts (1-based) carrying a Soffit line light on their lit face (`LINE_LIGHT_KIND`, `LINE_LIGHT_FACE`).
fn soffit_parts(rows: &ElementRows) -> Vec<u32> {
    let class = format!("{LIGHT_KIT}{LINE_LIGHT_KIND}");
    rows.rows(RowKey::Lights)
        .iter()
        .filter_map(|l| match (l.first(), l.get(1), l.get(2)) {
            (Some(Cell::Ref(Ref::Local(i))), Some(Cell::Str(c)), Some(Cell::Str(face)))
                if *c == class && face == LINE_LIGHT_FACE =>
            {
                Some(*i)
            }
            _ => None,
        })
        .collect()
}

/// `lowest_face`: a box row's face whose outward normal points most down, its four corners.
fn lowest_face(part: &Part) -> Result<Vec<Vec3>, RoofError> {
    let pts = corners(part);
    if pts.len() != BOX_CORNERS {
        return Err(RoofError::Fact("a mouth's trim: a lit strip that isn't a box"));
    }
    let centre = pts.iter().fold(Vec3::ZERO, |a, &p| a + p) * (1.0 / BOX_CORNERS as f64);
    let mut best: Option<(f64, Vec<Vec3>)> = None;
    for bit in AXIS_CORNER {
        for side in [false, true] {
            let face: Vec<Vec3> = (0..BOX_CORNERS)
                .filter(|c| (c & bit != 0) == side)
                .map(|c| pts[c])
                .collect();
            let mid = face.iter().fold(Vec3::ZERO, |a, &p| a + p) * (1.0 / FACE_CORNERS as f64);
            let down = (mid - centre).normalise().map_err(RoofError::Geom)?.z;
            if best.as_ref().is_none_or(|(b, _)| down < *b) {
                best = Some((down, face));
            }
        }
    }
    best.map(|(_, f)| f)
        .ok_or(RoofError::Fact("a mouth's trim: a lit strip with no face"))
}

/// `below(lowest_face(..), FRONT_DEPTH)`: the space under a lit strip's lit face, within its own plan.
pub fn front(part: &Part) -> Result<Solid, RoofError> {
    let face = lowest_face(part)?;
    let mut pts = face.clone();
    pts.extend(face.iter().map(|p| Vec3::new(p.x, p.y, p.z - FRONT_DEPTH)));
    Ok(Solid::Hull(ConvexHull::from_points(&pts).map_err(RoofError::Geom)?))
}

/// A cross-section class and its clearance named by `seoul_core::keepouts`' row, of value `value`.
fn core_class(name: &str, value: f64) -> Result<(KeepOutClass, Clearance), RoofError> {
    let row = keepouts::row(name).ok_or_else(|| RoofError::Name(format!("no keep-out class {name:?}")))?;
    Ok((KeepOutClass::new(row.class)?, Clearance::new(row.clearance, value)?))
}

/// The keep-outs of `solids`, owned by `owner`, of class `name` grown by `value`.
fn reserve(owner: &NodeId, name: &str, value: f64, solids: &[Solid]) -> Result<Vec<KeepOut>, RoofError> {
    let (class, clearance) = core_class(name, value)?;
    solids
        .iter()
        .map(|s| Ok(KeepOut::inflated(owner.clone(), class.clone(), s, clearance.clone())?))
        .collect()
}

/// Mouth `k`'s trim from its model `model`'s rows in `rows` (the node's whole rows, its `structure` entries one a part),
/// and the keep-outs `owner` adds for it (module doc).
pub fn trim(owner: &NodeId, rows: &ElementRows, model: &str, k: u32, kit: &EdgeKit) -> Result<Trimmed, RoofError> {
    let mine = model_ref(rows, model)?;
    let lit = soffit_parts(rows);
    let mut t = MouthTrim {
        k,
        line: Vec::new(),
        line_fill: Vec::new(),
        housings: Vec::new(),
        beam: Vec::new(),
        soffit_lit: Vec::new(),
    };
    let mut fronts = Vec::new();
    for (i, p) in rows.parts.iter().enumerate().filter(|(_, p)| p.model == mine) {
        let comp = p
            .meta
            .checked_sub(1)
            .and_then(|m| rows.meta.get(m as usize))
            .map(|m| m.component.as_str())
            .ok_or(RoofError::Fact("a mouth's trim: a row without its meta"))?;
        match kind(comp).ok_or(RoofError::Fact("a mouth's trim: a row neither beam nor trim"))? {
            Kind::Beam => t.beam.push(i),
            Kind::Line => {
                if lit.iter().any(|&n| n as usize == i + 1) {
                    t.soffit_lit.push(t.line.len());
                    fronts.push(front(p)?);
                }
                t.line.push(solid_of(p)?);
            }
            Kind::LineFill => t.line_fill.push(solid_of(p)?),
            Kind::Housing => t.housings.push(solid_of(p)?),
        }
    }
    let solids: Vec<Solid> = [&t.line, &t.line_fill, &t.housings]
        .into_iter()
        .flatten()
        .cloned()
        .collect();
    let mut keep_outs = reserve(owner, MOUTH_TRIM, kit.line_reveal(), &solids)?;
    keep_outs.extend(reserve(owner, LINE_FRONT, SWEPT, &fronts)?);
    Ok(Trimmed { trim: t, keep_outs })
}
