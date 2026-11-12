//! The per-element diff report (design section 1, Stage A and B; package S8c): the built Site page against the
//! committed one through `plandiff`, as a text report and a CSV in plandiff's conventions. Pure: two decoded sections
//! in, two strings out; the caller reads side A before the page writer overwrites it (or from a git ref) and writes
//! the strings ([`TEXT_FILE`], [`CSV_FILE`]).
//!
//! - **Elements.** The page carries no element ids, so both sides group their parts by the oracle's key
//!   ([`oracle::key_of`]: sourceId, component, placement and model family; [`element_of`]). A part with no key is in
//!   [`UNKEYED`]. Each Pieces row is a [`PIECE_MARK`] wedge in its kind's element ([`piece_element`]), its kind the
//!   finish and its seed the flags, so a moved piece is moved, a turned one turned and a redrawn one reflagged.
//! - **Join on**, so a run the Python split across chunk models (its compaction joins inside a chunk only) counts once
//!   on the joined basis, its raw counts beside (s8-notes: chunk-boundary joins).
//! - **Causes** are plandiff's named cases ([`Causes`]): [`NE_STAIR_INPUT`], the box over both sides' north-east
//!   stair head grown by the frame kerb and a joint; [`NE_STAIR_LAWN`], that box's y band across the grounds at the
//!   lawn's height (the lawn's strips the head splits, wherever their centres lie); [`RAMP_NORTH_END`], the band along the ramp opening's north edge
//!   grown the same. A part a page-rounded input moves by a lattice step is under `MOVE_TOL` and `SIZE_TOL`, so it is
//!   not listed; one whose cut the rounding tips is (the ramp's north end). Causes are by place: a change whose part
//!   meets a cause's box carries it, its shift unchecked.
//! - **Stage B**: [`stage_b::TOWER_FOOTPRINTS`], one box per tower over its new and its old footprint grown by
//!   `SETBACK` ([`Causes::footprints`], [`stage_b::footprint_boxes`]); [`stage_b::FRAME_EAST`], one box per moved
//!   edge of the ground's run east, its y grown like the others across the grounds at the lawn's height
//!   ([`Causes::east_edges`], [`stage_b::east_edges`]); and `stage_b`'s region groups.
//! - **Former ACCEPT regions**: one region group ([`FORMER_ACCEPT`]), its elements and boxes the caller's (empty by
//!   default: the Site's Python has no `ACCEPT_*` give-ups).
//! - The text report leads with the [`UNEXPLAINED`] count, the changes in no case and no region group, with each
//!   element's counts of them (the CSV's rows with empty `region` and `cases` list every one), then plandiff's report.

pub mod stage_b;

use std::collections::BTreeSet;
use std::fmt;

use geom::{Aabb3, Vec3};
use plandiff::{Case, Change, Counts, Diff, Options, PlanDiffError, RegionGroup};
use seoul_core::decode::DecodedSection;
use seoul_core::diff_parts::part;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::Part;
use seoul_core::rows::geometry::bounds;

use crate::consts::base::D_FRAME;
use crate::error::SiteError;
use crate::facts::{PieceRow, PlanRect};
use crate::names::ids::NE_STAIR;
use crate::names::rows::{family, key};
use crate::oracle::{OracleKey, key_of, pieces_of};

/// The text report's file name.
pub const TEXT_FILE: &str = "site-diff.txt";
/// The CSV's file name.
pub const CSV_FILE: &str = "site-diff.csv";
/// Side A's label by default.
pub const LABEL_PAGE: &str = "committed SeoulPlanSite.luau";
/// Side B's label by default.
pub const LABEL_BUILT: &str = "seoul-site";
/// The element of a part with no oracle key.
pub const UNKEYED: &str = "unkeyed";
/// The head of a Pieces kind's element (`Pieces tree`).
pub const PIECES_ELEMENT: &str = "Pieces";
/// Joins an element's key fields.
pub const KEY_SEP: &str = " | ";
/// Studs: the side of the wedge a piece stands as (a Pieces row has no solid; the wedge carries its point and yaw).
pub const PIECE_MARK: f64 = 1.0;
/// The region group of the Python's accepted give-ups.
pub const FORMER_ACCEPT: &str = "former ACCEPT regions";
/// The case of Below's north-east stair opening.
pub const NE_STAIR_INPUT: &str = "ne_stair_input";
/// Its description.
const NE_STAIR_WHY: &str = "Below's north-east stair opening is not the one the committed page was laid on \
(rust-site.md section 9): every row it places or cuts moves with it";
/// The case of the lawn's strips across Below's north-east stair's y band.
pub const NE_STAIR_LAWN: &str = "ne_stair_input_lawn";
/// Its description.
const NE_STAIR_LAWN_WHY: &str = "the lawn's strips run east and west across the grounds, and the north-east stair's \
head splits them by its y band: a strip in that band moves with the stair opening wherever its centre lies";
/// The case of the ramp's north end.
pub const RAMP_NORTH_END: &str = "ramp_north_end";
/// Its description.
const RAMP_WHY: &str = "the Python laid the kerbs at the ramp opening's north end on its unrounded y1; the page's \
lattice-rounded opening tips which of them overlap it (S6)";
/// The headline's word.
pub const UNEXPLAINED: &str = "UNEXPLAINED";
/// The notes the head prints for the causes no case carries.
const NOTES: [&str; 2] = [
    "a part a page-rounded input moves by a lattice step is under MOVE_TOL and SIZE_TOL: not listed",
    "chunk-boundary joins: the join is on, so a run the Python split across chunk models counts once (raw beside)",
];

/// What the report needs beyond the two pages: its labels, the facts its causes are boxed by, and the former ACCEPT
/// regions.
#[derive(Clone, Debug, PartialEq)]
pub struct Causes {
    /// Side A's label.
    pub label_page: String,
    /// Side B's label.
    pub label_built: String,
    /// The District's joint (`facts::District::joint`).
    pub joint: f64,
    /// Below's ramp opening (`site.opening.ramp`), when it is on the site.
    pub ramp: Option<PlanRect>,
    /// Each tower's footprint box, new with old, ungrown ([`stage_b::footprint_boxes`]); none before Stage B.
    pub footprints: Vec<(TowerKey, PlanRect)>,
    /// The ground's run east's moved edges, each its case name and y ([`stage_b::east_edges`]); none before Stage B.
    pub east_edges: Vec<(String, f64)>,
    /// The former ACCEPT regions' elements ([`element_of`]'s names).
    pub former_elements: BTreeSet<String>,
    /// Their boxes.
    pub former_boxes: Vec<Aabb3>,
}

impl Causes {
    /// The default labels, no former ACCEPT regions.
    #[must_use]
    pub fn new(joint: f64, ramp: Option<PlanRect>) -> Self {
        Self {
            label_page: LABEL_PAGE.to_owned(),
            label_built: LABEL_BUILT.to_owned(),
            joint,
            ramp,
            footprints: Vec::new(),
            east_edges: Vec::new(),
            former_elements: BTreeSet::new(),
            former_boxes: Vec::new(),
        }
    }

    /// With the towers' footprint boxes (Stage B's case).
    #[must_use]
    pub fn with_footprints(self, footprints: Vec<(TowerKey, PlanRect)>) -> Self {
        Self { footprints, ..self }
    }

    /// With the ground's run east's moved edges (Stage B's [`stage_b::FRAME_EAST`] cases).
    #[must_use]
    pub fn with_east_edges(self, east_edges: Vec<(String, f64)>) -> Self {
        Self { east_edges, ..self }
    }
}

/// The report's error: the page's Pieces didn't read, or the diff failed.
#[derive(Debug)]
pub enum DiffError {
    /// A page didn't hold what the report reads.
    Site(SiteError),
    /// plandiff failed (a part that isn't a solid, a bad box).
    Plan(PlanDiffError),
}

impl fmt::Display for DiffError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Site(e) => write!(f, "site diff: {e}"),
            Self::Plan(e) => write!(f, "site diff: {e}"),
        }
    }
}

impl std::error::Error for DiffError {}

impl From<SiteError> for DiffError {
    fn from(e: SiteError) -> Self {
        Self::Site(e)
    }
}

impl From<PlanDiffError> for DiffError {
    fn from(e: PlanDiffError) -> Self {
        Self::Plan(e)
    }
}

impl From<geom::GeomError> for DiffError {
    fn from(e: geom::GeomError) -> Self {
        Self::Plan(PlanDiffError::Geom(e))
    }
}

/// An oracle key's element: its fields joined by [`KEY_SEP`].
#[must_use]
pub fn element_of(k: &OracleKey) -> String {
    [k.source_id.as_str(), &k.component, &k.placement, &k.family].join(KEY_SEP)
}

/// A Pieces kind's element (`Pieces | tree`).
#[must_use]
pub fn piece_element(kind: &str) -> String {
    [PIECES_ELEMENT, kind].join(KEY_SEP)
}

/// A decoded section's parts, each in its key's element, in Parts order, then its Pieces in page order.
pub fn parts_of(section: &DecodedSection) -> Result<Vec<plandiff::Part>, SiteError> {
    let rows = &section.rows;
    let mut out: Vec<plandiff::Part> = rows
        .parts
        .iter()
        .map(|p| {
            part(
                key_of(rows, p).map_or_else(|| UNKEYED.to_owned(), |k| element_of(&k)),
                p,
            )
        })
        .collect();
    if let Some((_, v)) = section.after.iter().find(|(k, _)| k == key::PIECES) {
        out.extend(pieces_of(v)?.iter().map(piece_part));
    }
    Ok(out)
}

/// A Pieces row as its marker wedge.
fn piece_part(p: &PieceRow) -> plandiff::Part {
    plandiff::Part::from_row(
        piece_element(&p.kind),
        plandiff::Shape::Wedge,
        Vec3::new(p.at[0], p.at[1], p.at[2]),
        Vec3::new(PIECE_MARK, PIECE_MARK, PIECE_MARK),
        geom::RowAngles {
            yaw: p.yaw,
            ..geom::RowAngles::default()
        },
        p.kind.as_str(),
        p.seed.to_string(),
    )
}

/// The built page `built` against the committed `page` (module doc).
pub fn report(page: &DecodedSection, built: &DecodedSection, causes: &Causes) -> Result<SiteDiff, DiffError> {
    let mut regions = vec![RegionGroup {
        name: FORMER_ACCEPT.to_owned(),
        elements: causes.former_elements.clone(),
        boxes: causes.former_boxes.clone(),
    }];
    let all: Vec<Part> = page.rows.parts.iter().chain(&built.rows.parts).cloned().collect();
    if !causes.footprints.is_empty() && !all.is_empty() {
        let whole = bounds(&all).map_err(SiteError::from)?;
        let z = (whole.min().z, whole.max().z);
        regions.extend(stage_b::groups(page, built, D_FRAME + causes.joint, z)?);
    }
    let options = Options {
        label_a: causes.label_page.clone(),
        label_b: causes.label_built.clone(),
        join: true,
        regions,
        cases: cases(page, built, causes)?,
    };
    let diff = plandiff::diff(&parts_of(page)?, &parts_of(built)?, &options)?;
    Ok(SiteDiff { diff })
}

/// The named causes' boxes, each over the section's height (both sides' parts); none when neither side has parts.
fn cases(page: &DecodedSection, built: &DecodedSection, causes: &Causes) -> Result<Vec<Case>, DiffError> {
    let all: Vec<Part> = page.rows.parts.iter().chain(&built.rows.parts).cloned().collect();
    if all.is_empty() {
        return Ok(Vec::new());
    }
    let whole = bounds(&all).map_err(SiteError::from)?;
    let grow = D_FRAME + causes.joint;
    let plan_box = |x0: f64, y0: f64, x1: f64, y1: f64| -> Result<Aabb3, DiffError> {
        let (lo, hi) = (whole.min(), whole.max());
        Ok(Aabb3::new(
            Vec3::new(x0 - grow, y0 - grow, lo.z),
            Vec3::new(x1 + grow, y1 + grow, hi.z),
        )?)
    };
    let mut out = Vec::new();
    let head: Vec<Part> = [page, built]
        .into_iter()
        .flat_map(|s| {
            let rows = &s.rows;
            rows.parts
                .iter()
                .filter(move |p| key_of(rows, p).is_some_and(|k| k.placement == NE_STAIR.name))
        })
        .cloned()
        .collect();
    let lawn: Vec<Part> = [page, built]
        .into_iter()
        .flat_map(|s| {
            let rows = &s.rows;
            rows.parts
                .iter()
                .filter(move |p| key_of(rows, p).is_some_and(|k| k.family == family::LAWN))
        })
        .cloned()
        .collect();
    let lawn_z = if lawn.is_empty() {
        None
    } else {
        let l = bounds(&lawn).map_err(SiteError::from)?;
        Some((l.min().z, l.max().z))
    };
    // A band across the grounds at the lawn's height: the strips a y band splits.
    let lawn_band = |name: &str, why: &str, y0: f64, y1: f64, (z0, z1): (f64, f64)| -> Result<Case, DiffError> {
        let band = plan_box(whole.min().x, y0, whole.max().x, y1)?;
        Ok(Case {
            name: name.to_owned(),
            description: why.to_owned(),
            aabb: Aabb3::new(
                Vec3::new(band.min().x, band.min().y, z0),
                Vec3::new(band.max().x, band.max().y, z1),
            )?,
        })
    };
    if !head.is_empty() {
        let b = bounds(&head).map_err(SiteError::from)?;
        out.push(Case {
            name: NE_STAIR_INPUT.to_owned(),
            description: NE_STAIR_WHY.to_owned(),
            aabb: plan_box(b.min().x, b.min().y, b.max().x, b.max().y)?,
        });
        if let Some(z) = lawn_z {
            out.push(lawn_band(NE_STAIR_LAWN, NE_STAIR_LAWN_WHY, b.min().y, b.max().y, z)?);
        }
    }
    for (t, r) in &causes.footprints {
        let [x0, y0, x1, y1] = stage_b::grown(*r);
        let (lo, hi) = (whole.min(), whole.max());
        out.push(Case {
            name: stage_b::case_name(*t),
            description: stage_b::TOWER_FOOTPRINTS_WHY.to_owned(),
            aabb: Aabb3::new(Vec3::new(x0, y0, lo.z), Vec3::new(x1, y1, hi.z))?,
        });
    }
    if let Some(z) = lawn_z {
        for (name, y) in &causes.east_edges {
            out.push(lawn_band(name, stage_b::FRAME_EAST_WHY, *y, *y, z)?);
        }
    }
    if let Some([x0, _, x1, y1]) = causes.ramp {
        out.push(Case {
            name: RAMP_NORTH_END.to_owned(),
            description: RAMP_WHY.to_owned(),
            aabb: plan_box(x0, y1, x1, y1)?,
        });
    }
    Ok(out)
}

/// The Site's diff: plandiff's, with the unexplained changes first.
#[derive(Clone, Debug, PartialEq)]
pub struct SiteDiff {
    /// plandiff's diff (its options hold the cases and the region group).
    pub diff: Diff,
}

impl SiteDiff {
    /// The changes in no case and no region group, on the report's basis (the joined parts), by element.
    #[must_use]
    pub fn unexplained(&self) -> Vec<&Change> {
        self.diff
            .elements
            .iter()
            .flat_map(|e| e.changes())
            .filter(|c| c.region.is_none() && c.cases.is_empty())
            .collect()
    }

    /// The text report (module doc).
    #[must_use]
    pub fn text(&self) -> String {
        let open = self.unexplained();
        let mut out = vec![format!("site diff: {UNEXPLAINED} {} changes", open.len())];
        for e in &self.diff.elements {
            let mine = Counts::of(open.iter().copied().filter(|c| c.element == e.element));
            if mine.total() > 0 {
                out.push(format!(
                    "  {}: added {} removed {} moved {} turned {} reflagged {}",
                    e.element, mine.added, mine.removed, mine.moved, mine.turned, mine.reflagged
                ));
            }
        }
        out.extend(NOTES.iter().map(|n| format!("note: {n}")));
        let groups = self.diff.options.regions.iter();
        out.extend(
            groups
                .filter_map(|g| stage_b::note(&g.name))
                .map(|n| format!("note: {n}")),
        );
        let mut text = out.join("\n");
        text.push('\n');
        text.push_str(&self.diff.text());
        text
    }

    /// The CSV (plandiff's: its `region` and `cases` columns name each change's group and causes).
    #[must_use]
    pub fn csv(&self) -> String {
        self.diff.csv()
    }
}
