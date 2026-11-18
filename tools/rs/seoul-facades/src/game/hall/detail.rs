//! The hall's fine detail (the user, 2026-11-13, `docs/ops/rules.md` "Building in the place": "the plan/design is the
//! high level, the actual roblox build should have high detail"): what a close look needs beside the table's rows, which
//! fix the layout, counts, finishes and proportions and never move. Each detail is its own class ([`DetailClass`]), in
//! one of the hall's detail layers ([`RANKING`]), placed against the table's rows:
//!
//! - [`joints`]: inset joints in the hall's paving on the grid its courses make (each span between courses parted into
//!   flags near a quarter of the lattice's bay, the facade's four panes a bay), across the courses on the same lines,
//!   and across the kerb border on the facade kerb's own joint and shoe lines;
//! - [`edging`]: under each planted bed's edge stones, a stone down to the bed's foot, so a bed reads as kerbed, not
//!   grass-sided;
//! - [`corridor`]: a steel shoe along each glass guard's foot on its walking side, and a plate at each hanger rod's foot,
//!   under the deck, landing or tread it carries, and at its head, under what it hangs from;
//! - [`stair`]: a nosing on each stair step's front edge.
//!
//! The columns take none: `Structure.megaColumn` is its board bands and the two rings, which the table builds.
//!
//! **Sizes** are read where they are defined: Kit's ([`HallDetailValues`]: `Kit.Hall`, `Kit.Detail.JOINT` and
//! `SHOE_H`), the table's own rows and constants, the facade table's kerb joints and shoes, and `garden_fit`'s nosing.
//! **Finishes** are those of the rows a detail meets: the facade's kerb joint's for a joint, the bed edge's for an
//! edging, the rail's and the rod's for the fixings, the column ring's metal for a nosing.
//!
//! **Placement:** [`details`] lays every part in J's frame from the table's rows, each asserted clear of the keep-outs
//! its host's package reads ([`super::keep::clear`]); each joins its host with a designed meet (an inset strip proud by
//! the coplanar set, a stone under a stone, a plate against a face) and keeps the set off every other row. Each part
//! is placed once, in its first host's element after the rows already there ([`detail_parts`], [`split`]): the beds'
//! edging with the table's rows, in the hall's ranking before the beds, which step behind it as behind the table's
//! own bed edges ([`DetailClass::with_the_rows`]); the rest by [`add`], by their layers in [`RANKING`], against the
//! rows made before the package and the hall's own rows as fixed rows (`game::layers::place_ranked`), standing on the
//! hall's floors (`super::seats_of`). They are decor: none collides.

pub mod corridor;
pub mod edging;
pub mod joints;
pub mod stair;
#[cfg(test)]
mod tests;

use cache::{Fingerprint, FingerprintBuilder};
use geom::Vec3;
use kit::{Kit, KitError};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;

use super::keep::{self, Reader};
use super::keys::ClassId;
use super::pond::PondValues;
use super::status::{Status, status};
use super::table::HallTable;
use super::{HallInputs, HallPart, Source, element_of_key, frame, seats_of, table};
use crate::game::junction::Switch;
use crate::game::layers::{self, DetailLayer};
use crate::game::park::DECOR;
use crate::game::park::solids::Local;
use crate::game::strips::{Axis, Keep};
use crate::game::{GameOut, GameRow, RowFlags};
use crate::lower::solid::Solid;
use crate::lower::{Coplanar, PartRow, Placed, Placement};
use crate::names::named_enum;
use crate::study::PieceTag;
use crate::{FacadeError, Result};

/// The hall detail's ranking of its layers (`game::layers::place_ranked`), placed after the table's rows and against
/// them as fixed rows, so a face that meets a different finish would step one to three sets, not the twenty-odd of the
/// table's own ranking: the joints, thinnest, first; then the steel fixings and the nosings. The beds' edging is not
/// here: it is placed with the table's rows, in the hall's ranking before the beds ([`DetailClass::with_the_rows`]).
pub const RANKING: [DetailLayer; 3] = [DetailLayer::HallJoint, DetailLayer::HallFixing, DetailLayer::HallNosing];

/// Every detail part's role in play: decor, no collision.
pub const FLAGS: RowFlags = DECOR;

/// The hall switch the facade's rows are read with (`game::junction::table::JunctionTable::built_for`): the detail is
/// built only with the hall on.
pub const FACADE: Switch = Switch::On;

/// Why [`details`] fails: a detail's host is not where the table should put it.
pub const NO_HOST: &str = "a hall detail's host row has no row it stands on, hangs from or meets";

named_enum! {
    /// A detail class, in the order [`details`] lays them.
    pub enum DetailClass {
        /// An inset joint in a hall floor slab.
        PaveJoint => "HallPaveJointDetail",
        /// An inset joint across a floor course.
        CourseJoint => "HallCourseJointDetail",
        /// An inset joint across the kerb border.
        BorderJoint => "HallBorderJointDetail",
        /// A planted bed's edge stone set down to the bed's foot.
        BedEdging => "HallBedEdgingDetail",
        /// A glass guard's shoe.
        GuardShoe => "HallGuardShoeDetail",
        /// A hanger rod's foot plate.
        RodFoot => "HallRodFootDetail",
        /// A hanger rod's head plate.
        RodHead => "HallRodHeadDetail",
        /// A stair nosing.
        Nosing => "HallNosingDetail",
    }
}

impl DetailClass {
    /// Whether it is placed with the table's rows rather than after them: the beds' edging, whose face lies in its
    /// bed's side, so the bed, ranked after it in the hall's ranking (`super::classes::RANKING`), steps behind it as it
    /// does behind the table's own bed edges.
    #[must_use]
    pub const fn with_the_rows(self) -> bool {
        matches!(self, Self::BedEdging)
    }

    /// Its layer.
    #[must_use]
    pub const fn layer(self) -> DetailLayer {
        match self {
            Self::PaveJoint | Self::CourseJoint | Self::BorderJoint => DetailLayer::HallJoint,
            Self::BedEdging => DetailLayer::HallEdging,
            Self::GuardShoe | Self::RodFoot | Self::RodHead => DetailLayer::HallFixing,
            Self::Nosing => DetailLayer::HallNosing,
        }
    }
}

/// The fingerprint domain of the detail's Kit values.
const DOMAIN: &str = "seoul-facades.game.hall.detail";
/// `Kit.Hall` and its entries.
const HALL: &str = "Hall";
const PAVE_T: &str = "PaveT";
const JOINT_SINK: &str = "JointSink";
const PAVE_FLAGS: &str = "PaveFlags";
const ROD_PLATE: &str = "RodPlate";
const ROD_PLATE_T: &str = "RodPlateT";
/// `Kit.Hall.Pond` and its entries (`super::pond`).
const POND: &str = "Pond";
const POND_COUNT: &str = "Count";
const POND_RADIUS: &str = "Radius";
const POND_LIFT: &str = "Lift";
/// `Kit.Detail` and the house-wide sizes the hall reuses.
const DETAIL: &str = "Detail";
const JOINT: &str = "JOINT";
const SHOE_H: &str = "SHOE_H";

/// The detail's Kit values, and the pond's ring's (`super::pond`), which `Kit.Hall` holds with them.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct HallDetailValues {
    /// `Kit.Hall.PaveT`: the hall paving's thickness (the table's `K.FLOOR_T`).
    pub pave_t: f64,
    /// `Kit.Hall.JointSink`: how far a joint reaches into what it lies in.
    pub joint_sink: f64,
    /// `Kit.Detail.JOINT`: a paving or course joint's width.
    pub joint_w: f64,
    /// `Kit.Hall.PaveFlags`: the paving flags a lattice bay takes each way.
    pub pave_flags: f64,
    /// `Kit.Detail.SHOE_H`: a glass guard's shoe's height.
    pub shoe_h: f64,
    /// `Kit.Hall.RodPlate`: a rod plate's side.
    pub rod_plate: f64,
    /// `Kit.Hall.RodPlateT`: its thickness.
    pub rod_plate_t: f64,
    /// `Kit.Hall.Pond`: the pond's ring of lights.
    pub pond: PondValues,
}

impl HallDetailValues {
    /// The paths it reads, in field order.
    const PATHS: [&'static [&'static str]; 10] = [
        &[HALL, PAVE_T],
        &[HALL, JOINT_SINK],
        &[DETAIL, JOINT],
        &[HALL, PAVE_FLAGS],
        &[DETAIL, SHOE_H],
        &[HALL, ROD_PLATE],
        &[HALL, ROD_PLATE_T],
        &[HALL, POND, POND_COUNT],
        &[HALL, POND, POND_RADIUS],
        &[HALL, POND, POND_LIFT],
    ];

    /// Reads them from `kit`, with the fingerprint of their text.
    pub fn read(kit: &Kit) -> std::result::Result<(Self, Fingerprint), KitError> {
        let mut v = [0.0; Self::PATHS.len()];
        let mut print = FingerprintBuilder::new(DOMAIN);
        for (k, path) in Self::PATHS.iter().enumerate() {
            v[k] = kit.number(path)?;
            print = print.fingerprint(&kit.fingerprint(path)?);
        }
        let [
            pave_t,
            joint_sink,
            joint_w,
            pave_flags,
            shoe_h,
            rod_plate,
            rod_plate_t,
            count,
            radius,
            lift,
        ] = v;
        let values = Self {
            pave_t,
            joint_sink,
            joint_w,
            pave_flags,
            shoe_h,
            rod_plate,
            rod_plate_t,
            pond: PondValues { count, radius, lift },
        };
        Ok((values, print.finish()))
    }
}

/// One detail part, J's frame: its class, its host rows in [`HallTable::pieces`] (the first the row whose element it
/// joins; the rest the rows it is designed to meet inside), the part and its finish.
#[derive(Clone, Debug, PartialEq)]
pub struct DetailPart {
    /// Its class.
    pub class: DetailClass,
    /// Its hosts.
    pub hosts: Vec<usize>,
    /// The part.
    pub local: Local,
    /// Its finish.
    pub finish: FinishKey,
}

/// What the detail items read: the table, the values, the coplanar set, and every built row as a part.
pub struct Ctx<'a> {
    /// The table.
    pub t: &'a HallTable,
    /// The detail's values.
    pub v: &'a HallDetailValues,
    /// The coplanar set-back's values.
    pub coplanar: Coplanar,
    /// Every built row: its place in the table's pieces and its part.
    pub built: Vec<(usize, Local)>,
}

impl Ctx<'_> {
    /// The built rows of class `class`.
    pub fn of(&self, class: ClassId) -> impl Iterator<Item = &(usize, Local)> {
        self.built
            .iter()
            .filter(move |(row, _)| self.t.pieces[*row].class == class)
    }

    /// The finish of class `class`.
    pub fn finish(&self, class: ClassId) -> Result<FinishKey> {
        Ok(self.t.class(class)?.finish.clone())
    }
}

/// A box square to J's axes: its low and high corners.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Bounds {
    /// The low corner.
    pub lo: [f64; 3],
    /// The high corner.
    pub hi: [f64; 3],
}

impl Bounds {
    /// The box of `l`'s axes and sizes, square to J's axes (a Cylinder as its square prism).
    #[must_use]
    pub fn of(l: &Local) -> Self {
        let c = l.centre.to_array();
        let half: [f64; 3] = std::array::from_fn(|i| {
            (0..3)
                .map(|k| l.axes[k].to_array()[i].abs() * l.size[k] / 2.0)
                .sum::<f64>()
        });
        Self {
            lo: std::array::from_fn(|i| c[i] - half[i]),
            hi: std::array::from_fn(|i| c[i] + half[i]),
        }
    }

    /// The level part from `lo` to `hi`, square to J's axes.
    #[must_use]
    pub fn local(self) -> Local {
        let c = std::array::from_fn::<f64, 3, _>(|i| (self.lo[i] + self.hi[i]) / 2.0);
        Local {
            shape: Shape::Box,
            centre: Vec3::new(c[0], c[1], c[2]),
            axes: [Vec3::X, Vec3::Y, Vec3::Z],
            size: std::array::from_fn(|i| self.hi[i] - self.lo[i]),
        }
    }

    /// Whether the two overlap past `tol` along every axis.
    #[must_use]
    pub fn overlaps(&self, o: &Self, tol: f64) -> bool {
        (0..3).all(|i| self.hi[i].min(o.hi[i]) - self.lo[i].max(o.lo[i]) > tol)
    }

    /// Whether the two footprints (along J's x and z) overlap past `tol`.
    #[must_use]
    pub fn overlaps_plan(&self, o: &Self, tol: f64) -> bool {
        [0, 2]
            .into_iter()
            .all(|i| self.hi[i].min(o.hi[i]) - self.lo[i].max(o.lo[i]) > tol)
    }

    /// Whether the two touch or overlap: within `tol` of one another along every axis.
    #[must_use]
    pub fn meets(&self, o: &Self, tol: f64) -> bool {
        (0..3).all(|i| self.hi[i].min(o.hi[i]) - self.lo[i].max(o.lo[i]) >= -tol)
    }
}

/// The axis of J's frame (0 x, 1 y, 2 z) that `a` lies along, if it lies along one within `tol`.
#[must_use]
pub fn j_axis(a: Vec3, tol: f64) -> Option<usize> {
    let a = a.to_array();
    (0..3).find(|&i| (a[i].abs() - 1.0).abs() <= tol)
}

/// A strip [`crate::game::strips`] made in J's frame, as a part.
#[must_use]
pub fn of_solid(s: &Solid) -> Local {
    Local {
        shape: s.shape,
        centre: s.centre,
        axes: s.axes,
        size: s.size,
    }
}

/// A part as a strip host or keep (`game::strips`), in J's frame.
#[must_use]
pub fn solid_of(l: &Local) -> Solid {
    Solid {
        shape: l.shape,
        centre: l.centre,
        axes: l.axes,
        size: l.size,
    }
}

/// A part a detail keeps the coplanar set clear of (`strips::cut`): its row in the table's pieces (`None` for another
/// detail's part), its bounds and its keep.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Around {
    /// Its row, if a row.
    pub row: Option<usize>,
    /// Its bounds.
    pub bounds: Bounds,
    /// Its keep, the coplanar set clear.
    pub keep: Keep,
}

impl Around {
    /// The part `l` of row `row`, kept the set `set` clear of.
    #[must_use]
    pub fn of(row: Option<usize>, l: &Local, set: f64) -> Self {
        Self {
            row,
            bounds: Bounds::of(l),
            keep: Keep::of_solid(&solid_of(l), set),
        }
    }
}

/// Every built row of the context as an [`Around`].
#[must_use]
pub fn around(ctx: &Ctx<'_>) -> Vec<Around> {
    ctx.built
        .iter()
        .map(|(row, l)| Around::of(Some(*row), l, ctx.coplanar.set))
        .collect()
}

/// The keeps of `all` that `take` takes and that come within `set` of the bounds `b`.
pub fn near(all: &[Around], b: &Bounds, set: f64, take: impl Fn(&Around) -> bool) -> Vec<Keep> {
    all.iter()
        .filter(|a| take(a) && a.bounds.meets(b, set))
        .map(|a| a.keep)
        .collect()
}

/// The strips' axis of a part's axis index (`u`, `v`, `w`).
#[must_use]
pub const fn axis_of(k: usize) -> Axis {
    match k {
        0 => Axis::U,
        1 => Axis::V,
        _ => Axis::W,
    }
}

/// Every built row of `t` as a part, J's frame.
pub fn built(t: &HallTable) -> Vec<(usize, Local)> {
    t.pieces
        .iter()
        .enumerate()
        .filter(|(_, p)| matches!(status(p.class, p.key), Status::Built(_)))
        .map(|(row, p)| (row, frame::piece_local(p)))
        .collect()
}

/// Every detail part of `t` (module doc), in [`DetailClass`]'s order, each asserted clear of the keep-outs its host's
/// package reads.
pub fn details(t: &HallTable, v: &HallDetailValues, coplanar: Coplanar) -> Result<Vec<DetailPart>> {
    let ctx = Ctx {
        t,
        v,
        coplanar,
        built: built(t),
    };
    let mut out = joints::joints(&ctx)?;
    out.extend(edging::edging(&ctx)?);
    out.extend(corridor::corridor(&ctx)?);
    let shoes: Vec<Local> = out
        .iter()
        .filter(|p| p.class == DetailClass::GuardShoe)
        .map(|p| p.local)
        .collect();
    out.extend(stair::nosings(&ctx, &shoes)?);
    for p in &out {
        let host = &t.pieces[p.hosts[0]];
        let Status::Built(package) = status(host.class, host.key) else {
            return Err(FacadeError::Junction(NO_HOST));
        };
        keep::clear(&p.local, Reader::Class(package), &t.keep, coplanar.tol)?;
    }
    Ok(out)
}

/// The detail parts of `t` as the hall's parts on `tower` placed by `place`, each in its first host's element.
pub fn detail_parts(
    t: &HallTable,
    place: &Placement,
    tower: TowerKey,
    v: &HallDetailValues,
    coplanar: Coplanar,
) -> Result<Vec<HallPart>> {
    details(t, v, coplanar)?
        .into_iter()
        .enumerate()
        .map(|(k, p)| {
            Ok(HallPart {
                element: element_of_key(tower, t.pieces[p.hosts[0]].key)?,
                local: p.local,
                solid: frame::local(place, &p.local),
                finish: p.finish,
                layer: p.class.layer(),
                flags: FLAGS,
                source: Source::Detail(k),
            })
        })
        .collect()
}

/// The detail parts `parts` split into those placed with the table's rows ([`DetailClass::with_the_rows`]) and those
/// placed after them ([`add`]).
#[must_use]
pub fn split(parts: Vec<HallPart>) -> (Vec<HallPart>, Vec<HallPart>) {
    parts.into_iter().partition(|p| {
        DetailClass::ALL
            .iter()
            .any(|c| c.with_the_rows() && c.layer() == p.layer)
    })
}

/// The detail parts `parts` (module doc) placed against the rows made before the package and the hall's rows in `out`,
/// and added to `out` in their elements, after the rows there.
pub(super) fn add(out: &mut GameOut, parts: Vec<HallPart>, tag: PieceTag, inputs: &HallInputs<'_>) -> Result<()> {
    let t = table::table()?;
    let mut placed: Vec<Placed> = parts
        .iter()
        .map(|p| Placed {
            element: p.element,
            solid: p.solid,
            finish: p.finish.clone(),
            tag,
        })
        .collect();
    let layers: Vec<DetailLayer> = parts.iter().map(|p| p.layer).collect();
    let mut fixed: Vec<&PartRow> = inputs.fixed.to_vec();
    fixed.extend(out.rows.values().flatten().map(|r| &r.part));
    let seats = seats_of(t, inputs.place)?;
    let (v, min) = (inputs.coplanar, inputs.coplanar.set);
    layers::place_ranked(&mut placed, &layers, &fixed, v, &seats, &RANKING, min)?;
    let mut rows: Vec<(crate::names::ElementId, GameRow)> = Vec::with_capacity(placed.len());
    for (stepped, part) in placed.iter().zip(&parts) {
        rows.push((
            stepped.element,
            GameRow {
                part: PartRow::of_min(&stepped.solid, &stepped.finish, stepped.tag, min)?,
                flags: part.flags,
                name: None,
            },
        ));
    }
    for (element, row) in rows {
        out.rows.entry(element).or_default().push(row);
    }
    Ok(())
}
