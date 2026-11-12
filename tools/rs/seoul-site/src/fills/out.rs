//! The fills' part writer (`seoul_landscape_base.Out`, `seoul_landscape_base.py:434`): [`Out`] writes a fill's boxes
//! ([`Out::part`], with a [`Course`]), flat right wedges ([`Out::wedge`], [`wedge`]), door leaves ([`Out::leaf`]), pieces ([`Out::piece`], [`Out::put`]) and paths'
//! lines ([`Out::push_path`]), and keeps the tops and bases the checks read. [`Out::finish`] gives the element: its rows
//! compacted by seoul-core's per-element compaction (the committed page is compacted, `seoul_plan.py:829`), a `paved`
//! keep-out over each pave or overlay top and a `lawn` one over each lawn top (contact, the part's own z range, as laid),
//! and its [`FillFacts`]. [`finish_keys`] gives the finish keys a node declares ([`Inputs::finishes`]) so its build
//! reads their swatches back (`FinishSet::from_inputs`) for the compaction.
//!
//! [`Inputs::finishes`]: seoul_core::node::Inputs::finishes
//!
//! - **Families.** Each part is written into one Models row per family it uses, named by the bare family
//!   (`names::rows::family`: `Paths`, `Kerbs`); page assembly chunks them into `<family><n>` models in `FILL_ORDER`. A
//!   door leaf's model is its head's name and `Door`.
//! - **Locks.** A part without its family's flags (`LOCKED`, `FAMILY_FLAGS`) is refused, as `Out.check` does.

use geom::{Vec2, Vec3};
use keepout::Clearance;
use poly::Rect;
use poly::locate::dist_pt_poly;
use seoul_core::compact::{Spec, compact};
use seoul_core::finishes::{FinishKey, Opaque, Swatches};
use seoul_core::rows::{ElementWriter, PartSpec, Ref, Shape, Stream};
use seoul_core::{ElementId, ElementOut};

use crate::error::SiteError;
use crate::facts::{District, FillFacts, PathLine, PieceRow, Surface, Top};
use crate::names::keepout::{CONTACT, LAWN, PAVED};
use crate::names::rows::finish::LOCKED;
use crate::names::rows::{HOUSE_GROUP, PIECE_KINDS, family, house_source};
use crate::primaries::view::keep::prism_keep_outs;

pub mod wedge;

/// The finish keys of `names` (`names::rows::finish`), for a node's `Inputs::finishes`.
pub fn finish_keys(names: &[&str]) -> Result<Vec<FinishKey>, SiteError> {
    names
        .iter()
        .map(|n| FinishKey::parse(n).map_err(|e| SiteError::Name(e.to_string())))
        .collect()
}

/// A rect as the Python's tuple `(cx, cy, hu, hv, yaw)`.
#[must_use]
pub fn rect_tuple(r: &Rect) -> [f64; 5] {
    [r.centre.x, r.centre.y, r.hu, r.hv, r.yaw]
}

/// A box's course: its z range, finish, family, Meta row, flags, top and whether it closes the site from below
/// (`Out.box`'s arguments past the rect).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Course<'a> {
    /// The bottom.
    pub z0: f64,
    /// The top.
    pub z1: f64,
    /// The finish key (`names::rows::finish`).
    pub finish: &'a str,
    /// The family (`names::rows::family`).
    pub family: &'static str,
    /// The Meta row ([`Out::meta`], [`Out::house_meta`]).
    pub meta: u32,
    /// The flags (`LOCKED` unless set).
    pub flags: &'a str,
    /// The top's kind, when it is a walkable or planted top (`surface`).
    pub surface: Option<Surface>,
    /// Whether it closes the site from below (`base`).
    pub base: bool,
}

impl<'a> Course<'a> {
    /// A course from `z0` to `z1`, `LOCKED`, no top, not a base.
    #[must_use]
    pub fn new(z0: f64, z1: f64, finish: &'a str, family: &'static str, meta: u32) -> Self {
        Self {
            z0,
            z1,
            finish,
            family,
            meta,
            flags: LOCKED,
            surface: None,
            base: false,
        }
    }

    /// With these flags.
    #[must_use]
    pub fn flags(self, flags: &'a str) -> Self {
        Self { flags, ..self }
    }

    /// With a top of this kind.
    #[must_use]
    pub fn surface(self, surface: Surface) -> Self {
        Self {
            surface: Some(surface),
            ..self
        }
    }

    /// Closing the site from below.
    #[must_use]
    pub fn base(self) -> Self {
        Self { base: true, ..self }
    }
}

/// One fill's writer.
#[derive(Clone, Debug)]
pub struct Out {
    id: ElementId,
    writer: ElementWriter,
    models: Vec<(String, Ref)>,
    tops: Vec<Top>,
    bases: Vec<[f64; 5]>,
    paths: Vec<PathLine>,
    pieces: Vec<PieceRow>,
}

impl Out {
    /// A writer for the element `id`.
    #[must_use]
    pub fn new(id: ElementId) -> Self {
        Self {
            writer: ElementWriter::new(id.clone()),
            id,
            models: Vec::new(),
            tops: Vec::new(),
            bases: Vec::new(),
            paths: Vec::new(),
            pieces: Vec::new(),
        }
    }

    /// A Meta row (the same tuple gives the same row).
    pub fn meta(&mut self, source_id: &str, group: &str, component: &str, placement: &str) -> Result<u32, SiteError> {
        Ok(self.writer.meta(source_id, group, component, placement)?)
    }

    /// A house part's Meta row: `house.site.<role>.001`, group `site` (`house_meta`, `seoul_landscape_base.py:485`).
    pub fn house_meta(&mut self, role: &str, placement: &str) -> Result<u32, SiteError> {
        self.meta(&house_source(role), HOUSE_GROUP, role, placement)
    }

    /// The Models row named `name`, written the first time it's asked for (a family's, or a gate model).
    pub fn model(&mut self, name: &str) -> Result<Ref, SiteError> {
        if let Some((_, r)) = self.models.iter().find(|(n, _)| n == name) {
            return Ok(r.clone());
        }
        let r = self
            .writer
            .model(name, Ref::None, Stream::Atomic, Vec::new(), Vec::new(), None)?;
        self.models.push((name.to_owned(), r.clone()));
        Ok(r)
    }

    /// Refuses flags without the family's (`Out.check`).
    fn check(family: &str, finish: &str, flags: &str) -> Result<(), SiteError> {
        if LOCKED.chars().all(|f| flags.contains(f)) {
            return Ok(());
        }
        Err(SiteError::Name(format!(
            "a {family} part in {finish} has flags {flags:?}, without {LOCKED:?} (FAMILY_FLAGS; docs/ops/gates.md \
             \"Structural lock\")"
        )))
    }

    /// A box over the rect `r` (`Out.box`): its part's index.
    pub fn part(&mut self, r: &Rect, c: &Course<'_>) -> Result<u32, SiteError> {
        Self::check(c.family, c.finish, c.flags)?;
        let model = self.model(c.family)?;
        let i = self.writer.part(&PartSpec {
            shape: Shape::Box,
            centre: Vec3::new(r.centre.x, r.centre.y, (c.z0 + c.z1) / 2.0),
            size: Vec3::new(2.0 * r.hu, 2.0 * r.hv, c.z1 - c.z0),
            angles: [r.yaw, 0.0, 0.0],
            finish: c.finish,
            meta: c.meta,
            flags: c.flags,
            model,
        })?;
        if let Some(surface) = c.surface {
            let top = Top {
                rect: rect_tuple(r),
                surface,
                tri: None,
            };
            self.tops.push(top);
        }
        if c.base {
            self.bases.push(rect_tuple(r));
        }
        Ok(i)
    }

    /// A flat right wedge over the plan triangle `tri` (its right angle at `tri[0]`, [`wedge::flat_wedge`]), between the
    /// course's heights: its part's index. Its top is the triangle; it closes nothing from below.
    pub fn wedge(&mut self, tri: [Vec2; 3], c: &Course<'_>) -> Result<u32, SiteError> {
        Self::check(c.family, c.finish, c.flags)?;
        let w = wedge::flat_wedge(tri)?;
        let model = self.model(c.family)?;
        let i = self.writer.part(&PartSpec {
            shape: Shape::Wedge,
            centre: Vec3::new(w.centre.x, w.centre.y, (c.z0 + c.z1) / 2.0),
            size: Vec3::new(c.z1 - c.z0, w.legs.0, w.legs.1),
            angles: [w.yaw, wedge::FLAT_PITCH, 0.0],
            finish: c.finish,
            meta: c.meta,
            flags: c.flags,
            model,
        })?;
        if let Some(surface) = c.surface {
            self.tops.push(Top {
                rect: w.rect,
                surface,
                tri: Some(tri),
            });
        }
        Ok(i)
    }

    /// A door leaf into the gate model `model` (its head's name and `Door`), yaw 0 (`Out.leaf`): its part's index.
    pub fn leaf(&mut self, model: &str, centre: Vec3, size: Vec3, finish: &str, meta: u32) -> Result<u32, SiteError> {
        Self::check(family::DOOR, finish, LOCKED)?;
        let model = self.model(model)?;
        Ok(self.writer.part(&PartSpec {
            shape: Shape::Box,
            centre,
            size,
            angles: [0.0; 3],
            finish,
            meta,
            flags: LOCKED,
            model,
        })?)
    }

    /// A piece (`Out.piece`); an error for a kind outside `PIECE_KINDS`.
    pub fn piece(&mut self, kind: &str, at: [f64; 3], yaw: f64, seed: u64) -> Result<(), SiteError> {
        if !PIECE_KINDS.contains(&kind) {
            return Err(SiteError::Name(format!("no piece kind {kind:?}")));
        }
        self.pieces.push(PieceRow {
            kind: kind.to_owned(),
            at,
            yaw,
            seed,
        });
        Ok(())
    }

    /// A piece unless its foot stands within `reach` of one of `owners` (the other owners' outlines and the site's
    /// blocks, in the caller's order): whether it was put (`put`, `seoul_landscape.py:317`).
    pub fn put(
        &mut self,
        kind: &str,
        at: [f64; 3],
        yaw: f64,
        seed: u64,
        reach: f64,
        owners: &[&[Vec2]],
    ) -> Result<bool, SiteError> {
        let p = Vec2::new(at[0], at[1]);
        if owners.iter().any(|poly| dist_pt_poly(p, poly) < reach) {
            return Ok(false);
        }
        self.piece(kind, at, yaw, seed)?;
        Ok(true)
    }

    /// The row writer, for the rows [`Out`] has no method for (lights, gates, signs, names), on parts and models it
    /// wrote.
    pub fn writer(&mut self) -> &mut ElementWriter {
        &mut self.writer
    }

    /// Records a path's line (`Out.paths`), in lay order (`fills::path::path` calls it).
    pub fn push_path(&mut self, line: PathLine) {
        self.paths.push(line);
    }

    /// The paths laid so far, in lay order.
    #[must_use]
    pub fn paths(&self) -> &[PathLine] {
        &self.paths
    }

    /// The tops laid so far, in lay order.
    pub fn tops(&self) -> impl Iterator<Item = &Top> {
        self.tops.iter()
    }

    /// The element: its rows compacted (`swatches` say which finishes hide what they cover), a contact keep-out over
    /// each top (`lawn` for a lawn top, else `paved`), a plan region over the plate's band of the district `d`
    /// (`primaries::view::keep`), and `facts` with the paths, pieces, tops and bases appended.
    pub fn finish(
        self,
        mut facts: FillFacts,
        swatches: &impl Swatches,
        d: &District,
    ) -> Result<ElementOut<FillFacts>, SiteError> {
        let rows = self.writer.finish();
        let opaque = Opaque::for_rows(swatches, &rows).map_err(|e| SiteError::Name(e.to_string()))?;
        let spec = Spec {
            opaque: &|f| opaque.is_opaque(f),
            keep_components: std::collections::BTreeSet::new(),
            extra_refs: Vec::new(),
            moving: std::collections::BTreeSet::new(),
        };
        let rows = compact(&rows, &spec)?.rows;
        let owner = self.id.node_id().clone();
        let contact = Clearance::new(CONTACT, 0.0)?;
        let mut keep_outs = Vec::with_capacity(self.tops.len());
        for top in &self.tops {
            let [cx, cy, hu, hv, yaw] = top.rect;
            let corners = match top.tri {
                Some(t) => t.to_vec(),
                None => Rect::new(Vec2::new(cx, cy), hu, hv, yaw).corners().to_vec(),
            };
            let name = if top.surface == Surface::Lawn { LAWN } else { PAVED };
            keep_outs.extend(prism_keep_outs(&owner, name, &[corners], d, &contact)?);
        }
        facts.paths.extend(self.paths);
        facts.pieces.extend(self.pieces);
        facts.tops.extend(self.tops);
        facts.bases.extend(self.bases);
        Ok(ElementOut {
            rows,
            keep_outs,
            facts,
            layout: (),
        })
    }
}

/// The repo's district, for the fills' unit tests.
#[cfg(test)]
pub(crate) fn district() -> District {
    let repo = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    crate::inputs::district::from_repo(&repo).unwrap()
}

/// The repo's swatches, for the fills' unit tests.
#[cfg(test)]
pub(crate) fn swatches() -> seoul_core::finishes::Finishes {
    let repo = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    seoul_core::finishes::Finishes::load(&repo).unwrap()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::names::kinds::FORECOURT;
    use crate::names::rows::finish::{F_DARK, LOCKED_NO_SHADOW};
    use crate::names::rows::role;

    fn out() -> Out {
        Out::new(ElementId::of(crate::names::ids::SECTION, FORECOURT, "1").unwrap())
    }

    #[test]
    fn a_box_lands_in_its_familys_model_with_its_top_and_keep_out() {
        let mut o = out();
        let meta = o.house_meta(role::PATH_PAD, "link").unwrap();
        let r = Rect::new(Vec2::new(10.0, 20.0), 3.0, 2.0, 30.0);
        let c = Course::new(-0.3, 0.05, F_DARK, family::PATHS, meta).surface(Surface::Over);
        o.part(&r, &c).unwrap();
        o.part(&r, &c.flags(LOCKED_NO_SHADOW).base()).unwrap();
        let e = o.finish(FillFacts::default(), &swatches(), &district()).unwrap();
        assert_eq!(e.rows.models.len(), 1);
        assert_eq!(e.rows.models[0].name, family::PATHS);
        assert_eq!(e.rows.meta[0].source_id, "house.site.path_pad.001");
        let p = &e.rows.parts[0];
        assert_eq!(p.size_f64(), [6.0, 4.0, 0.35]);
        assert_eq!(p.angles_f64(), [30.0, 0.0, 0.0]);
        assert_eq!(e.facts.tops.len(), 2);
        assert_eq!(e.facts.bases, vec![[10.0, 20.0, 3.0, 2.0, 30.0]]);
        assert_eq!(e.keep_outs.len(), 2);
        assert_eq!(e.keep_outs[0].class().as_str(), PAVED);
    }

    #[test]
    fn a_part_without_the_lock_is_refused_and_put_keeps_off_owners() {
        let mut o = out();
        let c = Course::new(0.0, 1.0, F_DARK, family::PATHS, 0).flags("n");
        assert!(o.part(&Rect::new(Vec2::new(0.0, 0.0), 1.0, 1.0, 0.0), &c).is_err());
        let sq = [
            Vec2::new(0.0, 0.0),
            Vec2::new(4.0, 0.0),
            Vec2::new(4.0, 4.0),
            Vec2::new(0.0, 4.0),
        ];
        let owners: [&[Vec2]; 1] = [&sq];
        assert!(!o.put(PIECE_KINDS[4], [5.0, 2.0, 0.0], 0.0, 0, 1.5, &owners).unwrap());
        assert!(o.put(PIECE_KINDS[4], [6.0, 2.0, 0.0], 0.0, 0, 1.5, &owners).unwrap());
        assert!(o.piece("swing", [0.0; 3], 0.0, 0).is_err());
        assert_eq!(
            o.finish(FillFacts::default(), &swatches(), &district())
                .unwrap()
                .facts
                .pieces
                .len(),
            1
        );
    }
}
