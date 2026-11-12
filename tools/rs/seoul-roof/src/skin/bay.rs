//! A skin bay's lay (the `roof.skin_low` and `roof.skin_high` nodes' pure body): a bay is one rib bay of a lobe, the
//! COURSE_DIV courses between neighbouring first-family ribs (course i in bay `i div COURSE_DIV`); its low element
//! lays the even courses and its high element the odd ones (dims' layers). Each course is laid over the lobe's domain,
//! split at the crest seams, lifted over what [`Lifter`] holds, with its seams' joint strips; the spine caps and the
//! crown cap are laid the same way over the caps' outline.

use geom::Vec2;
use seoul_core::consts::RoofDims;
use seoul_core::facts::shell::ShellData;
use serde::{Deserialize, Serialize};

use crate::error::RoofError;
use crate::skin::capping::{cap_strip, crown_part};
use crate::skin::consts::SkinRules;
use crate::skin::courses::{Course, courses};
use crate::skin::crest::{CrestRules, crest_bars};
use crate::skin::crown::Crown;
use crate::skin::domain::SkinDomain;
use crate::skin::laying::{Cell, Lay, LayOut, lay_strip};
use crate::skin::lift::Lifter;
use crate::skin::part::{SkinPart, StripId};
use crate::skin::seam::Seam;
use crate::skin::strip::Strip;

/// A course's level: even courses low, odd courses high.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum Level {
    /// Even courses, their underside on the boards' line.
    Low,
    /// Odd courses, `high_lift` over the low ones.
    High,
}

impl Level {
    /// Course i's level.
    #[must_use]
    pub const fn of(course: i64) -> Self {
        if course.rem_euclid(2) == 1 {
            Self::High
        } else {
            Self::Low
        }
    }
}

/// Course i's bay: the rib bay it lies in.
#[must_use]
pub fn bay_of(course: i64) -> i64 {
    course.div_euclid(i64::from(RoofDims::COURSE_DIV))
}

/// What every skin element lays with: the shell, the rules, the crown and the crest seams' strip rules.
#[derive(Clone, Copy, Debug)]
pub struct SkinCtx<'a> {
    /// The shell.
    pub shell: &'a ShellData,
    /// The rules.
    pub rules: SkinRules,
    /// The crown and caps.
    pub crown: &'a Crown,
    /// The crest seams' strips (None: no strip, the caps').
    pub crest: Option<CrestRules<'a>>,
}

/// A head joint's opening, with its strip.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct HeadJoint {
    /// The strip.
    pub strip: StripId,
    /// The opening at its farther corners.
    pub opening: f64,
    /// The joint point (plan).
    pub at: Vec2,
}

/// What a skin element laid.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Laid {
    /// The parts, in build order.
    pub parts: Vec<SkinPart>,
    /// The head joints.
    pub joints: Vec<HeadJoint>,
    /// The whole cells.
    pub cells: Vec<Cell>,
    /// Stretches left without a part, each named.
    pub dropped: Vec<String>,
    /// The most any plate lifted.
    pub lifted: f64,
    /// Seam splits laid.
    pub splits: u32,
    /// Seam splits whose strip found no part under an end.
    pub missed: u32,
}

impl Laid {
    /// One strip's lay added, with its crest seams' strips.
    fn add(&mut self, ctx: &SkinCtx, on: (&[Seam], &[Vec2]), strip: &Strip, out: LayOut) -> Result<(), RoofError> {
        let bars = match &ctx.crest {
            Some(c) => crest_bars(ctx.shell, on.0, strip, on.1, &out, c, &mut self.missed)?,
            None => Vec::new(),
        };
        self.splits += u32::try_from(out.splits.len()).map_err(|_| RoofError::Fact("too many seam splits"))?;
        self.joints.extend(out.gaps.iter().map(|g| HeadJoint {
            strip: strip.tag.strip,
            opening: g.opening,
            at: g.at,
        }));
        self.parts.extend(out.parts);
        self.parts.extend(bars);
        self.cells.extend(out.cells);
        self.dropped.extend(out.dropped);
        self.lifted = self.lifted.max(out.lifted);
        Ok(())
    }
}

/// The lobe's courses of one bay and level, numbered on from the domain's `before`.
pub fn bay_courses(domain: &SkinDomain, rules: &SkinRules, bay: i64, level: Level) -> Result<Vec<Course>, RoofError> {
    Ok(courses(domain.lobe, domain.pencils, rules, domain.before)?
        .into_iter()
        .filter(|c| {
            c.strip
                .tag
                .course
                .is_some_and(|i| bay_of(i) == bay && Level::of(i) == level)
        })
        .collect())
}

/// The courses laid over the domain (module doc).
pub fn lay_courses(
    ctx: &SkinCtx,
    domain: &SkinDomain,
    list: &[Course],
    lift: Option<Lifter>,
) -> Result<Laid, RoofError> {
    let mut laid = Laid::default();
    for c in list {
        let lay = Lay {
            shell: ctx.shell,
            rules: ctx.rules,
            joints: &c.joints,
            pick: true,
            crown: ctx.crown,
            seams: &domain.seams,
            lift,
        };
        let mut out = LayOut::default();
        lay_strip(&lay, &mut out, &c.strip, &domain.poly)?;
        laid.add(ctx, (&domain.seams, &domain.poly), &c.strip, out)?;
    }
    Ok(laid)
}

/// Spine `i`'s cap laid over the caps' outline.
pub fn lay_cap(ctx: &SkinCtx, domain: &SkinDomain, i: usize, lift: Option<Lifter>) -> Result<Laid, RoofError> {
    let (strip, cuts) = cap_strip(ctx.crown, &ctx.rules, i)?;
    let lay = Lay {
        shell: ctx.shell,
        rules: ctx.rules,
        joints: &cuts,
        pick: false,
        crown: ctx.crown,
        seams: &[],
        lift,
    };
    let mut out = LayOut::default();
    lay_strip(&lay, &mut out, &strip, &domain.outline)?;
    let mut laid = Laid::default();
    laid.add(ctx, (&[], &domain.outline), &strip, out)?;
    Ok(laid)
}

/// The crown cap.
pub fn lay_crown(ctx: &SkinCtx) -> Result<Laid, RoofError> {
    Ok(Laid {
        parts: vec![crown_part(ctx.shell, ctx.crown, &ctx.rules)?],
        ..Laid::default()
    })
}
