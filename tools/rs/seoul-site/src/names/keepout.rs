//! The Site's keep-out classes (`docs/detail-notes/64/rust-site.md` section 3), one table: each class, the node kinds
//! that reserve it, the named clearance its solid is grown by (a pointer to the value's one home, never a copy), how
//! its consumers use it ([`Use`]) and the consumers. A consumer's own setback (a piece's reach, a tree's clearance,
//! `clip_fit`'s kerb tolerance) is a constant of the consumer, applied in its rule.

use keepout::KeepOutClass;

use crate::error::SiteError;
use crate::names::kinds;

/// Where a clearance's value lives.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ClearanceSource {
    /// A value on a committed page, by page and key path (`DistrictPlan`'s `PLACES.D.joint_w`).
    Page {
        /// The page's source name (`names::ids::PAGE_*`).
        page: &'static str,
        /// The key path.
        path: &'static [&'static str],
    },
    /// No clearance: contact counts within Kit.Detail's `JOINT_TOL`.
    Contact,
}

/// How a class's consumers use it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Use {
    /// Consumers stay clear of it by its clearance (and their own setback).
    Clear,
    /// Consumers lie inside it (a cover region: the plate's cuts the Site closes from below, the lawn a grove tree
    /// stands on).
    Cover,
}

/// The clearance name of a [`ClearanceSource::Contact`] keep-out.
pub const CONTACT: &str = "CONTACT";
/// The clearance name of the owners' joint gap (`seoul_landscape_base.JOINT`, DistrictPlan's `PLACES.D.joint_w`).
pub const JOINT: &str = "JOINT";
/// `JOINT`'s home on the DistrictPlan page.
pub const JOINT_PATH: [&str; 3] = ["PLACES", "D", "joint_w"];

/// One keep-out class.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct KeepOutRow {
    /// The class name (a `keepout::KeepOutClass`).
    pub class: &'static str,
    /// The node kinds that reserve it.
    pub reserved_by: &'static [&'static str],
    /// The clearance's constant name, as the keep-out carries it.
    pub clearance: &'static str,
    /// Where its value lives.
    pub source: ClearanceSource,
    /// How the consumers use it.
    pub usage: Use,
    /// The consumers (node kinds).
    pub consumers: &'static [&'static str],
}

// The class names.

/// The drum's disc (`Site.drum`, s2's outline at grade).
pub const DRUM: &str = "drum";
/// A tower's footprint, as what stands at grade (`Footprint::parts`, convex).
pub const FOUNDATION: &str = "foundation";
/// A portal column's outline (`Site.columns`).
pub const COLUMN: &str = "column";
/// The district's boulevard, service road (its last leg's band ended short of a head) and the Bamboo Prism's slot
/// grown by SETBACK (`Site.district_boxes`).
pub const DISTRICT: &str = "district";
/// The truck ramp's trench and Below's shafts on the site (`Site.blocks`' long and small blocks).
pub const OPENING: &str = "opening";
/// A service head's box (`Site.head_boxes`).
pub const HEAD: &str = "head";
/// The plate's cuts under the street, which the Site closes from below.
pub const PLATE_CUT: &str = "plate-cut";
/// Every walkable top a fill lays (`Out.surfaces` but the lawn).
pub const PAVED: &str = "paved";
/// The lawn's tops (`Out.surfaces`' lawn).
pub const LAWN: &str = "lawn";

const PAGE_JOINT: ClearanceSource = ClearanceSource::Page {
    page: crate::names::ids::PAGE_DISTRICT,
    path: &JOINT_PATH,
};

/// The fills (layer 3).
pub const FILLS: [&str; 14] = [
    kinds::PLAZA,
    kinds::APRON,
    kinds::ENTRY,
    kinds::FORECOURT,
    kinds::EXIT,
    kinds::WALK,
    kinds::FACE_KERB,
    kinds::FOOTPATH,
    kinds::ENTRANCE_COURT,
    kinds::YARD,
    kinds::SERVICE_HEAD,
    kinds::FRAMES,
    kinds::APPROACH,
    kinds::LAWN,
];
/// Every kind that places a part or piece: the fills and the pieces (layer 4).
pub const PLACERS: [&str; 17] = [
    kinds::PLAZA,
    kinds::APRON,
    kinds::ENTRY,
    kinds::FORECOURT,
    kinds::EXIT,
    kinds::WALK,
    kinds::FACE_KERB,
    kinds::FOOTPATH,
    kinds::ENTRANCE_COURT,
    kinds::YARD,
    kinds::SERVICE_HEAD,
    kinds::FRAMES,
    kinds::APPROACH,
    kinds::LAWN,
    kinds::RING_FURNITURE,
    kinds::PATH_LAMPS,
    kinds::GROVES,
];
/// The fills that lay walkable tops.
const PAVERS: [&str; 13] = [
    kinds::PLAZA,
    kinds::APRON,
    kinds::ENTRY,
    kinds::FORECOURT,
    kinds::EXIT,
    kinds::WALK,
    kinds::FACE_KERB,
    kinds::FOOTPATH,
    kinds::ENTRANCE_COURT,
    kinds::YARD,
    kinds::SERVICE_HEAD,
    kinds::FRAMES,
    kinds::APPROACH,
];

const fn owner(class: &'static str, reserved_by: &'static [&'static str]) -> KeepOutRow {
    KeepOutRow {
        class,
        reserved_by,
        clearance: JOINT,
        source: PAGE_JOINT,
        usage: Use::Clear,
        consumers: &PLACERS,
    }
}

/// The table, one row per class.
pub const KEEP_OUT: [KeepOutRow; 9] = [
    owner(DRUM, &[kinds::DRUM]),
    owner(FOUNDATION, &[kinds::FOOTPRINT]),
    owner(COLUMN, &[kinds::COLUMNS]),
    owner(DISTRICT, &[kinds::FRAME]),
    owner(OPENING, &[kinds::OPENING]),
    owner(HEAD, &[kinds::HEAD]),
    KeepOutRow {
        class: PLATE_CUT,
        reserved_by: &[kinds::PLATE],
        clearance: CONTACT,
        source: ClearanceSource::Contact,
        usage: Use::Cover,
        consumers: &FILLS,
    },
    KeepOutRow {
        class: PAVED,
        reserved_by: &PAVERS,
        clearance: CONTACT,
        source: ClearanceSource::Contact,
        usage: Use::Clear,
        consumers: &[kinds::PATH_LAMPS, kinds::GROVES],
    },
    KeepOutRow {
        class: LAWN,
        reserved_by: &[kinds::LAWN],
        clearance: CONTACT,
        source: ClearanceSource::Contact,
        usage: Use::Cover,
        consumers: &[kinds::GROVES],
    },
];

/// The row of class `name`.
#[must_use]
pub fn row(name: &str) -> Option<&'static KeepOutRow> {
    KEEP_OUT.iter().find(|r| r.class == name)
}

/// The class `name` as a keep-out class; an error when the table has no such class.
pub fn class(name: &str) -> Result<KeepOutClass, SiteError> {
    let r = row(name).ok_or_else(|| SiteError::Name(format!("no keep-out class {name:?}")))?;
    Ok(KeepOutClass::new(r.class)?)
}
