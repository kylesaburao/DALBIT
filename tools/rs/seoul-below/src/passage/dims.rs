//! `seoul_below_corridor_base.dims`: the sizes the corridor builds with (the archive's wall and slab sections, the
//! house values through Kit, the module's named values), and the kit helpers' own house values.

use std::path::Path;

use ::kit::Kit;
use ::kit::Value;
use seoul_core::archive::{Archive, Geometry};
use seoul_core::frames::Frames;

use crate::error::{Result, page, rule};
use crate::house::{DOOR_W_SINGLE, House};
use crate::passage::values::{
    CAB_D, CAB_DOOR_T, EXT_R, EXT_STANDOFF, HANDLE, HOSE_EVERY_M, SEGMENT_TILES, archive, kit as kv,
};

/// Kit.Detail.
const DETAIL: &str = "Detail";
/// `SIGN_FONT`'s name in Kit.Detail.
const SIGN_FONT: &str = "SIGN_FONT";

/// A section's field of an archive beam.
#[derive(Clone, Copy)]
enum Section {
    /// `section_width_m`.
    Width,
    /// `section_height_m`.
    Height,
}

/// `Dims` (`seoul_below_corridor_base.py:122`), with the kit helpers' values the corridor reaches.
#[derive(Clone, Debug, PartialEq)]
pub struct Dims {
    /// `t`: the gallery wall's section (the archive's `service_tunnel_wall`).
    pub t: f64,
    /// `slab_t`: the floor slab's (the archive's `service_tunnel_floor`).
    pub slab_t: f64,
    /// `roof_t`: the buried roof, as thick as the floor slab.
    pub roof_t: f64,
    /// `lining_t`: the ceiling lining, a finish layer.
    pub lining_t: f64,
    /// `door_h`.
    pub door_h: f64,
    /// `door_open_h`: `DOOR_OPENING_H`.
    pub door_open_h: f64,
    /// `door_single`: `DOOR_W_SINGLE`.
    pub door_single: f64,
    /// `finish_t`.
    pub finish_t: f64,
    /// `skirting_h`.
    pub skirting_h: f64,
    /// `skirting_d`.
    pub skirting_d: f64,
    /// `fit_off`.
    pub fit_off: f64,
    /// `casing_w`.
    pub casing_w: f64,
    /// `casing_d`.
    pub casing_d: f64,
    /// `tile`: `LOWER_TILE`.
    pub tile: f64,
    /// `joint`.
    pub joint: f64,
    /// `set`: `COPLANAR_SET`.
    pub set: f64,
    /// `band_w`: the district's paving band.
    pub band_w: f64,
    /// `tray_w`: the kit's `TRAY_W`.
    pub tray_w: f64,
    /// `glow_half`: the glow line's channel, the strip and a lip each side.
    pub glow_half: f64,
    /// `ceiling_clear`: `HWA_CEILING_CLEAR`.
    pub ceiling_clear: f64,
    /// `sign_w`.
    pub sign_w: f64,
    /// `sign_ph`: one row's plate.
    pub sign_ph: f64,
    /// `sign_margin`.
    pub sign_margin: f64,
    /// `segment_len`: `SEGMENT_TILES` tiles.
    pub segment_len: f64,
    /// `light_every`: a light every tile.
    pub light_every: f64,
    /// `hose_every`: `HOSE_EVERY_M` in studs.
    pub hose_every: f64,
    /// `wall_zone`: the depth off each wall face where wall fixtures may stand below `DOOR_H`.
    pub wall_zone: f64,
    /// The kit's `BRASS_LINE` (also `TRAY_RAIL_H`).
    pub brass_line: f64,
    /// `RECESS`.
    pub recess: f64,
    /// `GRATE_BAR`.
    pub grate_bar: f64,
    /// `GRATE_PITCH`.
    pub grate_pitch: f64,
    /// `GRATE_DROP`.
    pub grate_drop: f64,
    /// `BRACKET_T`.
    pub bracket_t: f64,
    /// `HANGER`.
    pub hanger: f64,
    /// `SIGN_T`.
    pub sign_t: f64,
    /// `SIGN_FONT`'s name.
    pub sign_font: String,
    /// The house values the shell's helpers read, with `wall_t` the gallery wall's `t` (`kit.door`'s `wall_t`).
    pub house: House,
}

/// An archive role's first object's beam section, in studs (`_archive_section`).
fn section(arc: &Archive, frames: &Frames, role: &str, field: Section) -> Result<f64> {
    let objs = arc.role(role);
    let first = objs
        .first()
        .ok_or_else(|| page(format!("the archive has no {role}, whose section the corridors use")))?;
    match (&first.geometry, field) {
        (Geometry::Beam { section_width_m, .. }, Section::Width) => Ok(frames.studs(*section_width_m)),
        (Geometry::Beam { section_height_m, .. }, Section::Height) => Ok(frames.studs(*section_height_m)),
        _ => Err(page(format!("{} isn't a beam with a section", first.id))),
    }
}

impl Dims {
    /// `dims(ctx, kit)` (module doc), from Kit, the archive and the frames under `repo`.
    pub fn read(repo: &Path, kit: &Kit, arc: &Archive) -> Result<Self> {
        let frames = Frames::load(repo)?;
        let h = House::read(kit)?;
        let d = |n: &str| kit.number(&[DETAIL, n]);
        let sign_font = match kit.value(&[DETAIL, SIGN_FONT])? {
            Value::Enum(e) => e.name,
            other => return Err(rule(format!("Kit.Detail.SIGN_FONT is a {}", other.type_name()))),
        };
        let t = section(arc, &frames, archive::WALL, Section::Width)?;
        let slab_t = section(arc, &frames, archive::FLOOR, Section::Height)?;
        let (line, leading, margin) = (d("SIGN_LINE")?, d("SIGN_LEADING")?, d("SIGN_MARGIN")?);
        Ok(Self {
            t,
            slab_t,
            roof_t: slab_t,
            lining_t: h.finish_t,
            door_h: h.door_h,
            door_open_h: h.door_opening_h,
            door_single: DOOR_W_SINGLE,
            finish_t: h.finish_t,
            skirting_h: h.skirting_h,
            skirting_d: h.skirting_d,
            fit_off: h.fit_off,
            casing_w: h.casing_w,
            casing_d: h.casing_d,
            tile: h.lower_tile,
            joint: h.joint,
            set: d("COPLANAR_SET")?,
            band_w: kv::BAND_W,
            tray_w: kv::TRAY_W,
            glow_half: h.glow_w / 2.0 + h.downlight_ring,
            ceiling_clear: h.hwa_ceiling_clear,
            sign_w: d("SIGN_W")?,
            sign_ph: line * leading + margin,
            sign_margin: margin,
            segment_len: SEGMENT_TILES * h.lower_tile,
            light_every: h.lower_tile,
            hose_every: frames.studs(HOSE_EVERY_M),
            wall_zone: h.fit_off + (CAB_D + CAB_DOOR_T + HANDLE).max(EXT_STANDOFF + 2.0 * EXT_R),
            brass_line: d("BRASS_LINE")?,
            recess: d("RECESS")?,
            grate_bar: d("GRATE_BAR")?,
            grate_pitch: d("GRATE_PITCH")?,
            grate_drop: d("GRATE_DROP")?,
            bracket_t: d("BRACKET_T")?,
            hanger: d("HANGER")?,
            sign_t: d("SIGN_T")?,
            sign_font,
            house: House { wall_t: t, ..h },
        })
    }
}
