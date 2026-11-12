//! The edges' rows (`seoul_roof_edges._emit_beam`, `_emit_tower`, `_emit_spine`, `_piece_rows`, `_wedge_row` and
//! `seoul_roof_edges_return.cut_rows`), written into one element's writer in the Python's order.

use geom::Vec3;
use seoul_core::consts::RoofDims;
use seoul_core::facts::mouth::StationJoint;
use seoul_core::rows::names::{FINISH_PALETTE, FLAG_DECOR, FLAG_NO_SHADOW, FLAG_STRUCTURAL, LIGHT_KIT};
use seoul_core::rows::value::{Ref, Shape as RowShape, Stream};
use seoul_core::rows::writer::{ElementWriter, LightSpec, PartSpec};

use crate::edges::arrival::Return;
use crate::edges::consts::UPLIGHT_W;
use crate::edges::consts::{CORE_INSET, EdgeKit, LINE_LIGHT_FACE, NO_COLOUR, UPLIGHT_D, UPLIGHT_FACE, UPLIGHT_H};
use crate::edges::error::{EdgesError, Result};
use crate::edges::frames::{BeamEnd, Role, Wedge};
use crate::edges::lights::SpineLights;
use crate::edges::mouth::Mouth;
use crate::edges::tower::{TowerEdge, housing_centre};
use crate::edges::vecs::{angles, dist, unit};
use crate::names::rows::{GROUP, component, numbered_id};
use seoul_core::consts::kit_refs::LINE_LIGHT_KIND;

/// A Kit.Palette swatch's finish key (`rows.FINISH_PALETTE + swatch`).
#[must_use]
pub fn palette(swatch: &str) -> String {
    format!("{FINISH_PALETTE}{swatch}")
}

/// `LOCKED`: the structural flag.
pub(crate) fn locked() -> String {
    FLAG_STRUCTURAL.to_string()
}

/// `GLOW_FLAGS`: decor, no shadow.
fn glow_flags() -> String {
    [FLAG_DECOR, FLAG_NO_SHADOW].iter().collect()
}

/// `TRIM_FLAGS`: decor.
fn trim_flags() -> String {
    FLAG_DECOR.to_string()
}

/// A model's rows' common values: its reference, its name and its sourceId.
#[derive(Clone, Debug)]
pub struct At {
    /// The model.
    pub model: Ref,
    /// Its name (the Meta placement).
    pub name: String,
    /// The sourceId.
    pub sid: String,
}

/// Declares a model (`w.model(name, stream=STREAM_ATOMIC)`) and its rows' common values.
pub fn model(w: &mut ElementWriter, name: &str, sid: String) -> Result<At> {
    let model = w.model(name, Ref::None, Stream::Atomic, Vec::new(), Vec::new(), None)?;
    Ok(At {
        model,
        name: name.to_owned(),
        sid,
    })
}

/// A sourceId `house.roof.<kind>.<n + 1:03>`.
pub fn sid(kind: &str, n: usize) -> Result<String> {
    let n = u32::try_from(n + 1).map_err(|_| EdgesError::Index("a sourceId's number", n))?;
    Ok(numbered_id(kind, n))
}

/// `_member`: a member row from a to b, `section` (across, up).
fn member(
    w: &mut ElementWriter,
    at: &At,
    comp: &str,
    ab: [Vec3; 2],
    section: (f64, f64),
    finish: &str,
    flags: &str,
) -> Result<u32> {
    let meta = w.meta(&at.sid, GROUP, comp, &at.name)?;
    let spec = PartSpec {
        shape: RowShape::Box,
        centre: Vec3::ZERO,
        size: Vec3::ZERO,
        angles: [0.0; 3],
        finish,
        meta,
        flags,
        model: at.model.clone(),
    };
    Ok(w.member(ab[0], ab[1], section.0, section.1, &spec)?)
}

/// `_wedge_row`: a wedge row for the right-triangle prism (the right angle at local (-Y, +Z)).
pub(crate) fn wedge_row(
    w: &mut ElementWriter,
    at: &At,
    comp: &str,
    wd: &Wedge,
    finish: &str,
    flags: &str,
) -> Result<u32> {
    let meta = w.meta(&at.sid, GROUP, comp, &at.name)?;
    let y = unit(wd.u - wd.r, "a wedge's +Y leg")?;
    let z = unit(wd.r - wd.f, "a wedge's -Z leg")?;
    let c = (wd.u + wd.f) * 0.5;
    Ok(w.part(&PartSpec {
        shape: RowShape::Wedge,
        centre: c,
        size: Vec3::new(wd.thick, dist(wd.r, wd.f), dist(wd.r, wd.u)),
        angles: angles(y.cross(z), y),
        finish,
        meta,
        flags,
        model: at.model.clone(),
    })?)
}

/// A kit light on a part.
fn light(w: &mut ElementWriter, part: u32, kind: &str, face: &str) -> Result<()> {
    let class = format!("{LIGHT_KIT}{kind}");
    w.light(
        Ref::Local(part),
        &LightSpec {
            class: &class,
            face,
            range: 0.0,
            angle: 0.0,
            brightness: 0.0,
            colour: NO_COLOUR,
            shadows: false,
            enabled: true,
        },
    )?;
    Ok(())
}

/// What a beam's rows read: a mouth's, or a return's.
pub struct Beam<'a> {
    /// Its ends.
    pub ends: &'a [BeamEnd],
    /// Its oak lengths.
    pub lengths: &'a [[Vec3; 2]],
    /// Its station joints.
    pub joints: &'a [StationJoint],
    /// Its light strips.
    pub strips: &'a [[Vec3; 2]],
    /// Its glow fills.
    pub fills: &'a [Wedge],
    /// The strips carrying a line light.
    pub lit: &'a [usize],
    /// Its housings.
    pub uplights: &'a [[Vec3; 2]],
}

impl<'a> From<&'a Mouth> for Beam<'a> {
    fn from(m: &'a Mouth) -> Self {
        Self {
            ends: &m.ends,
            lengths: &m.lengths,
            joints: &m.joints,
            strips: &m.strips,
            fills: &m.fills,
            lit: &m.lit,
            uplights: &m.uplights,
        }
    }
}

impl<'a> From<&'a Return> for Beam<'a> {
    fn from(r: &'a Return) -> Self {
        Self {
            ends: std::slice::from_ref(&r.end),
            lengths: std::slice::from_ref(&r.length),
            joints: std::slice::from_ref(&r.joint),
            strips: &r.strips,
            fills: &r.fills,
            lit: &r.lit,
            uplights: &r.uplights,
        }
    }
}

/// `_emit_beam`: an edge beam's rows.
pub fn beam_rows(w: &mut ElementWriter, at: &At, m: &Beam<'_>, kit: &EdgeKit) -> Result<()> {
    let (lock, glow, trim) = (locked(), glow_flags(), trim_flags());
    let (oak, fin, glow_finish) = (
        palette(RoofDims::OAK),
        palette(RoofDims::BRONZE),
        palette(RoofDims::GLOW),
    );
    let full = (RoofDims::EDGE_W, RoofDims::EDGE_H);
    let core = (RoofDims::EDGE_W - 2.0 * CORE_INSET, RoofDims::EDGE_H - 2.0 * CORE_INSET);
    for e in m.ends {
        if let Some(cut) = &e.cut {
            crate::edges::pieces::cut_rows(w, at, e, cut, kit)?;
            continue;
        }
        if e.role != Role::Meet {
            member(w, at, component::END_PLATE, e.plate, full, &fin, &lock)?;
        }
        for wd in &e.wedges {
            wedge_row(w, at, component::SPRINGER, wd, &fin, &lock)?;
        }
    }
    for &ab in m.lengths {
        member(w, at, component::EDGE_BEAM, ab, full, &oak, &lock)?;
    }
    for j in m.joints {
        member(w, at, component::EDGE_CORE, j.core, core, &fin, &lock)?;
    }
    let strip = (RoofDims::EDGE_LIGHT_W, RoofDims::EDGE_LIGHT_T);
    for (n, &ab) in m.strips.iter().enumerate() {
        let i = member(w, at, component::LIGHT_LINE, ab, strip, &glow_finish, &glow)?;
        if m.lit.contains(&n) {
            light(w, i, LINE_LIGHT_KIND, LINE_LIGHT_FACE)?;
        }
    }
    for wd in m.fills {
        wedge_row(w, at, component::LIGHT_FILL, wd, &glow_finish, &glow)?;
    }
    for &ab in m.uplights {
        let i = member(w, at, component::UPLIGHT, ab, (UPLIGHT_D, UPLIGHT_H), &fin, &trim)?;
        light(w, i, RoofDims::UPLIGHT_KIND, UPLIGHT_FACE)?;
    }
    Ok(())
}

/// `_emit_tower`: a tower edge's rows.
pub fn tower_rows(w: &mut ElementWriter, at: &At, t: &TowerEdge, kit: &EdgeKit) -> Result<()> {
    let (trim, oak, fin) = (trim_flags(), palette(RoofDims::OAK), palette(RoofDims::BRONZE));
    for run in &t.runs {
        for poly in &run.quads {
            crate::edges::pieces::piece_rows(w, at, component::TOWER_EDGE, poly, (t.z0, t.z1), &oak, kit)?;
        }
        for &(c, yaw) in &run.uplights {
            let meta = w.meta(&at.sid, GROUP, component::UPLIGHT, &at.name)?;
            let i = w.part(&PartSpec {
                shape: RowShape::Box,
                centre: housing_centre(t, c),
                size: Vec3::new(UPLIGHT_W, UPLIGHT_D, UPLIGHT_H),
                angles: [yaw, 0.0, 0.0],
                finish: &fin,
                meta,
                flags: &trim,
                model: at.model.clone(),
            })?;
            light(w, i, RoofDims::UPLIGHT_KIND, UPLIGHT_FACE)?;
        }
    }
    Ok(())
}

/// `_emit_spine`: a spine's uplight rows.
pub fn spine_rows(w: &mut ElementWriter, at: &At, sp: &SpineLights) -> Result<()> {
    let (trim, fin) = (trim_flags(), palette(RoofDims::BRONZE));
    for &ab in &sp.housings {
        let i = member(w, at, component::UPLIGHT, ab, (UPLIGHT_D, UPLIGHT_H), &fin, &trim)?;
        light(w, i, RoofDims::UPLIGHT_KIND, UPLIGHT_FACE)?;
    }
    Ok(())
}
