//! A run's boards fitted to S (`seoul_roof_deck_run._fit_run`): each board a chord between its two end lines, each end
//! line through S's point on the run's axis at its cut, lifted along S's normal so S stays under every underside
//! (`FIT_MARGIN / 2` to spare).
//!
//! - Design row C5: two narrow boards (at least `CHAIN_ASPECT` times as long as wide) meeting end to end share their
//!   end line and keep their sides even about the axis; narrowness is read off each board's region on S's tangent plane
//!   at its plan centre at h = 0.
//! - Design row C6: the rise each chord still needs (S over its plane on the `FIT_GRID` grid) is split between its ends
//!   by where S stands highest, a shared end takes the larger of its two, and the run is laid again once. What a board
//!   still needs then lifts its own underside (`under`, never below its plane) and is noted as a run end
//!   ([`RunFit::ends_off`], `deck-run-ends`).
//! - An even board that is a misfit takes its free (uneven) region when that one fits.

use geom::{Vec2, Vec3};
use seoul_roofshell::{ShellData, ShellEval};

use crate::deck::bays::{Bay, POLY_MIN};
use crate::deck::board::{BoardFrame, Ends, Joint, region, strays};
use crate::deck::consts::{DeckRules, Sizes};
use crate::error::RoofError;

/// Half a span: a chord's middle and the share a fit's margin keeps under its underside.
const HALF: f64 = 0.5;

/// One board's fit (`Fit`).
#[derive(Clone, Debug, PartialEq)]
pub struct Fit {
    /// Its frame.
    pub fr: BoardFrame,
    /// Its region in board coordinates (empty: no board).
    pub region: Vec<Vec2>,
    /// Its underside over its plane (a chord's rise still needed, while fitting).
    pub under: f64,
    /// S's stray from its plane.
    pub sag: f64,
    /// S's sharpest bend over it.
    pub bend: f64,
    /// Where along the chord S stands highest (0 its start, 1 its end).
    pub at: f64,
    /// Its sides even about the run's axis.
    pub even: bool,
    /// Its window is the closed form's.
    pub exact: bool,
}

impl Fit {
    fn empty(fr: BoardFrame, even: bool) -> Self {
        Self {
            fr,
            region: Vec::new(),
            under: 0.0,
            sag: 0.0,
            bend: 0.0,
            at: 0.0,
            even,
            exact: true,
        }
    }

    /// Whether it holds a board.
    #[must_use]
    pub fn holds(&self) -> bool {
        self.region.len() >= POLY_MIN
    }

    /// Whether S strays from its plane past the share, the layer's tolerance to spare (`_over`).
    #[must_use]
    pub fn over(&self, sz: &Sizes, rules: &DeckRules) -> bool {
        self.sag > sz.sag - rules.fit_margin()
    }

    /// Whether it strays past the share or lies over a crease of S (`_misfit`).
    #[must_use]
    pub fn misfit(&self, sz: &Sizes, rules: &DeckRules) -> bool {
        self.over(sz, rules) || self.bend > sz.crease
    }

    /// Its region's s and w extents.
    #[must_use]
    pub fn extents(&self) -> (f64, f64) {
        let (mut s0, mut s1, mut w0, mut w1) = (f64::INFINITY, f64::NEG_INFINITY, f64::INFINITY, f64::NEG_INFINITY);
        for p in &self.region {
            (s0, s1, w0, w1) = (s0.min(p.x), s1.max(p.x), w0.min(p.y), w1.max(p.y));
        }
        (s1 - s0, w1 - w0)
    }
}

/// What a run's fit reads: the shell, its bay, the rules and the board's sizes.
#[derive(Clone, Copy)]
pub struct FitCtx<'a> {
    /// The shell.
    pub shell: &'a ShellData,
    /// The bay.
    pub bay: &'a Bay,
    /// The rules.
    pub rules: &'a DeckRules,
    /// The sizes.
    pub sz: &'a Sizes,
}

/// A run's boards fitted (module doc).
#[derive(Clone, Debug, PartialEq)]
pub struct RunFit {
    /// Each board's fit.
    pub fits: Vec<Fit>,
    /// Each board's ends.
    pub ends: Vec<Ends>,
    /// The boards still short of S after the one re-lay (each lifts its own underside): their places in the run and
    /// how far each underside stands off its chord.
    pub ends_off: Vec<(usize, f64)>,
}

/// S's point and normal at a cut.
type Foot = (Vec3, Vec3);

impl FitCtx<'_> {
    fn plan_at(&self, x: f64) -> Vec2 {
        self.bay.mid + self.bay.axis * x
    }

    /// A board's frame on the chord from end point `a` to `b` (`_chord`).
    fn chord(&self, a: Vec3, b: Vec3, x0: f64, x1: f64) -> Result<BoardFrame, RoofError> {
        let c = self.plan_at((x0 + x1) * HALF);
        let t = (b - a).normalise()?;
        let n0 = self.shell.normal(c)?;
        let n = (n0 - t * n0.dot(t)).normalise()?;
        Ok(BoardFrame {
            o: (a + b) * HALF,
            t,
            b: n.cross(t),
            n,
        })
    }

    /// A board's frame flat on S's tangent plane at plan point `c` (`_frame`).
    fn flat(&self, c: Vec2) -> Result<BoardFrame, RoofError> {
        let (n, t, b) = self.shell.frame(c, self.bay.axis)?;
        Ok(BoardFrame {
            o: self.shell.point(c)?,
            t,
            b,
            n,
        })
    }

    /// One board on its frame (`_fit`): its region at h in (0, t), the rise its underside still needs, S's stray and
    /// bend, and where S stands highest along its `length`.
    fn fit(&self, fr: BoardFrame, ends: &Ends, length: f64, even: bool) -> Result<Fit, RoofError> {
        let Some((region, win)) = region(&fr, self.bay, ends, (0.0, self.sz.t), even, self.rules) else {
            return Ok(Fit::empty(fr, even));
        };
        let st = strays(self.shell, &fr, &region, self.rules)?;
        let (mut top_s, mut top, mut lo) = (0.0, f64::NEG_INFINITY, f64::INFINITY);
        for &(s, v) in &st.at {
            if v > top {
                (top_s, top) = (s, v);
            }
            lo = lo.min(v);
        }
        Ok(Fit {
            fr,
            region,
            under: top + self.rules.fit_margin() * HALF,
            sag: top - lo,
            bend: st.bend,
            at: (HALF + top_s / length).clamp(0.0, 1.0),
            even,
            exact: win.exact,
        })
    }

    /// The joints between consecutive boards and each board's ends: a shared end butts about the shared end point, any
    /// other about S's point at its cut, each on the earlier board's direction.
    fn ends(frames: &[BoardFrame], feet: &[Foot], shared_stops: &[Option<Vec3>]) -> Vec<Ends> {
        let n = frames.len();
        let joints: Vec<Joint> = (1..n)
            .map(|k| Joint {
                q: shared_stops[k].unwrap_or(feet[k].0),
                m: frames[k - 1].t,
            })
            .collect();
        (0..n)
            .map(|k| [(k > 0).then(|| joints[k - 1]), (k + 1 < n).then(|| joints[k])])
            .collect()
    }

    /// Whether each board is narrow (design row C5): its region flat on S's tangent plane at its plan centre, at h = 0.
    fn narrow(&self, cuts: &[f64], feet: &[Foot]) -> Result<Vec<bool>, RoofError> {
        let n = cuts.len() - 1;
        let frames = (0..n)
            .map(|k| self.flat(self.plan_at((cuts[k] + cuts[k + 1]) * HALF)))
            .collect::<Result<Vec<_>, _>>()?;
        let ends = Self::ends(&frames, feet, &vec![None; n]);
        Ok((0..n)
            .map(|k| {
                region(&frames[k], self.bay, &ends[k], (0.0, self.sz.t), false, self.rules).is_some_and(|(r, _)| {
                    let f = Fit {
                        region: r,
                        ..Fit::empty(frames[k], false)
                    };
                    let (ls, lw) = f.extents();
                    ls >= self.rules.chain_aspect() * lw
                })
            })
            .collect())
    }

    /// The run's chords with these end lifts: each board's fit and ends.
    fn lay(
        &self,
        cuts: &[f64],
        feet: &[Foot],
        lifts: &[[f64; 2]],
        shared: &[bool],
    ) -> Result<(Vec<Fit>, Vec<Ends>), RoofError> {
        let n = cuts.len() - 1;
        let starts: Vec<Vec3> = (0..n).map(|k| feet[k].0 + feet[k].1 * lifts[k][0]).collect();
        let stops: Vec<Vec3> = (0..n).map(|k| feet[k + 1].0 + feet[k + 1].1 * lifts[k][1]).collect();
        let frames = (0..n)
            .map(|k| self.chord(starts[k], stops[k], cuts[k], cuts[k + 1]))
            .collect::<Result<Vec<_>, _>>()?;
        let shared_stops: Vec<Option<Vec3>> = (0..n).map(|k| (k > 0 && shared[k]).then(|| stops[k - 1])).collect();
        let ends = Self::ends(&frames, feet, &shared_stops);
        let fits = (0..n)
            .map(|k| {
                let even = shared[k] || shared.get(k + 1).copied().unwrap_or(false);
                self.fit(frames[k], &ends[k], (stops[k] - starts[k]).length(), even)
            })
            .collect::<Result<Vec<_>, _>>()?;
        Ok((fits, ends))
    }

    /// How far a chord still under S raises its start and end: its rise split by where S stands highest (`_rise`).
    fn rise(&self, f: &Fit) -> [f64; 2] {
        if !f.holds() || f.under <= self.rules.fit_tol() {
            return [0.0, 0.0];
        }
        let (a, b) = (1.0 - f.at, f.at);
        let k2 = a * a + b * b;
        [f.under * a / k2, f.under * b / k2]
    }

    /// The run's boards on `cuts` (module doc).
    pub fn fit_run(&self, cuts: &[f64]) -> Result<RunFit, RoofError> {
        let n = cuts.len() - 1;
        let feet = cuts
            .iter()
            .map(|&x| {
                let p = self.plan_at(x);
                Ok((self.shell.point(p)?, self.shell.normal(p)?))
            })
            .collect::<Result<Vec<Foot>, RoofError>>()?;
        let narrow = self.narrow(cuts, &feet)?;
        let shared: Vec<bool> = (0..n).map(|k| k > 0 && narrow[k - 1] && narrow[k]).collect();
        let mut lifts = vec![[0.0; 2]; n];
        let (mut fits, mut ends) = self.lay(cuts, &feet, &lifts, &shared)?;
        let mut rise: Vec<[f64; 2]> = fits.iter().map(|f| self.rise(f)).collect();
        for k in (1..n).filter(|&k| shared[k]) {
            let top = rise[k - 1][1].max(rise[k][0]);
            (rise[k - 1][1], rise[k][0]) = (top, top);
        }
        if rise.iter().flatten().any(|&r| r > 0.0) {
            lifts = rise;
            (fits, ends) = self.lay(cuts, &feet, &lifts, &shared)?;
        }
        let fit_tol = self.rules.fit_tol();
        let ends_off = (0..n)
            .filter(|&k| fits[k].holds() && fits[k].under > fit_tol)
            .map(|k| (k, fits[k].under))
            .collect();
        for k in 0..n {
            fits[k].under = fits[k].under.max(0.0);
            if fits[k].even && fits[k].misfit(self.sz, self.rules) {
                let free = self.fit(fits[k].fr, &ends[k], f64::INFINITY, false)?;
                if free.holds() && !free.misfit(self.sz, self.rules) {
                    let f = &mut fits[k];
                    (f.region, f.sag, f.bend, f.even, f.exact) = (free.region, free.sag, free.bend, false, free.exact);
                }
            }
        }
        Ok(RunFit { fits, ends, ends_off })
    }
}
