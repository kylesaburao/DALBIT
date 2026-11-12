//! [`SiteView`]: the layer 2 facts decoded into the Python `Site`'s derived state (`seoul_landscape_base.py:192`),
//! which every fill and piece reads: the owners' outlines, the blocks, the shafts, doors and heads, the grounds. Built
//! once per node from its inputs ([`SiteView::from_inputs`], in `fills::primaries`' order), or from the facts
//! ([`SiteView::assemble`]).
//!
//! - **On site.** Python's `Site.shafts` keeps Below's openings whose centre lies on the site ([`on_site`], against the
//!   district boxes before `dead_end_bands`). `site.opening.<o>` gives that answer: its fact is `None` for an opening
//!   off the site. The ramp is never filtered: `opening.ramp`'s rect is `Site.ramp`, the trench.
//! - **Orders.** Footprints and their convex parts in `TOWER_NAMES` order; shafts in Below's page order less the ramp;
//!   heads in `names::ids::HEADS` order, lost heads left out; owners exactly in `Site.owners()`' order ([`owners`]:
//!   the columns, each foundation's convex parts, the district boxes, the ramp, the shafts; the Python's galleries are
//!   none), since a `clip_all` over them depends on it.
//! - Outlines are raw, grown only where the Python grows them (`long_blocks`, `small_blocks`, by `JOINT`).

use geom::Vec2;
use graph::{BuildError, BuildInputs, NodeId};
use poly::convex::overlap;
use poly::locate::in_poly;
use seoul_core::facts::tower_key::TowerKey;
use serde::de::DeserializeOwned;

use crate::consts::base::D_WALL;
use crate::facts::{ArchiveFacts, District, DistrictBlock, Face, Footprint, Head, PlanRect, PlateOpening, SiteFrame};
use crate::names::ids::{self, HEADS, OPENINGS, OpeningName, RAMP};
use crate::names::kinds::Layer;
use crate::primaries::frame::doors::FACE_DEFAULT;
use crate::primaries::frame::north::{self, Sides};
use crate::primaries::frame::roads;
use crate::{ElementOut, SiteError, inputs, primaries};

/// A plan rect's corners, CCW from (x0, y0) (`box_poly`).
#[must_use]
pub fn rect_poly(r: &PlanRect) -> Vec<Vec2> {
    let [x0, y0, x1, y1] = *r;
    vec![
        Vec2::new(x0, y0),
        Vec2::new(x1, y0),
        Vec2::new(x1, y1),
        Vec2::new(x0, y1),
    ]
}

/// A plan rect grown by `g` each way (`grow_box`).
#[must_use]
pub fn grow_rect(r: &PlanRect, g: f64) -> PlanRect {
    [r[0] - g, r[1] - g, r[2] + g, r[3] + g]
}

/// A rect's middle.
#[must_use]
pub fn rect_centre(r: &PlanRect) -> Vec2 {
    Vec2::new((r[0] + r[2]) / 2.0, (r[1] + r[3]) / 2.0)
}

/// The vertex mean, divided by the count as Python's `poly_center` divides.
#[must_use]
pub fn poly_center(poly: &[Vec2]) -> Vec2 {
    #[allow(clippy::cast_precision_loss)]
    let n = poly.len().max(1) as f64;
    Vec2::new(
        poly.iter().map(|p| p.x).sum::<f64>() / n,
        poly.iter().map(|p| p.y).sum::<f64>() / n,
    )
}

/// Which owner an outline is (`Site.owners`' names, numbered from 1 as the Python's messages are).
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum OwnerKind {
    /// `portal column <n>`.
    Column(usize),
    /// `foundation <n>`: the tower's number (each of its convex parts).
    Foundation(usize),
    /// `district <n>`: a district box.
    District(usize),
    /// Below's ramp trench.
    Ramp,
    /// One of Below's shafts on the site, by its Python name.
    Shaft(&'static str),
}

/// One owner's outline at grade, convex.
#[derive(Clone, Debug, PartialEq)]
pub struct Owner {
    /// Which owner.
    pub kind: OwnerKind,
    /// Its convex outline.
    pub poly: Vec<Vec2>,
}

/// Every other owner's outline at grade (`Site.owners`), in its order: the columns, each foundation's convex parts, the
/// district boxes, the ramp, the shafts.
#[must_use]
pub fn owners(
    columns: &[Vec<Vec2>],
    foundation_parts: &[Vec<Vec<Vec2>>],
    district_boxes: &[PlanRect],
    ramp: &PlanRect,
    shafts: &[(PlanRect, &'static str)],
) -> Vec<Owner> {
    let mut out: Vec<Owner> = Vec::new();
    let own = |kind, poly| Owner { kind, poly };
    out.extend(
        columns
            .iter()
            .enumerate()
            .map(|(i, p)| own(OwnerKind::Column(i + 1), p.clone())),
    );
    for (i, parts) in foundation_parts.iter().enumerate() {
        out.extend(parts.iter().map(|p| own(OwnerKind::Foundation(i + 1), p.clone())));
    }
    out.extend(
        district_boxes
            .iter()
            .enumerate()
            .map(|(i, b)| own(OwnerKind::District(i + 1), rect_poly(b))),
    );
    out.push(own(OwnerKind::Ramp, rect_poly(ramp)));
    out.extend(shafts.iter().map(|(b, n)| own(OwnerKind::Shaft(n), rect_poly(b))));
    out
}

/// Whether plan point `p` lies on the site (`Site.on_site`): outside the drum's disc and every footprint, column and
/// district box (the boxes as the caller has them).
#[must_use]
pub fn on_site(p: Vec2, archive: &ArchiveFacts, foundations: &[Vec<Vec2>], district_boxes: &[PlanRect]) -> bool {
    if (p - archive.root).length() < archive.drum_r {
        return false;
    }
    let boxes: Vec<Vec<Vec2>> = district_boxes.iter().map(rect_poly).collect();
    !foundations
        .iter()
        .chain(&archive.columns)
        .chain(&boxes)
        .any(|q| in_poly(p, q))
}

/// Whether a footprint part or column closes `side` (0 west, 1 south, 2 east, 3 north) of the box within a wall's
/// thickness (`Site.closed`).
#[must_use]
pub fn closed(b: &PlanRect, side: u8, solids: &[Vec<Vec2>], joint: f64) -> bool {
    let [x0, y0, x1, y1] = *b;
    let t = D_WALL + joint;
    let strip = match side {
        0 => [x0 - t, y0, x0, y1],
        1 => [x0, y0 - t, x1, y0],
        2 => [x1, y0, x1 + t, y1],
        _ => [x0, y1, x1, y1 + t],
    };
    let s = rect_poly(&strip);
    solids.iter().any(|p| overlap(&s, p, -joint))
}

/// A service head as the fills read it: its box and walls (`site.head.<head>`) with its eaves and door as the frame
/// fitted them.
#[derive(Clone, Debug, PartialEq)]
pub struct ViewHead {
    /// The opening's key and Python name.
    pub opening_name: OpeningName,
    /// The head's box.
    pub rect: PlanRect,
    /// The opening.
    pub opening: PlanRect,
    /// The walled sides.
    pub walls: Vec<u8>,
    /// The sides the roof overhangs.
    pub eaves: Vec<u8>,
    /// The door's face: the frame's, else (a give-up) Below's.
    pub door: Face,
    /// Whether the frame found a face its door clears the owners on (`false`: `Site.lost_doors`).
    pub door_placed: bool,
    /// The door's span, when Below's is placed.
    pub span: Option<[f64; 2]>,
}

/// The layer 2 facts a [`SiteView`] is made from.
#[derive(Clone, Debug)]
pub struct ViewInputs {
    /// `site.district.main`.
    pub district: District,
    /// `site.district_block.main`.
    pub block: DistrictBlock,
    /// `site.archive.main`.
    pub archive: ArchiveFacts,
    /// `site.frame.main`.
    pub frame: SiteFrame,
    /// `site.plate.main`.
    pub plate: Vec<PlanRect>,
    /// Each footprint, in `TOWER_NAMES` order.
    pub footprints: Vec<Footprint>,
    /// Each `site.opening.<o>`, in `OPENINGS` order.
    pub openings: Vec<Option<PlateOpening>>,
    /// Each `site.head.<h>`, in `HEADS` order.
    pub heads: Vec<Option<Head>>,
}

/// The Python `Site`'s derived state (see the module doc).
#[derive(Clone, Debug)]
pub struct SiteView {
    /// The facts it was made from.
    pub facts: ViewInputs,
    /// `JOINT`.
    pub joint: f64,
    /// The root (`cx`, `cy`).
    pub root: Vec2,
    /// The drum's radius.
    pub drum_r: f64,
    /// The portal columns, CCW.
    pub columns: Vec<Vec<Vec2>>,
    /// The towers, in `TOWER_NAMES` order.
    pub towers: Vec<TowerKey>,
    /// Each footprint, CCW (`foundations`).
    pub foundations: Vec<Vec<Vec2>>,
    /// Each footprint's convex parts (`foundation_parts`).
    pub foundation_parts: Vec<Vec<Vec<Vec2>>>,
    /// Every convex part, in tower order (`solid_parts`).
    pub solid_parts: Vec<Vec<Vec2>>,
    /// The truck ramp's trench (`ramp`).
    pub ramp: PlanRect,
    /// Below's openings on the site but the ramp, with their Python names (`shafts`).
    pub shafts: Vec<(PlanRect, &'static str)>,
    /// The shafts with a door onto the site and no head over them, with their face (`doors`).
    pub doors: Vec<(PlanRect, &'static str, Face)>,
    /// The built heads (`heads`).
    pub heads: Vec<ViewHead>,
    /// The heads' boxes (`head_boxes`).
    pub head_boxes: Vec<PlanRect>,
    /// The district boxes: the boulevard's rects, the roads (the last leg's band ended short of a head), the slot.
    pub district_boxes: Vec<PlanRect>,
    /// The ramp grown by `JOINT` (`long_blocks`).
    pub long_blocks: Vec<Vec<Vec2>>,
    /// The shafts and the heads' boxes grown by `JOINT` (`small_blocks`).
    pub small_blocks: Vec<Vec<Vec2>>,
    /// `long_blocks` then `small_blocks` (`blocks`).
    pub blocks: Vec<Vec<Vec2>>,
    /// The ramp, the shafts, the heads' boxes (`block_boxes`).
    pub block_boxes: Vec<PlanRect>,
    /// The boulevard's band to the root's x, from a part's length west of the bounds (`entry_band`).
    pub entry_band: Vec<Vec2>,
    /// The towers by side (`north_name`, `east_name`; `seoul_plan.side_tower` by each footprint's centroid).
    pub sides: Sides,
    /// The east tower's centroid x (`Site.east_x`).
    pub east_x: f64,
}

fn decode<T: DeserializeOwned>(i: &BuildInputs, reader: Layer, id: &NodeId) -> Result<T, BuildError> {
    let out: ElementOut<T> = i.get(&ids::link(reader, id)?)?;
    Ok(out.facts)
}

impl SiteView {
    /// The view from a node's inputs (`fills::primaries`' nodes, read by a node of `reader`'s layer).
    pub fn from_inputs(i: &BuildInputs, reader: Layer, towers: &[TowerKey]) -> Result<Self, BuildError> {
        let mut footprints = Vec::new();
        for id in primaries::footprint_ids(towers)? {
            footprints.push(decode(i, reader, &id)?);
        }
        let mut openings = Vec::new();
        for o in OPENINGS {
            openings.push(decode(i, reader, &primaries::opening::id(o)?)?);
        }
        let mut heads = Vec::new();
        for h in HEADS {
            heads.push(decode(i, reader, &primaries::head::id(h)?)?);
        }
        let facts = ViewInputs {
            district: decode(i, reader, &inputs::district::id()?)?,
            block: decode(i, reader, &inputs::district_block::id()?)?,
            archive: decode(i, reader, &inputs::archive::id()?)?,
            frame: decode(i, reader, &primaries::frame::id()?)?,
            plate: decode(i, reader, &primaries::plate::id()?)?,
            footprints,
            openings,
            heads,
        };
        Ok(Self::assemble(facts)?)
    }

    /// The view from the facts.
    pub fn assemble(facts: ViewInputs) -> Result<Self, SiteError> {
        let joint = facts.district.joint;
        let ramp = facts
            .openings
            .iter()
            .flatten()
            .find(|o| o.key == RAMP.key)
            .map(|o| o.rect)
            .ok_or_else(|| SiteError::Name(format!("no {} opening", RAMP.name)))?;
        let named = |o: &PlateOpening| OPENINGS.into_iter().find(|n| n.key == o.key);
        let mut shafts = Vec::new();
        let mut doors = Vec::new();
        for o in facts.openings.iter().flatten().filter(|o| o.key != RAMP.key) {
            let n = named(o).ok_or_else(|| SiteError::Name(format!("no opening keyed {}", o.key)))?;
            shafts.push((o.rect, n.name));
            if let Some(face) = o.door
                && !HEADS.contains(&n)
            {
                doors.push((o.rect, n.name, face));
            }
        }
        let mut heads = Vec::new();
        for h in facts.heads.iter().flatten() {
            let n = OPENINGS
                .into_iter()
                .find(|n| n.key == h.key)
                .ok_or_else(|| SiteError::Name(format!("no head keyed {}", h.key)))?;
            let fit = facts.frame.heads.iter().find(|f| f.key == h.key);
            let given = facts
                .openings
                .iter()
                .flatten()
                .find(|o| o.key == h.key)
                .and_then(|o| o.door)
                .unwrap_or(FACE_DEFAULT);
            heads.push(ViewHead {
                opening_name: n,
                rect: h.rect,
                opening: h.opening,
                walls: h.walls.clone(),
                eaves: fit.map(|f| f.eaves.clone()).unwrap_or_default(),
                door: fit.and_then(|f| f.door).unwrap_or(given),
                door_placed: fit.is_some_and(|f| f.door.is_some()),
                span: fit.and_then(|f| f.span),
            });
        }
        let head_boxes: Vec<PlanRect> = heads.iter().map(|h| h.rect).collect();
        let f = &facts.frame;
        let mut district_boxes = f.boulevard.to_vec();
        district_boxes.extend(f.roads.iter().copied());
        district_boxes.push(f.slot);
        let long_blocks = vec![rect_poly(&grow_rect(&ramp, joint))];
        let small: Vec<PlanRect> = shafts
            .iter()
            .map(|(b, _)| *b)
            .chain(head_boxes.iter().copied())
            .collect();
        let small_blocks: Vec<Vec<Vec2>> = small.iter().map(|b| rect_poly(&grow_rect(b, joint))).collect();
        let blocks = long_blocks.iter().chain(&small_blocks).cloned().collect();
        let block_boxes = std::iter::once(ramp).chain(small).collect();
        let [b0, b1] = roads::boulevard_band(&facts.district, &facts.block);
        let root = facts.archive.root;
        let entry_band = rect_poly(&[f.bounds[0] - facts.district.max_part, b0, root.x, b1]);
        let sides = north::sides(&facts.footprints, root)?;
        let east_x = facts
            .footprints
            .iter()
            .find(|p| p.tower == sides.east)
            .ok_or_else(|| SiteError::Name(format!("no footprint of {}", sides.east.key())))?
            .centroid()?
            .x;
        let foundations: Vec<Vec<Vec2>> = facts.footprints.iter().map(|p| p.points.clone()).collect();
        let foundation_parts: Vec<Vec<Vec<Vec2>>> = facts.footprints.iter().map(|p| p.parts.clone()).collect();
        Ok(Self {
            joint,
            root,
            drum_r: facts.archive.drum_r,
            columns: facts.archive.columns.clone(),
            towers: facts.footprints.iter().map(|p| p.tower).collect(),
            solid_parts: foundation_parts.iter().flatten().cloned().collect(),
            foundations,
            foundation_parts,
            ramp,
            shafts,
            doors,
            heads,
            head_boxes,
            district_boxes,
            long_blocks,
            small_blocks,
            blocks,
            block_boxes,
            entry_band,
            sides,
            east_x,
            facts,
        })
    }

    /// The frame.
    #[must_use]
    pub fn frame(&self) -> &SiteFrame {
        &self.facts.frame
    }

    /// The yard (`Site.yard`, the held District block's).
    #[must_use]
    pub fn yard(&self) -> PlanRect {
        self.facts.block.yard
    }

    /// Every other owner's outline at grade ([`owners`]).
    #[must_use]
    pub fn owners(&self) -> Vec<Owner> {
        owners(
            &self.columns,
            &self.foundation_parts,
            &self.district_boxes,
            &self.ramp,
            &self.shafts,
        )
    }

    /// The grounds as rects that tile them: the bounds, and the ground's run east when there is one (`Site.areas`).
    #[must_use]
    pub fn areas(&self) -> Vec<PlanRect> {
        std::iter::once(self.frame().bounds).chain(self.frame().east).collect()
    }

    /// The grounds' east edge over the band y0..y1: the run east's where the band lies within its y range, else the
    /// bounds' (`Site.east_x1`).
    #[must_use]
    pub fn east_x1(&self, y0: f64, y1: f64) -> f64 {
        let e = crate::consts::geom::BAND_EPS;
        match self.frame().east {
            Some(r) if r[1] - e <= y0 && y1 <= r[3] + e => r[2],
            _ => self.frame().bounds[2],
        }
    }

    /// Whether `p` lies on the grounds, at least `margin` in from their outer edges (`Site.inside`).
    #[must_use]
    pub fn inside(&self, p: Vec2, margin: f64) -> bool {
        let b = self.frame().bounds;
        let east = self.frame().east.map(|e| [b[0], e[1], e[2], e[3]]);
        std::iter::once(b)
            .chain(east)
            .any(|r| r[0] + margin <= p.x && p.x <= r[2] - margin && r[1] + margin <= p.y && p.y <= r[3] - margin)
    }

    /// The point at angle `ang` (radians) and radius `rad` about the root (`Site.at`).
    #[must_use]
    pub fn at(&self, ang: f64, rad: f64) -> Vec2 {
        Vec2::new(self.root.x + rad * ang.cos(), self.root.y + rad * ang.sin())
    }

    /// The angle of `p` about the root, radians (`Site.angle`).
    #[must_use]
    pub fn angle(&self, p: Vec2) -> f64 {
        (p.y - self.root.y).atan2(p.x - self.root.x)
    }

    /// The x where the circle of radius `r` about the root crosses plan y `y`, west or east (`Site.circle_x`).
    #[must_use]
    pub fn circle_x(&self, y: f64, r: f64, west: bool) -> f64 {
        let dy = y - self.root.y;
        let side = if west { -1.0 } else { 1.0 };
        self.root.x + side * (r * r - dy * dy).max(0.0).sqrt()
    }
}
