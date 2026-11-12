//! `roof.deck_run.l<k>.p<pass>.b<bay:03>` (`seoul_roof_deck_run.py`): one cover bay's boards (rows
//! `house.roof.deck.<k>.<pass>.<bay:03d>.<board:03d>`, models `Deck<NN>` per element, no keep-outs), lifted over
//! `structure`, `lattice` and `node` and kept under `skin-inner` (`deck::lay`).
//!
//! The run's cuts ([`cut_run`], design row C4 keeps the halving): the bay's extent along its axis in equal boards at
//! most `BOARD_L` long (shorter in a fan's taper, so a board's sides stay over the rib's top), each split in two while
//! S strays from its plane past the share or the gate reads its turn with the next as a corner, and its halves stay at
//! least `BOARD_MIN` long, `SPLIT_ROUNDS` rounds at most.

use graph::{BuildInputs, Node, NodeId};
use keepout::KeepOutSource;
use seoul_core::ElementRows;
use seoul_roofshell::ShellData;
use serde::{Deserialize, Serialize};

use crate::deck::bays::POLY_MIN;
use crate::deck::consts::{BOARD_L, BOARD_MIN, DeckRules, SPLIT_ROUNDS, kit_sources};
use crate::deck::cover::{DeckCover, cover_id};
use crate::deck::fit::{Fit, FitCtx, RunFit};
use crate::deck::joints::corner_turns;
use crate::deck::lay::{BoardFact, LaidBoard, LayCounts, LiftSource, LostBoard, lay_boards};
use crate::element::ElementOut;
use crate::error::RoofError;
use crate::joint::Bar;
use crate::lattice::lines_id;
use crate::names::ids;
use crate::names::keepout::{LATTICE, NODE, SKIN_INNER, STRUCTURE, class};
use crate::names::kinds::{DECK_RUN, Layer};
use crate::names::rows::component::{DECK_BOARD, DECK_BOARD_CUT};
use crate::names::rows::model;
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::shell_id;
use crate::ribs::emit::{LatticeRows, Look};
use crate::ribs::reads::{read, registry};

/// A deck run's place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RunSpec {
    /// The lobe.
    pub lobe: u32,
    /// The pass (fan or strip).
    pub pass: u32,
    /// The cover's bay.
    pub bay: u32,
    /// The keep-out tiles its region touches (`structure`, `lattice`, `node`, `skin-inner`).
    pub tiles: Vec<NodeId>,
}

/// A run's cuts and fits (`CutRun`).
#[derive(Clone, Debug, PartialEq)]
pub struct CutRun {
    /// The cuts along the bay's axis.
    pub cuts: Vec<f64>,
    /// The boards fitted on them.
    pub fit: RunFit,
    /// Boards split for S's curve or the gate's corners.
    pub splits: u32,
}

/// A run's facts (node `roof.deck_run.<key>`'s): its boards as laid, the boards lost at source, the boards still short
/// of S after the one re-lay (`deck-run-ends`) and its counts.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct RunFacts {
    /// The laid boards.
    pub boards: Vec<BoardFact>,
    /// The boards that can't fit (`deck-board-lost`).
    pub lost: Vec<LostBoard>,
    /// The boards whose underside still lifted off its chord after the one re-lay (`deck-run-ends`): each one's place
    /// among the run's cuts and how far.
    pub ends_off: Vec<(usize, f64)>,
    /// Boards split for S's curve or the gate's corners.
    pub splits: u32,
    /// What laying counted.
    pub counts: LayCounts,
}

/// A board as the joints gate reads it: its region's extents on its frame, `t` thick (`_box`).
fn bar_of(f: &Fit, t: f64) -> Bar {
    let (ls, lw) = if f.holds() { f.extents() } else { (0.0, 0.0) };
    Bar::part(f.fr.o, f.fr.t, f.fr.n, ls, lw, t)
}

/// The bay's extent along its axis.
fn extent(ctx: &FitCtx<'_>) -> (f64, f64) {
    let b = ctx.bay;
    b.poly
        .iter()
        .map(|c| b.axis.dot(c.p - b.mid))
        .fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), x| (lo.min(x), hi.max(x)))
}

/// The run's cuts and fits (module doc; `_cut_run`); `None` for a bay with no cover.
pub fn cut_run(ctx: &FitCtx<'_>) -> Result<Option<CutRun>, RoofError> {
    if ctx.bay.poly.len() < POLY_MIN {
        return Ok(None);
    }
    let (x0, x1) = extent(ctx);
    let (sz, rules) = (ctx.sz, ctx.rules);
    let cap = if ctx.bay.taper <= 0.0 {
        BOARD_L
    } else {
        BOARD_L.min((sz.rib_w - rules.seam_w) / 2.0 / ctx.bay.taper)
    };
    let n = ((x1 - x0) / cap).ceil().max(1.0);
    let mut cuts = Vec::new();
    let mut i = 0.0;
    while i <= n {
        cuts.push(x0 + (x1 - x0) * i / n);
        i += 1.0;
    }
    let mut splits = 0;
    for round in 0..=SPLIT_ROUNDS {
        let fit = ctx.fit_run(&cuts)?;
        let bars: Vec<Bar> = fit.fits.iter().map(|f| bar_of(f, sz.t)).collect();
        let longer: Vec<usize> = corner_turns(&bars, rules.joint_aspect, rules.joint_tol)
            .into_iter()
            .map(|k| {
                if cuts[k + 1] - cuts[k] >= cuts[k + 2] - cuts[k + 1] {
                    k
                } else {
                    k + 1
                }
            })
            .collect();
        let split: Vec<usize> = (0..fit.fits.len())
            .filter(|&k| {
                (fit.fits[k].over(sz, rules) || longer.contains(&k)) && (cuts[k + 1] - cuts[k]) / 2.0 >= BOARD_MIN
            })
            .collect();
        if split.is_empty() || round == SPLIT_ROUNDS {
            return Ok(Some(CutRun { cuts, fit, splits }));
        }
        splits += u32::try_from(split.len()).unwrap_or(u32::MAX);
        for &k in split.iter().rev() {
            cuts.insert(k + 1, (cuts[k] + cuts[k + 1]) / 2.0);
        }
    }
    Err(RoofError::Fact("deck run: the split rounds ended without a run"))
}

/// The run's boards laid against `src` (module doc), and its facts.
pub fn deck_run<S: KeepOutSource + ?Sized>(
    ctx: &FitCtx<'_>,
    src: &LiftSource<'_, S>,
) -> Result<(Vec<LaidBoard>, RunFacts), RoofError> {
    let Some(cut) = cut_run(ctx)? else {
        return Ok((Vec::new(), RunFacts::default()));
    };
    let lengths: Vec<f64> = cut.cuts.windows(2).map(|w| w[1] - w[0]).collect();
    let (laid, lost, counts) = lay_boards(ctx, &cut.fit, &lengths, src)?;
    let facts = RunFacts {
        boards: laid.iter().map(|b| b.fact.clone()).collect(),
        lost,
        ends_off: cut.fit.ends_off.clone(),
        splits: cut.splits,
        counts,
    };
    Ok((laid, facts))
}

/// The run's rows: each board's parts under its sourceId, boxes `deck_board`, wedges `deck_board_cut`, oak, locked.
pub fn write_run(id: &NodeId, boards: &[LaidBoard]) -> Result<ElementRows, RoofError> {
    let mut rows = LatticeRows::with_stem(id, model::DECK)?;
    for b in boards {
        for (s, wedge) in &b.parts {
            let (shape, component) = if *wedge {
                (seoul_core::rows::Shape::Wedge, DECK_BOARD_CUT)
            } else {
                (seoul_core::rows::Shape::Box, DECK_BOARD)
            };
            rows.part(shape, s, &b.fact.sid, component, Look::Oak)?;
        }
    }
    Ok(rows.finish())
}

/// `roof.deck_run.<key>`.
pub fn run_id(spec: &RunSpec) -> Result<NodeId, RoofError> {
    ids::roof(DECK_RUN, &ids::run_key(spec.lobe, spec.pass, spec.bay))
}

/// A run's rows (module doc) and its facts [`RunFacts`]; no keep-outs.
pub fn build_run(inputs: &BuildInputs, spec: &RunSpec) -> BuildResult<RunFacts> {
    let cover: ElementOut<DeckCover> = read(inputs, &cover_id(spec.lobe)?)?;
    let shell: ElementOut<ShellData> = read(inputs, &shell_id()?)?;
    let rules = DeckRules::from_inputs(inputs)?;
    let bay = cover
        .facts
        .bays
        .iter()
        .find(|b| b.pass == spec.pass && b.index == spec.bay)
        .ok_or(RoofError::Fact("deck run: its cover has no such bay"))?;
    let reg = registry(inputs, &spec.tiles, &[])?;
    let over = [class(STRUCTURE)?, class(LATTICE)?, class(NODE)?];
    let under = [class(SKIN_INNER)?];
    let sz = rules.sizes();
    let ctx = FitCtx {
        shell: &shell.facts,
        bay,
        rules: &rules,
        sz: &sz,
    };
    let src = LiftSource {
        source: &reg,
        over: &over,
        under: &under,
    };
    let (boards, facts) = deck_run(&ctx, &src)?;
    Ok(ElementOut {
        rows: write_run(&run_id(spec)?, &boards)?,
        keep_outs: Vec::new(),
        facts,
        layout: (),
    })
}

/// `roof.deck_run.<key>`: the lobe's cover, the shell, the lobe's lines, the tiles, then Kit.Detail's values.
pub fn run_node(ctx: &NodeCtx, spec: &RunSpec) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&cover_id(spec.lobe)?)?
        .node(&shell_id()?)?
        .node(&lines_id(spec.lobe)?)?
        .nodes(&spec.tiles)?
        .sources(&kit_sources()?);
    let key = ids::run_key(spec.lobe, spec.pass, spec.bay);
    let spec = spec.clone();
    element_node(ctx, DECK_RUN, &key, inputs, move |i| build_run(i, &spec))
}
