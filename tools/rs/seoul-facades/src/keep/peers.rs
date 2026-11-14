//! The peer sections' committed pages as the keep-outs read them ([`PeerPages`]): the Roof's rows as solids, the
//! Stadium's drum top and each joint's head ([`joint_heads`]), Production's rig rings and show fixtures, each read through `luaupage::read_tree` from the
//! section module (`SeoulPlan<Section>.luau`) and the pages it requires.
//!
//! TODO(peers2): a local mirror of `seoul-roof`'s peer reader (`peers::source::PageTree::read`, `peers::rows::solid_of`,
//! `peers::tables::{rig, fixtures}`, `peers::value::At`), which a section crate can't depend on; it goes when the
//! reader moves to `seoul-core` (b5's `seoul_core::peers`, branch `b5r-62-peers2`). [`Ring`] mirrors
//! `seoul_core::facts::RigRing` with the fields b3's `ring_solids` reads that the fact lacks (`Centre`, `ZMin`,
//! `Segments`), and [`RING_PHASE`] the production constant, until `seoul_core` carries them. Every mirror the
//! keep-outs use is in this module, so the swap is one change here.

use std::collections::BTreeMap;
use std::path::Path;

use geom::solid::{Block, Wedge};
use geom::{Frame, Solid, Vec2, Vec3};
use luaupage::resolve::MODULE_EXT;
use luaupage::{Map, Value, read_tree};
use seoul_core::assemble::section_module;
use seoul_core::decode::decode_section;
use seoul_core::facts::Fixture;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::geometry::frame;
use seoul_core::rows::{Part, Ref, Shape};

use crate::keep::error::{KeepError, Result};

/// The first polygon corner's plan angle about a ring's centre, degrees (`RING_PHASE`,
/// `studio/context/seoul_production_rig.py:203`).
pub const RING_PHASE: f64 = 0.0;

/// The Roof section's key (`seoul_plan.SECTIONS`).
pub const ROOF: &str = "Roof";
/// The Stadium section's key.
pub const STADIUM: &str = "Stadium";
/// Production's section key.
pub const PRODUCTION: &str = "Production";

/// The page keys read (`SeoulPlanStadium.luau`'s `interfaces`, `SeoulPlanProduction.luau`'s `Rig` and `Fixtures`, as
/// `seoul_production_rig` writes them).
pub mod key {
    /// The Stadium's interface values.
    pub const INTERFACES: &str = "interfaces";
    /// The drum's top, studs above the street (`interfaces.drumTop`, `seoul_roof.drum_top`).
    pub const DRUM_TOP: &str = "drumTop";
    /// Production's rig tables.
    pub const RIG: &str = "Rig";
    /// The rig's rings.
    pub const RINGS: &str = "Rings";
    /// Production's show fixtures.
    pub const FIXTURES: &str = "Fixtures";
    /// An Id.
    pub const ID: &str = "Id";
    /// A ring's centre (plan).
    pub const CENTRE: &str = "Centre";
    /// A ring's inner radius.
    pub const INNER_R: &str = "InnerR";
    /// Its outer radius.
    pub const OUTER_R: &str = "OuterR";
    /// Its bottom.
    pub const Z_MIN: &str = "ZMin";
    /// Its top.
    pub const Z_MAX: &str = "ZMax";
    /// Its polygon's side count.
    pub const SEGMENTS: &str = "Segments";
    /// A fixture's position.
    pub const POSITION: &str = "Position";
    /// A fixture's size.
    pub const SIZE: &str = "Size";
    /// A tower's joint block's Model's name: this prefix, the tower's key, then [`JOINT_BLOCK_FIRST`]
    /// (`seoul_stadium_joint_block`'s block, numbered by `seoul_towerkit_sink`).
    pub const JOINT_BLOCK: &str = "JointBlock";
    /// The first block's suffix.
    pub const JOINT_BLOCK_FIRST: &str = "_1";
    /// A point's coordinates by name.
    pub const XYZ: [&str; 3] = ["x", "y", "z"];
}

/// A rig ring (Production's `Rig.Rings` row): a polygon of `segments` sides about `centre`, each facet the prism
/// between its inner and outer lines (the radii are the facet's middle radii) from `z_min` to `z_max`.
#[derive(Clone, Debug, PartialEq)]
pub struct Ring {
    /// Its Id.
    pub id: String,
    /// Its centre (plan).
    pub centre: Vec2,
    /// Its inner radius.
    pub inner_r: f64,
    /// Its outer radius.
    pub outer_r: f64,
    /// Its bottom.
    pub z_min: f64,
    /// Its top.
    pub z_max: f64,
    /// Its side count.
    pub segments: u32,
}

/// The peers the keep-outs read.
#[derive(Clone, Debug, PartialEq)]
pub struct PeerPages {
    /// The Roof's rows as solids, in page order.
    pub roof: Vec<Solid>,
    /// The drum's top (the drum volume's ceiling where no Roof row stands over a point).
    pub drum_top: f64,
    /// Production's rings.
    pub rings: Vec<Ring>,
    /// Production's fixtures.
    pub fixtures: Vec<Fixture>,
    /// Each tower's joint head ([`joint_heads`]).
    pub joint_heads: BTreeMap<TowerKey, f64>,
}

impl PeerPages {
    /// Reads the three sections' pages from `folder` (`studio/context`).
    pub fn read(folder: &Path) -> Result<Self> {
        let roof = section(folder, ROOF)?;
        let stadium = section(folder, STADIUM)?;
        let production = section(folder, PRODUCTION)?;
        let decoded = decode_section(ROOF, &roof)?;
        let roof = decoded.rows.parts.iter().map(solid_of).collect::<Result<Vec<_>>>()?;
        let joint_heads = joint_heads(&decode_section(STADIUM, &stadium)?.rows)?;
        let at = At(STADIUM);
        let interfaces = at.map(at.get(&stadium, key::INTERFACES, "")?, key::INTERFACES)?;
        let drum_top = at.number(at.get(interfaces, key::DRUM_TOP, key::INTERFACES)?, key::DRUM_TOP)?;
        let at = At(PRODUCTION);
        let rings = match production.get(key::RIG) {
            Some(rig) => {
                let rig = at.map(rig, key::RIG)?;
                at.list(rig.get(key::RINGS), key::RINGS)?
                    .iter()
                    .enumerate()
                    .map(|(i, r)| ring(at, r, &format!("{}.{}[{}]", key::RIG, key::RINGS, i + 1)))
                    .collect::<Result<Vec<_>>>()?
            }
            None => Vec::new(),
        };
        let fixtures = at
            .list(production.get(key::FIXTURES), key::FIXTURES)?
            .iter()
            .enumerate()
            .map(|(i, f)| fixture(at, f, &format!("{}[{}]", key::FIXTURES, i + 1)))
            .collect::<Result<Vec<_>>>()?;
        Ok(Self {
            roof,
            drum_top,
            rings,
            fixtures,
            joint_heads,
        })
    }
}

/// Each tower's joint head, from the Stadium's rows `rows`: the foot of its joint block (the parts of its Model
/// `JointBlock<Tower>_1`), the passage's lintel over the drum's opening (`seoul_stadium_joint_block.block_z`: the
/// opening's head, `JOINT_HEAD`, and its frame, `OPENING_FRAME`, which stands in the glazing line, so the glazed
/// closure's face is the stadium's wall up to the lintel). An error naming the Model when a tower's is missing or holds
/// no part.
///
/// TODO(b5): read `seoul_core::consts::stadium`'s joint head and frame when `seoul-core` carries them.
pub fn joint_heads(rows: &seoul_core::ElementRows) -> Result<BTreeMap<TowerKey, f64>> {
    let at = At(STADIUM);
    let mut out = BTreeMap::new();
    for tower in TowerKey::ALL {
        let name = format!("{}{}{}", key::JOINT_BLOCK, tower.key(), key::JOINT_BLOCK_FIRST);
        let model = rows
            .models
            .iter()
            .position(|m| m.name == name)
            .and_then(|i| u32::try_from(i + 1).ok())
            .ok_or_else(|| at.error(&name, "no such Model"))?;
        let mut foot = f64::INFINITY;
        for p in rows.parts.iter().filter(|p| p.model == Ref::Local(model)) {
            foot = foot.min(solid_of(p)?.aabb()?.min().z);
        }
        if !foot.is_finite() {
            return Err(at.error(&name, "holds no part"));
        }
        out.insert(tower, foot);
    }
    Ok(out)
}

/// A section's table, its requires and paging joins resolved.
fn section(folder: &Path, key: &'static str) -> Result<Map> {
    let path = folder.join(section_module(key)).with_extension(MODULE_EXT);
    match read_tree(&path)? {
        Value::Map(table) => Ok(table),
        _ => Err(At(key).error("", "the section module doesn't return a table of keys")),
    }
}

/// A row's solid (`seoul_roof_checks_solids.solid_of`): a wedge row a wedge, any other row the oriented box of
/// `seoul_rows.corners` (a cylinder's box `sx` long and its least cross size across, a ball's `sx` cube).
pub fn solid_of(part: &Part) -> Result<Solid> {
    shaped(part.shape, frame(part), part.size_f64())
}

/// The solid of a row of `shape` with frame `f` and size `s` ([`solid_of`]'s rule; a lowered `PartRow` takes it too).
pub fn shaped(shape: Shape, f: Frame, s: [f64; 3]) -> Result<Solid> {
    Ok(match shape {
        Shape::Wedge => Solid::Wedge(Wedge::new(f, Vec3::new(s[0], s[1], s[2]))?),
        Shape::Box => Solid::Block(Block::new(f, Vec3::new(s[0], s[1], s[2]))?),
        Shape::Cyl | Shape::Ring => {
            let across = s[1].min(s[2]);
            Solid::Block(Block::new(f, Vec3::new(s[0], across, across))?)
        }
        Shape::Ball => Solid::Block(Block::new(f, Vec3::new(s[0], s[0], s[0]))?),
    })
}

/// One `Rig.Rings` row.
fn ring(at: At, v: &Value, place: &str) -> Result<Ring> {
    let m = at.map(v, place)?;
    let number = |k: &str| at.number(at.get(m, k, place)?, &format!("{place}.{k}"));
    let segments = number(key::SEGMENTS)?;
    if !(segments >= 3.0 && segments.fract() == 0.0 && segments <= f64::from(u32::MAX)) {
        return Err(at.error(
            place,
            &format!("{} {segments} isn't a polygon's side count", key::SEGMENTS),
        ));
    }
    let centre = at.coords(at.get(m, key::CENTRE, place)?, 2, &format!("{place}.{}", key::CENTRE))?;
    Ok(Ring {
        id: at.string(at.get(m, key::ID, place)?, &format!("{place}.{}", key::ID))?,
        centre: Vec2::new(centre[0], centre[1]),
        inner_r: number(key::INNER_R)?,
        outer_r: number(key::OUTER_R)?,
        z_min: number(key::Z_MIN)?,
        z_max: number(key::Z_MAX)?,
        // Checked above: integral and in u32's range.
        #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
        segments: segments as u32,
    })
}

/// One `Fixtures` row.
fn fixture(at: At, v: &Value, place: &str) -> Result<Fixture> {
    let m = at.map(v, place)?;
    let point = |k: &str| -> Result<Vec3> {
        let c = at.coords(at.get(m, k, place)?, 3, &format!("{place}.{k}"))?;
        Ok(Vec3::new(c[0], c[1], c[2]))
    };
    Ok(Fixture {
        id: at.string(at.get(m, key::ID, place)?, &format!("{place}.{}", key::ID))?,
        position: point(key::POSITION)?,
        size: point(key::SIZE)?,
    })
}

/// A reader of one section's values: every miss or wrong shape a [`KeepError::Page`] naming the section and place.
#[derive(Clone, Copy, Debug)]
struct At(&'static str);

impl At {
    fn error(self, place: &str, reason: &str) -> KeepError {
        KeepError::Page {
            section: self.0,
            place: place.to_owned(),
            reason: reason.to_owned(),
        }
    }

    fn get<'v>(self, m: &'v Map, k: &str, place: &str) -> Result<&'v Value> {
        m.get(k).ok_or_else(|| self.error(place, &format!("no {k}")))
    }

    fn map<'v>(self, v: &'v Value, place: &str) -> Result<&'v Map> {
        v.as_map().ok_or_else(|| self.error(place, "isn't a table of keys"))
    }

    /// The value's entries (none for an absent key or the empty table); flat numeric rows as lists of numbers.
    fn list(self, v: Option<&Value>, place: &str) -> Result<Vec<Value>> {
        match v {
            None => Ok(Vec::new()),
            Some(Value::List(items)) => Ok(items.clone()),
            Some(Value::Rows(rows)) => Ok(rows
                .iter()
                .map(|r| Value::List(r.iter().copied().map(Value::Number).collect()))
                .collect()),
            Some(v) if v.is_empty_table() => Ok(Vec::new()),
            Some(_) => Err(self.error(place, "isn't a list")),
        }
    }

    fn number(self, v: &Value, place: &str) -> Result<f64> {
        match v {
            Value::Number(n) => Ok(n.value()),
            _ => Err(self.error(place, "isn't a number")),
        }
    }

    fn string(self, v: &Value, place: &str) -> Result<String> {
        match v {
            Value::Str(s) => Ok(s.clone()),
            _ => Err(self.error(place, "isn't a string")),
        }
    }

    /// A point's `dims` coordinates: a numeric list, or a map of `x`, `y` (and `z`).
    fn coords(self, v: &Value, dims: usize, place: &str) -> Result<Vec<f64>> {
        if let Some(m) = v.as_map() {
            return key::XYZ
                .iter()
                .take(dims)
                .map(|k| self.number(self.get(m, k, place)?, &format!("{place}.{k}")))
                .collect();
        }
        let items = self.list(Some(v), place)?;
        if items.len() != dims {
            return Err(self.error(place, &format!("{} coordinates, not {dims}", items.len())));
        }
        items.iter().map(|x| self.number(x, place)).collect()
    }
}
