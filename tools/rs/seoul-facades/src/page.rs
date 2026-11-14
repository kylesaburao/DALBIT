//! The Towers section's pages (the plan's section 10): `studio/context/SeoulPlanTowers.luau` and its numbered pages,
//! under their names today, from the run's elements.
//!
//! - [`element`]: one element's rows (Models, Meta, parts, names, lights, show data, hooks);
//! - [`hooks`]: what rows can't carry and the writer writes for it (the ceiling tiles' tag and Kit.SkyArt's values, a
//!   lift stop's LiftLobby Model and LiftHall zone);
//! - [`extras`]: the section's tables besides the rows (Show, Lifts, Terraces, Facade, FacadeCount);
//! - [`groups`]: the pages' groups of elements, each page's start;
//! - [`files`]: the modules as files, an unused page as an empty table, and the check against what is on disk;
//! - [`diff`]: `--diff`'s per-tower report against the committed pages at a ref;
//! - [`expected`]: `--diff`'s expected diff for the deploy driver, from the two Elements tables;
//! - [`show_plan`]: the clients' plan's `Towers` table (`SeoulShowPlan.luau`'s ArchDomains), spliced into that file;
//! - [`park_plan`]: the SKY GATE park's runtime page (`SkyGateParkPlan.luau`), filled by skygate-sky's package and in
//!   the run's file list only behind its switch, `park_plan::PARK_RUNTIME`.
//!
//! [`pages`] assembles the section (`seoul_core`'s [`Assembly`]: elements in id order, written as self-contained pages,
//! one per group of [`groups`], with their Elements rows, which the section module rejoins) with the extras after its
//! rows. The row lists the Towers write are Models, Parts, Meta, PartNames, PartTags, PartAttrs, Lights and Interiors
//! as the elements fill them (an empty list is absent, as the reader allows); a Seat is a part flagged `S`, not a list
//! of its own.

pub mod diff;
pub mod element;
pub mod expected;
pub mod extras;
pub mod files;
pub mod groups;
pub mod hooks;
pub mod park_plan;
pub mod show_plan;

use luaupage::ModuleText;
use seoul_core::assemble::{Assembly, ElementEntry};

use crate::run::RunOut;
use crate::run::error::Result;
use element::SECTION;

/// The section's written modules and its Elements table.
#[derive(Clone, Debug)]
pub struct Pages {
    /// The section module, then its pages.
    pub modules: Vec<ModuleText>,
    /// The Elements entries.
    pub elements: Vec<ElementEntry>,
}

/// The Towers section's modules from a run (module doc).
pub fn pages(run: &RunOut) -> Result<Pages> {
    let assembly = Assembly::new(SECTION, run.elements.clone())?;
    let extras = extras::extras(run, &assembly)?;
    let written = assembly.write_grouped(&extras, &groups::starts()?)?;
    Ok(Pages {
        modules: written.pages.modules,
        elements: written.elements,
    })
}
