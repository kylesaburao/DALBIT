//! One diamond cross piece's try (`seoul_roof_ribs_cross._piece`, `_crosses`): its line from the rib toward its
//! neighbour along the bearing, the holes it makes in the built ribs it crosses (their faces holding those ribs' built
//! solids, never their side planes), and its run from the rib's side to the first rib it crosses after, laid when
//! there is a diamond to fill.

use geom::Vec2;
use keepout::KeepOutSource;
use seoul_core::consts::RoofDims;

use crate::error::RoofError;
use crate::lattice::crossings::RibSpan;
use crate::lattice::lines::Line;
use crate::names::rows::family::CROSS;
use crate::ribs::RibKey;
use crate::ribs::cross_lay::{CROSS_REACH_PITCHES, FAMILY_STRIDE, cross2};
use crate::ribs::cross_lobe::{Builder, CrossTry, LobeRib, Try};
use crate::ribs::face::Face;
use crate::ribs::frames::RibFrames;
use crate::ribs::lay::lay_run;
use crate::ribs::pieces::PartKind;
use crate::ribs::rib::RibLine;
use crate::ribs::runs::{Hole, hole};
use crate::ribs::stations::Run;

impl<S: KeepOutSource + ?Sized> Builder<'_, '_, S> {
    /// The hole a cross line `r` makes in built rib `other`, its faces holding `other`'s built solids there (not its
    /// side planes), when `other` is built where they meet and `r` crosses it (`_crosses`).
    fn hole_in(&self, r: &RibLine, n: usize) -> Result<Option<Hole>, RoofError> {
        let (Some(other), Some(planes)) = (self.ribs.get(n), self.planes.get(n)) else {
            return Ok(None);
        };
        let Some(extent) = other.out.extent else {
            return Ok(None);
        };
        let p = &self.c.parts;
        let Some((lo, hi, f0, f1)) = hole(p.sh, p.rules, r, &other.line, &other.frames.pieces(), extent)? else {
            return Ok(None);
        };
        let od = other.line.d;
        let rel = r.line.a - other.line.line.a;
        let (x0, x1) = (rel.x * od.x + rel.y * od.y, r.d.x * od.x + r.d.y * od.y);
        let (e0, e1) = (x0 + lo * x1, x0 + hi * x1);
        let (a0, a1) = if e1 < e0 { (e1, e0) } else { (e0, e1) };
        let slack = p.rules.slack;
        let mut solids = Vec::new();
        for bp in &other.out.pieces {
            if bp.s0 <= a1 + slack
                && bp.s1 >= a0 - slack
                && let Some(p) = planes.get(bp.part)
            {
                solids.push(p.clone());
            }
        }
        for (part, p) in other.out.parts.iter().zip(planes) {
            if part.kind != PartKind::Piece {
                solids.push(p.clone());
            }
        }
        if solids.is_empty() {
            return Ok(None);
        }
        let with = |f: Face| Face {
            solids: solids.clone(),
            sides: Vec::new(),
            ..f
        };
        let (f0, f1) = (with(f0), with(f1));
        let crosses = f0.near.m.x * f1.near.m.x + f0.near.m.y * f1.near.m.y < 0.0;
        Ok(crosses.then_some((lo, hi, f0, f1)))
    }

    /// One cross piece from `rib` at plan point `x` toward `neighbour` along `bearing` (`_piece`).
    pub(crate) fn piece(
        &mut self,
        rib: &LobeRib<'_>,
        neighbour: &LobeRib<'_>,
        x: Vec2,
        bearing: Vec2,
    ) -> Result<(), RoofError> {
        let nl = &neighbour.line;
        let along = (x.x - nl.line.a.x) * nl.d.x + (x.y - nl.line.a.y) * nl.d.y;
        let r#ref = nl.xy(along.clamp(0.0, nl.length));
        let side = cross2(rib.line.d, r#ref - x);
        let d = if cross2(rib.line.d, bearing) * side > 0.0 {
            bearing
        } else {
            bearing * -1.0
        };
        let length = f64::from(CROSS_REACH_PITCHES) * RoofDims::RIB_PITCH;
        self.index += 1;
        let index = self.index;
        if index >= FAMILY_STRIDE {
            return Err(RoofError::Rib("a lobe holds more cross pieces than FAMILY_STRIDE"));
        }
        let line = Line {
            index: index as usize,
            a: x - d * length,
            b: x + d * length,
            ..rib.line.line
        };
        let r = RibLine {
            family: CROSS,
            pos: index as usize,
            line,
            d,
            length: 2.0 * length,
            ..rib.line.clone()
        };
        let key = RibKey {
            lobe: self.k,
            family: CROSS,
            index,
        };
        let mut holes: Vec<(Hole, usize)> = Vec::new();
        for i in 0..self.ribs.len() {
            if let Some(h) = self.hole_in(&r, i)? {
                holes.push((h, i));
            }
        }
        let me = self
            .ribs
            .iter()
            .position(|o| o.line.family == rib.line.family && o.line.pos == rib.line.pos);
        let own = holes
            .iter()
            .position(|(h, o)| Some(*o) == me && h.0 <= length && length <= h.1);
        let after = own.and_then(|j| {
            let end = holes[j].0.1;
            holes
                .iter()
                .enumerate()
                .filter(|(_, (h, _))| h.0 > end)
                .min_by(|a, b| a.1.0.0.total_cmp(&b.1.0.0))
                .map(|(i, _)| i)
        });
        let (Some(start), Some(end)) = (own, after) else {
            self.out.tries.push(CrossTry {
                index,
                rib: rib.out.rib,
                what: Try::Left,
            });
            return Ok(());
        };
        let (s, e) = (&holes[start].0, &holes[end].0);
        if e.0 - s.1 < self.c.parts.rules.coplanar_set {
            self.out.tries.push(CrossTry {
                index,
                rib: rib.out.rib,
                what: Try::Short,
            });
            return Ok(());
        }
        let (mut first, mut last) = (s.3.clone(), e.2.clone());
        for (i, (h, _)) in holes.iter().enumerate() {
            if i != start && h.0 < s.1 && h.1 > s.0 {
                first = first.merged(&h.3);
            }
            if i != end && h.0 < e.1 && h.1 > e.0 {
                last = last.merged(&h.2);
            }
        }
        let run = Run {
            a: s.1,
            b: e.0,
            start: Some(first),
            end: Some(last),
            inner: Vec::new(),
        };
        let laid = lay_run(&self.c.lobe, &r, &run)?;
        let frames = RibFrames {
            rib: key,
            pos: r.pos,
            span: RibSpan { s0: run.a, s1: run.b },
            runs: vec![laid],
            extent: None,
        };
        self.lay(&frames)?;
        self.out.tries.push(CrossTry {
            index,
            rib: rib.out.rib,
            what: Try::Built,
        });
        Ok(())
    }
}
