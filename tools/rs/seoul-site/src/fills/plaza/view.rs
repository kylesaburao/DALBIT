//! S4's adapter for the decoded primaries (`seoul_landscape_base.Site`'s derived lists, as the plaza, the entry and the
//! lawn read them), until S3's `primaries::view::SiteView` lands and replaces it under the same names.

use geom::Vec2;

use crate::facts::PlanRect;

/// What S4's fills read of the Site, plan studs.
#[derive(Clone, Debug, PartialEq)]
pub struct SiteView {
    /// The root (`Site.cx`, `Site.cy`).
    pub root: Vec2,
    /// The drum's outer radius (`Site.drum`).
    pub drum: f64,
    /// The footprints' convex parts, the towers in order (`Site.solid_parts`).
    pub solid_parts: Vec<Vec<Vec2>>,
    /// The portal columns' outlines, CCW (`Site.columns`).
    pub columns: Vec<Vec<Vec2>>,
    /// The boulevard's band to the root (`Site.entry_band`), which the borders cover.
    pub entry_band: Vec<Vec2>,
    /// The ramp's trench grown by a joint (`Site.long_blocks`).
    pub long_blocks: Vec<Vec<Vec2>>,
    /// Below's shafts on the site and the heads, grown by a joint (`Site.small_blocks`).
    pub small_blocks: Vec<Vec<Vec2>>,
    /// The boulevard's rects, the roads and the slot (`Site.district_boxes`).
    pub district_boxes: Vec<PlanRect>,
    /// The ramp, the shafts and the heads (`Site.block_boxes`).
    pub block_boxes: Vec<PlanRect>,
    /// The grounds' rect (`Site.bounds`).
    pub bounds: PlanRect,
    /// The ground's run east (`Site.east`).
    pub east: Option<PlanRect>,
    /// Where the boulevard's paving ends (`Site.end_x`).
    pub end_x: f64,
    /// The boulevard's outer sidewalk edges (`district["boulevard"]`).
    pub boulevard: [f64; 2],
    /// The boulevard's sidewalk (`Site.walk_w`).
    pub walk_w: f64,
}

impl SiteView {
    /// The plan point at `ang` radians and `rad` studs about the root (`Site.at`).
    #[must_use]
    pub fn at(&self, ang: f64, rad: f64) -> Vec2 {
        Vec2::new(self.root.x + rad * ang.cos(), self.root.y + rad * ang.sin())
    }

    /// The grounds' east edge over the band `y0..y1` (`Site.east_x1`): the run east's where the band lies within its
    /// y range, else the bounds'.
    #[must_use]
    pub fn east_x1(&self, y0: f64, y1: f64, band_eps: f64) -> f64 {
        match self.east {
            Some(e) if e[1] - band_eps <= y0 && y1 <= e[3] + band_eps => e[2],
            _ => self.bounds[2],
        }
    }
}

/// Borrowed polygons, as poly's cuts take them.
#[must_use]
pub fn polys(list: &[Vec<Vec2>]) -> Vec<&[Vec2]> {
    list.iter().map(Vec::as_slice).collect()
}

/// The facts [`SiteView::from_facts`] reads.
#[derive(Clone, Copy, Debug)]
pub struct ViewFacts<'a> {
    /// `site.district.main`.
    pub district: &'a crate::facts::District,
    /// `site.district_block.main`.
    pub block: &'a crate::facts::DistrictBlock,
    /// `site.archive.main`.
    pub archive: &'a crate::facts::ArchiveFacts,
    /// `site.frame.main`.
    pub frame: &'a crate::facts::SiteFrame,
    /// Each footprint, the towers in order.
    pub footprints: &'a [crate::facts::Footprint],
    /// Each opening, `names::ids::OPENINGS` order.
    pub openings: &'a [crate::facts::PlateOpening],
    /// Each head that stands, `names::ids::HEADS` order.
    pub heads: &'a [crate::facts::Head],
}

fn grown(b: &PlanRect, g: f64) -> Vec<Vec2> {
    poly::Box2::new(b[0] - g, b[1] - g, b[2] + g, b[3] + g).corners().to_vec()
}

impl SiteView {
    /// The view of the facts (`Site.__init__`'s derived lists): an opening is a shaft when its centre lies on the site
    /// (`Site.on_site`: outside the drum, the footprints, the columns and the district's boxes); the ramp is
    /// `names::ids::RAMP`'s opening.
    #[must_use]
    pub fn from_facts(f: &ViewFacts<'_>) -> Self {
        let (fr, joint) = (f.frame, f.district.joint);
        let root = f.archive.root;
        let solid_parts: Vec<Vec<Vec2>> = f.footprints.iter().flat_map(|p| p.parts.iter().cloned()).collect();
        let columns: Vec<Vec<Vec2>> = f.archive.columns.iter().map(|c| poly::polygon::ccw(c)).collect();
        let mut district_boxes: Vec<PlanRect> = fr.boulevard.to_vec();
        district_boxes.extend(fr.roads.iter().copied());
        district_boxes.push(fr.slot);
        let boulevard = [fr.boulevard[0][1], fr.boulevard[2][3]];
        let ramp_key = crate::names::ids::RAMP.key;
        let ramp = f.openings.iter().find(|o| o.key == ramp_key).map(|o| o.rect);
        let on_site = |r: &PlanRect| {
            let p = Vec2::new((r[0] + r[2]) / 2.0, (r[1] + r[3]) / 2.0);
            let boxes: Vec<Vec<Vec2>> = district_boxes.iter().map(|b| grown(b, 0.0)).collect();
            geom::pymath::dist(p, root) >= f.archive.drum_r
                && !f
                    .footprints
                    .iter()
                    .map(|q| &q.points)
                    .chain(&columns)
                    .chain(&boxes)
                    .any(|q| poly::locate::in_poly(p, q))
        };
        let shafts: Vec<PlanRect> =
            f.openings.iter().filter(|o| o.key != ramp_key && on_site(&o.rect)).map(|o| o.rect).collect();
        let heads: Vec<PlanRect> = f.heads.iter().map(|h| h.rect).collect();
        let mut block_boxes: Vec<PlanRect> = ramp.into_iter().collect();
        block_boxes.extend(shafts.iter().copied());
        block_boxes.extend(heads.iter().copied());
        Self {
            root,
            drum: f.archive.drum_r,
            solid_parts,
            columns,
            entry_band: grown(&[fr.bounds[0] - f.district.max_part, boulevard[0], root.x, boulevard[1]], 0.0),
            long_blocks: ramp.iter().map(|r| grown(r, joint)).collect(),
            small_blocks: shafts.iter().chain(&heads).map(|r| grown(r, joint)).collect(),
            district_boxes,
            block_boxes,
            bounds: fr.bounds,
            east: fr.east,
            end_x: f.block.boulevard_end_x,
            boulevard,
            walk_w: fr.walk_w,
        }
    }
}

/// Kit.Detail's `BRASS_LINE` (`seoul_landscape_base.BRASS_W`, `seoul_landscape_base.py:62`).
pub const BRASS_LINE_PATH: [&str; 2] = [seoul_core::consts::kit_refs::DETAIL, "BRASS_LINE"];

/// A fill-layer input, decoded.
fn read<T: serde::de::DeserializeOwned>(
    inputs: &graph::BuildInputs,
    id: &graph::NodeId,
) -> Result<seoul_core::node::ElementOut<T>, graph::BuildError> {
    inputs.get(&crate::names::ids::link(crate::names::kinds::Layer::Fill, id)?)
}

/// The view, its rules and the footprints from a fill's inputs: `reads` are `fills::primaries`' ids, and the node's
/// sources hold Kit.Detail's `COPLANAR_SET` and `BRASS_LINE`.
pub fn read_view(
    inputs: &graph::BuildInputs,
    reads: &[graph::NodeId],
) -> Result<(SiteView, crate::fills::plaza::slab::Rules, Vec<crate::facts::Footprint>), graph::BuildError> {
    use crate::names::kinds as k;
    use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
    use seoul_core::sources::kit_number_from;
    let one = |kind: &str| {
        reads
            .iter()
            .find(|id| id.kind() == kind)
            .ok_or_else(|| crate::SiteError::Name(format!("a fill reads no {kind}")))
    };
    let district: crate::facts::District = read(inputs, one(k::DISTRICT)?)?.facts;
    let block: crate::facts::DistrictBlock = read(inputs, one(k::DISTRICT_BLOCK)?)?.facts;
    let archive: crate::facts::ArchiveFacts = read(inputs, one(k::ARCHIVE)?)?.facts;
    let frame: crate::facts::SiteFrame = read(inputs, one(k::FRAME)?)?.facts;
    let mut footprints = Vec::new();
    let mut openings = Vec::new();
    let mut heads = Vec::new();
    for id in reads {
        match id.kind() {
            k::FOOTPRINT => footprints.push(read::<crate::facts::Footprint>(inputs, id)?.facts),
            k::OPENING => openings.push(read::<crate::facts::PlateOpening>(inputs, id)?.facts),
            k::HEAD => heads.extend(read::<Option<crate::facts::Head>>(inputs, id)?.facts),
            _ => {}
        }
    }
    let view = SiteView::from_facts(&ViewFacts {
        district: &district,
        block: &block,
        archive: &archive,
        frame: &frame,
        footprints: &footprints,
        openings: &openings,
        heads: &heads,
    });
    let rules = crate::fills::plaza::slab::Rules::new(
        &district,
        kit_number_from(inputs, &COPLANAR_SET_PATH)?,
        kit_number_from(inputs, &BRASS_LINE_PATH)?,
    );
    Ok((view, rules, footprints))
}
