//! [`Subject`]: what a check sees: the Site's view (the layer 1 and 2 facts), Kit's `COPLANAR_SET`, the element it runs
//! on and the placers' outputs it reads (its own, or every placer's for a W check and the paving checks that read
//! `Out.surfaces` whole). The tops, bases, paths and parts the checks read come from those outputs, never re-derived.

use geom::Vec3;
use graph::NodeId;
use seoul_core::rows::geometry::corners;

use crate::ElementOut;
use crate::checks::index::RectIndex;
use crate::checks::outcome::SiteOutcome;
use crate::consts::base::layer::L_FRAME;
use crate::error::SiteError;
use crate::facts::{FillFacts, PathLine, PieceRow, Surface};
use crate::primaries::view::SiteView;

/// A placer's output with its id.
pub type Placed = (NodeId, ElementOut<FillFacts>);

/// What a check sees.
#[derive(Clone, Copy, Debug)]
pub struct Subject<'a> {
    /// The Site's view.
    pub view: &'a SiteView,
    /// Kit.Detail's `COPLANAR_SET` (an overlay layer's step, `L(n)`).
    pub set: f64,
    /// The element checked (a W check's own node).
    pub element: &'a NodeId,
    /// The placers' outputs it reads, in `FILL_ORDER`.
    pub placed: &'a [Placed],
}

impl<'a> Subject<'a> {
    /// The element's id text, a check line's element.
    #[must_use]
    pub fn name(&self) -> &str {
        self.element.as_str()
    }

    /// The outcome of check `id` on the element.
    pub fn outcome(&self, id: &str, passed: bool, message: &str) -> Result<SiteOutcome, SiteError> {
        SiteOutcome::new(id, self.name(), passed, message)
    }

    /// The element's own output (a placer's).
    pub fn own(&self) -> Result<&'a ElementOut<FillFacts>, SiteError> {
        self.placed
            .iter()
            .find(|(id, _)| id == self.element)
            .map(|(_, o)| o)
            .ok_or_else(|| SiteError::Name(format!("the check has no output of {}", self.element)))
    }

    /// `L(L_FRAME)`: the top of the kerbs' layer, over which a part may span one of Below's openings.
    #[must_use]
    pub fn frame_top(&self) -> f64 {
        f64::from(L_FRAME) * self.set
    }

    /// Every placer's tops whose kind `keep` takes, as an index (`Index(o.surfaces ...)`).
    pub fn tops(&self, keep: impl Fn(Surface) -> bool) -> Result<RectIndex, SiteError> {
        let rects: Vec<[f64; 5]> = self
            .placed
            .iter()
            .flat_map(|(_, o)| o.facts.tops.iter())
            .filter(|t| keep(t.surface))
            .map(|t| t.rect)
            .collect();
        RectIndex::new(&rects)
    }

    /// Every placer's bases, as an index (`Index(o.bases)`).
    pub fn bases(&self) -> Result<RectIndex, SiteError> {
        let rects: Vec<[f64; 5]> = self
            .placed
            .iter()
            .flat_map(|(_, o)| o.facts.bases.iter().copied())
            .collect();
        RectIndex::new(&rects)
    }

    /// Every placer's paths, in order (`o.paths`).
    pub fn paths(&self) -> impl Iterator<Item = &'a PathLine> {
        self.placed.iter().flat_map(|(_, o)| o.facts.paths.iter())
    }

    /// Every placer's pieces, in order.
    pub fn pieces(&self) -> impl Iterator<Item = &'a PieceRow> {
        self.placed.iter().flat_map(|(_, o)| o.facts.pieces.iter())
    }

    /// The least corner z of every placer's parts (`Lowest`), `None` with no part.
    #[must_use]
    pub fn lowest(&self) -> Option<f64> {
        self.placed
            .iter()
            .flat_map(|(_, o)| o.rows.parts.iter())
            .flat_map(corners)
            .map(|c: Vec3| c.z)
            .reduce(f64::min)
    }
}
