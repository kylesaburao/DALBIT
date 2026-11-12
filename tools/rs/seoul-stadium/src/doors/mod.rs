//! The tower joints' closure and its doors (brief 64 items 30.1 and 34.4), appended to the committed Stadium pages.
//! Every existing row, model index and show byte stays as it is.
//!
//! - [`spec`]: the values (the doored exits', cited by line) and the three joints' openings;
//! - [`closure`]: the glazing line's runs, the openings' frames and the infill glass;
//! - [`leaves`]: the parked stacks, the `DoorLeaf` models and their head tracks;
//! - [`page`]: the committed pages read (`luaupage`, byte-exact round trip), the closure's own rows stripped, and
//!   the pages rendered; [`append`]: the new rows encoded after every existing row;
//! - [`checks`]: `stadium.door_leaves`, `stadium.door_gate_point` and the Stadium's part of `core.show-data-identical`,
//!   run on the pages as written.
//!
//! [`build`] writes the closure as one element and [`compacted`] compacts it as the pages are compacted. Its parts go into the opening's existing model (an exit's `ExitNN`,
//! the gallery's `GalleryX`, the infill in `GalleryX`), or into a new `DoorLeaf` model under it. Every part's Meta is
//! `house.stadium.joint_closure.<n>`, its placement the model it is in, so [`page`] knows the closure's rows by
//! their Meta and DoorLeaf models.

pub mod append;
pub mod checks;
pub mod closure;
pub mod leaves;
pub mod page;
pub mod spec;

use std::collections::BTreeSet;
use std::fmt;

use seoul_core::compact::{Spec, compact};
use seoul_core::finishes::{Finishes, Opaque};
use seoul_core::rows::Ref;
use seoul_core::rows::house::house_id;
use seoul_core::rows::writer::ElementWriter;
use seoul_core::{ElementId, ElementRows, Frames, SeoulError};

use crate::names::doors::{CLOSURE_ELEMENT_KEY, CLOSURE_KIND, CLOSURE_ROLE, PAGE_ELEMENT_KEY, PAGE_KIND};
use crate::names::rows::group::STADIUM;
use closure::Out;

/// The section key.
pub const SECTION: &str = "Stadium";
/// The checks' tier table, from the repo's root (seoul-facades' `TIER_TABLE` names the same file).
pub const TIER_TABLE: &str = "tools/rs/checks/tables/seoul.tiers";
/// The Stadium's pages' folder, from the repo's root.
pub const PAGES_DIR: &str = "studio/context";

/// What went wrong.
#[derive(Debug)]
pub enum DoorsError {
    /// seoul-core failed (a row, a decode, the frames).
    Core(SeoulError),
    /// A page failed to read, resolve or render.
    Page(luaupage::Error),
    /// Kit failed.
    Kit(kit::KitError),
    /// The checks' table or report failed.
    Check(::checks::Error),
    /// A file failed.
    Io(String),
    /// A value the pages or the plan don't hold as expected.
    Value(String),
}

impl fmt::Display for DoorsError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Core(e) => write!(f, "seoul-core: {e}"),
            Self::Page(e) => write!(f, "page: {e}"),
            Self::Kit(e) => write!(f, "kit: {e}"),
            Self::Check(e) => write!(f, "checks: {e}"),
            Self::Io(e) | Self::Value(e) => f.write_str(e),
        }
    }
}

impl std::error::Error for DoorsError {}

impl From<SeoulError> for DoorsError {
    fn from(e: SeoulError) -> Self {
        Self::Core(e)
    }
}

impl From<luaupage::Error> for DoorsError {
    fn from(e: luaupage::Error) -> Self {
        Self::Page(e)
    }
}

impl From<kit::KitError> for DoorsError {
    fn from(e: kit::KitError) -> Self {
        Self::Kit(e)
    }
}

impl From<::checks::Error> for DoorsError {
    fn from(e: ::checks::Error) -> Self {
        Self::Check(e)
    }
}

/// The closure's element id, `seoul.stadium.doors.closure`.
pub fn element_id() -> Result<ElementId, DoorsError> {
    Ok(ElementId::of(
        &seoul_core::decode::section_segment(SECTION),
        CLOSURE_KIND,
        CLOSURE_ELEMENT_KEY,
    )?)
}

/// The committed page's stand-in element, `seoul.stadium.page.committed`: a [`Ref::Foreign`] to it names an existing
/// row by its index on the page.
pub fn page_id() -> Result<ElementId, DoorsError> {
    Ok(ElementId::of(
        &seoul_core::decode::section_segment(SECTION),
        PAGE_KIND,
        PAGE_ELEMENT_KEY,
    )?)
}

/// The closure as one element's rows, `model_of(name)` giving an existing model's index on the page.
pub fn build(ctx: &Frames, model_of: &dyn Fn(&str) -> Option<u32>) -> Result<ElementRows, DoorsError> {
    let page = page_id()?;
    let existing = |name: &str| -> Result<Ref, DoorsError> {
        let i = model_of(name).ok_or_else(|| DoorsError::Value(format!("the Stadium page has no model {name}")))?;
        Ok(Ref::Foreign(page.clone(), i))
    };
    let joints = spec::joints(ctx).ok_or_else(|| DoorsError::Value("a joint has no exit at an offset".to_owned()))?;
    let mut w = ElementWriter::new(element_id()?);
    for joint in &joints {
        let id = house_id(STADIUM, CLOSURE_ROLE, joint.n);
        let gallery = existing(joint.gallery.key)?;
        for (i, op) in joint.openings.iter().enumerate() {
            if let Some(cw) = i.checked_sub(1).and_then(|k| joint.openings.get(k)) {
                let meta = w.meta(&id, STADIUM, CLOSURE_ROLE, joint.gallery.key)?;
                closure::infill(
                    &mut Out {
                        w: &mut w,
                        ctx,
                        model: gallery.clone(),
                        meta,
                    },
                    joint,
                    cw,
                    op,
                )?;
            }
            let model = existing(&op.key)?;
            let meta = w.meta(&id, STADIUM, CLOSURE_ROLE, &op.key)?;
            let mut o = Out {
                w: &mut w,
                ctx,
                model: model.clone(),
                meta,
            };
            closure::frame(&mut o, op)?;
            leaves::doors(&mut o, op, &model)?;
        }
    }
    Ok(w.finish())
}

/// The closure's rows compacted as the Stadium's pages are (`seoul_rows_compact`, per element): touching boxes of one
/// finish join and duplicates and hidden rows go. The `DoorLeaf` models move at runtime, so their parts are kept as
/// they are.
pub fn compacted(rows: &ElementRows, finishes: &Finishes) -> Result<ElementRows, DoorsError> {
    let opaque = Opaque::for_rows(finishes, rows).map_err(|e| DoorsError::Value(e.to_string()))?;
    let moving = (1..=rows.models.len())
        .map(|i| {
            u32::try_from(i)
                .map(Ref::Local)
                .map_err(|_| DoorsError::Value("too many models".to_owned()))
        })
        .collect::<Result<BTreeSet<Ref>, DoorsError>>()?;
    let spec = Spec {
        opaque: &|f| opaque.is_opaque(f),
        keep_components: BTreeSet::new(),
        extra_refs: Vec::new(),
        moving,
    };
    Ok(compact(rows, &spec)?.rows)
}
