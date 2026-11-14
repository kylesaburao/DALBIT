//! The trim package (brief 64 item 31.3, the plan's T6 to T10) on the three towers as one run builds them, and
//! `detail_rows` on parts of its own:
//!
//! - `detail_rows` puts each part in its kind's element at its indices, set back off a fixed row's plane, with its
//!   flags and name, and refuses a part under the part limit;
//! - the part count of each item on each tower, none on NEEDLE and none below the collar's top;
//! - every rafter end hangs from its eave's underside plate and every roll lies on its band's top plate, each
//!   touching the plate within the lowering's plate tolerance (flat runs and lifted sweeps alike), the rafter ends
//!   behind the lip's back; the plates the package reads are the ones the lowering makes;
//! - every joint band lies on a concrete face, proud of it by the coplanar set, level and at the pitch; every rib
//!   hangs from a terrace slab's underside inside its outline; the lintel's trim hangs from the lintel;
//! - no trim part enters a show run's part, and none shares a plane with a row of another finish (the set-back
//!   run again over the finished rows moves nothing).
//!
//! Run: `cargo test -p seoul-facades --test game_trim` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::sync::OnceLock;

use cache::Cache;
use geom::frame::{Frame, RowAngles};
use geom::sat::least_overlap;
use geom::solid::{Block, Polyhedron, Wedge};
use geom::{Mat3, Vec3};
use kit::Kit;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_facades::game::elements::ElementMap;
use seoul_facades::game::layers::DetailLayer;
use seoul_facades::game::park::DECOR;
use seoul_facades::game::trim::eave::{Lane, Plate, Seg, Side, base, rings, stations as stations_of};
use seoul_facades::game::trim::names::{GATE_BAND, GUST_BAND, Item, JUNCTION_EAVE, JUNCTION_LIP, Site, joint};
use seoul_facades::game::trim::solids::SEAT;
use seoul_facades::game::trim::{bands, lintel, rafters, ribs, rolls};
use seoul_facades::game::{DetailInputs, DetailKind, DetailPart, detail_rows};
use seoul_facades::lower::finish::{entry, finish};
use seoul_facades::lower::limits::{MIN_THICKNESS, PLATE_FIT};
use seoul_facades::lower::ring;
use seoul_facades::lower::set_back::set_back_against;
use seoul_facades::lower::solid::{Solid, cuboid};
use seoul_facades::lower::{Coplanar, PartRow, Placed, Placement};
use seoul_facades::names::{Builder, ElementId, ElementKind, ElementPart, Helper, Mat, StudyTower};
use seoul_facades::run::entries::TOOL;
use seoul_facades::run::stage1::{self, Stage1};
use seoul_facades::run::{RunInputs, run};
use seoul_facades::study::site::SiteData;
use seoul_facades::study::{PieceTag, Prim, Tower};

/// The repo's root: three folders above the crate.
const REPO: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../..");
/// The test's own cache, under the target's temp dir.
const TMP: &str = env!("CARGO_TARGET_TMPDIR");
/// The finish map's name in the run's cache keys.
const FINISH_NAME: &str = "lower::finish";
/// Where an element's own id starts in its rows id.
const ID_ROOT: &str = "towers.";
/// The rows keep three decimals: lengths read back from them agree to this.
const ROW_TOL: f64 = 0.005;
/// The gap every rafter end and roll keeps from a part the show plays, studs (b7's rule for the eaves' lips); the
/// package's own level clearance (`trim::lane::CLEAR`) is set to give it on a slope.
const SHOW_CLEAR: f64 = 0.5;
/// A unit axis whose rise is under this is level (the rows keep three decimals of a degree).
const LEVEL: f64 = 1e-4;
/// The collar's top (the study's street-level band ends at 130): the trims start above it.
const COLLAR_TOP: f64 = 130.0;
/// The part count of each item on GUST and on SKY GATE, as the run measures them.
const GUST_COUNTS: [(Item, usize); 2] = [(Item::Rafters, 218), (Item::Rolls, 243)];
const GATE_COUNTS: [(Item, usize); 4] = [
    (Item::Rolls, 258),
    (Item::Bands, 192),
    (Item::Ribs, 30),
    (Item::Lintel, 4),
];
/// The items.
const ITEMS: [Item; 5] = [Item::Rafters, Item::Rolls, Item::Bands, Item::Ribs, Item::Lintel];
/// A tag for rows read back from the run, which keep none.
const NO_TAG: PieceTag = PieceTag {
    builder: Builder::Gust,
    helper: Helper::Inline,
    site: 0,
    call: 0,
};

/// One tower of the run: its rows by element, its placement and its study pieces.
struct Built {
    tower: TowerKey,
    place: Placement,
    rows: BTreeMap<ElementId, Vec<PartRow>>,
}

/// The run, made once.
struct World {
    towers: Vec<Built>,
    stage1: Stage1,
    coplanar: Coplanar,
}

fn repo() -> PathBuf {
    PathBuf::from(REPO)
}

fn world() -> &'static World {
    static WORLD: OnceLock<World> = OnceLock::new();
    WORLD.get_or_init(|| {
        let root = Path::new(TMP).join("game_trim_cache");
        if root.exists() {
            std::fs::remove_dir_all(&root).unwrap();
        }
        std::fs::create_dir_all(&root).unwrap();
        let cache = Cache::open(&root, TOOL).unwrap();
        let out = run(
            &RunInputs {
                repo: &repo(),
                finish: &finish,
                finish_name: FINISH_NAME,
                checks: false,
                park: None,
                rebuild: None,
            },
            &cache,
        )
        .unwrap();
        let mut towers: Vec<Built> = out
            .towers
            .iter()
            .map(|t| Built {
                tower: t.tower,
                place: t.placement,
                rows: BTreeMap::new(),
            })
            .collect();
        for e in &out.elements {
            let text = e.id.as_str();
            let id: ElementId = text[text.rfind(ID_ROOT).unwrap()..].parse().unwrap();
            let rows = e.parts.iter().map(|p| {
                let at = |v: [f64; 3]| Vec3::new(v[0], v[1], v[2]);
                PartRow {
                    shape: p.shape,
                    centre: at(p.centre_f64()),
                    size: at(p.size_f64()),
                    angles: p.angles_f64(),
                    finish: FinishKey::parse(p.finish.as_str()).unwrap(),
                    tag: NO_TAG,
                }
            });
            let tower = towers.iter_mut().find(|t| t.tower == id.tower).unwrap();
            tower.rows.entry(id).or_default().extend(rows);
        }
        World {
            towers,
            stage1: stage1::build(&SiteData::load().unwrap()).unwrap(),
            coplanar: Coplanar::read(&Kit::load(&repo()).unwrap()).unwrap().0,
        }
    })
}

impl Built {
    /// Its study pieces.
    fn study(&self) -> &'static Tower {
        &world().stage1.tower(StudyTower::of_tower_key(self.tower)).unwrap().t
    }

    /// The trim rows of `item`.
    fn item(&self, item: Item) -> Vec<&PartRow> {
        self.rows
            .iter()
            .filter(|(id, _)| {
                matches!(id.part, ElementPart::Element { kind: ElementKind::Trim, b, .. } if b == item.index())
            })
            .flat_map(|(_, rows)| rows)
            .collect()
    }

    /// Every trim row.
    fn trim(&self) -> Vec<&PartRow> {
        ITEMS.iter().flat_map(|item| self.item(*item)).collect()
    }

    /// Every row that isn't the trim's, with whether its element is a show run's.
    fn standing(&self) -> Vec<(&PartRow, bool)> {
        self.rows
            .iter()
            .filter(|(id, _)| id.kind() != Some(ElementKind::Trim))
            .flat_map(|(id, rows)| {
                let show = matches!(id.part, ElementPart::ShowRun { .. });
                rows.iter().map(move |r| (r, show))
            })
            .collect()
    }
}

fn tower(key: TowerKey) -> &'static Built {
    world().towers.iter().find(|t| t.tower == key).unwrap()
}

/// A row's axes.
fn axes(r: &PartRow) -> [Vec3; 3] {
    let [yaw, pitch, roll] = r.angles;
    Frame::from_row(r.centre, RowAngles { yaw, pitch, roll }).axes()
}

/// A row's sizes along its axes.
fn sizes(r: &PartRow) -> [f64; 3] {
    [r.size.x, r.size.y, r.size.z]
}

/// A row's extent along each of `frame`'s axes about `origin`.
fn extent(r: &PartRow, origin: Vec3, frame: &[Vec3; 3]) -> [[f64; 2]; 3] {
    let (ax, size) = (axes(r), sizes(r));
    std::array::from_fn(|k| {
        let mid = (r.centre - origin).dot(frame[k]);
        let half: f64 = (0..3).map(|j| (ax[j].dot(frame[k]) * size[j] / 2.0).abs()).sum();
        [mid - half, mid + half]
    })
}

/// A row's polyhedron: a wedge's own, any other shape's box; a cylinder's box is turned about its axis to stand
/// level across it (a cylinder is the same at every turn).
fn polyhedron(r: &PartRow) -> Polyhedron {
    let [u, v, w] = axes(r);
    let frame = match r.shape {
        Shape::Cyl => Frame::from_axes(r.centre, u, Vec3::Z).unwrap(),
        _ => Frame {
            position: r.centre,
            rotation: Mat3::from_columns(u, v, w),
        },
    };
    match r.shape {
        Shape::Wedge => Wedge::new(frame, r.size).unwrap().polyhedron().unwrap(),
        _ => Block::new(frame, r.size).unwrap().polyhedron().unwrap(),
    }
}

/// A row's reach from its centre.
fn reach(r: &PartRow) -> f64 {
    r.size.length() / 2.0
}

fn key_of(entry: &str) -> FinishKey {
    FinishKey::parse(&format!("K:SeoulTowers.{entry}")).unwrap()
}

/// The band the rolls lie on, as the package picks it: the highest block or segment band under GUST's junction roof.
fn roll_band(t: &Built) -> Vec<Seg> {
    let ring = |site| rings(&t.study().prims, &t.place, Mat::Giwa, site);
    let under = ring(JUNCTION_EAVE)
        .iter()
        .map(|r| base(r))
        .fold(f64::INFINITY, f64::min);
    ring(GUST_BAND)
        .into_iter()
        .chain(ring(GATE_BAND))
        .filter(|r| base(r) < under)
        .max_by(|a, b| base(a).total_cmp(&base(b)))
        .unwrap()
}

/// Every plate of `ring`'s faces on `side`, with its lane.
fn plates(ring: &[Seg], side: Side) -> Vec<(Lane, Plate)> {
    ring.iter()
        .flat_map(|seg| {
            let face = seg.face(side);
            let lane = Lane::of(&face).unwrap();
            lane.plates(&face).into_iter().map(move |p| (lane, p))
        })
        .collect()
}

/// How far the plan point `p` is off the plate it lies over (its height over the plate, signed along the plate's
/// outward normal), or `None` when it lies over none of `plates`.
fn off_plate(plates: &[(Lane, Plate)], p: Vec3) -> Option<f64> {
    plates
        .iter()
        .filter_map(|(lane, plate)| {
            let l = lane.local(p);
            let [y0, y1] = plate.span(l.x)?;
            (l.x >= -ROW_TOL && l.x <= lane.len + ROW_TOL && l.y >= y0 - ROW_TOL && l.y <= y1 + ROW_TOL)
                .then(|| (l - plate.at(l.x, l.y)).dot(plate.normal))
        })
        .min_by(|a, b| a.abs().total_cmp(&b.abs()))
}

/// How `rows` cover `ring`: its segments and those with no piece, its stations at `pitch` and those with none (a
/// piece belongs to the segment and station its centre lies over).
fn cover(ring: &[Seg], side: Side, pitch: f64, rows: &[&PartRow]) -> String {
    let (mut bare_segs, mut stations, mut bare_stations) = (0, 0, 0);
    for seg in ring {
        let face = seg.face(side);
        let lane = Lane::of(&face).unwrap();
        let ys = face.quad.map(|p| lane.local(p).y);
        let y0 = ys.iter().copied().fold(f64::INFINITY, f64::min);
        let y1 = ys.iter().copied().fold(f64::NEG_INFINITY, f64::max);
        let on: Vec<f64> = rows
            .iter()
            .map(|r| lane.local(r.centre))
            .filter(|l| l.x >= 0.0 && l.x <= lane.len && l.y >= y0 && l.y <= y1 && l.z.abs() < 2.0 * (y1 - y0))
            .map(|l| l.x)
            .collect();
        bare_segs += usize::from(on.is_empty());
        for x in stations_of(lane.len, pitch) {
            stations += 1;
            bare_stations += usize::from(!on.iter().any(|at| (at - x).abs() <= pitch / 4.0));
        }
    }
    format!(
        "{bare_segs} of {} segments and {bare_stations} of {stations} stations carry none",
        ring.len()
    )
}

/// The two ends of the line a piece seats on: its axis's ends moved `into` along `-w` (its normal's reverse).
fn seat_ends(r: &PartRow, into: f64) -> [Vec3; 2] {
    let ax = axes(r);
    let mid = r.centre - ax[2] * into;
    [-0.5, 0.5].map(|s| mid + ax[0] * (r.size.x * s))
}

#[test]
fn detail_rows_place_parts_in_their_kinds_elements_set_back_and_checked() {
    let coplanar = Coplanar::read(&Kit::load(&repo()).unwrap()).unwrap().0;
    // Stage 1's SKY GATE, for the inputs' tower and map (an empty tower has no map); the parts are the test's own.
    let built = stage1::build(&SiteData::load().unwrap()).unwrap();
    let t = &built.tower(StudyTower::Gate).unwrap().t;
    let place = Placement {
        tower: TowerKey::SkyGate,
        centre: [0.0, 0.0],
        yaw_deg: 0.0,
    };
    let map = ElementMap::of(place.tower, t, &t.prims).unwrap();
    check_detail_rows(t, &place, &map, coplanar);
}

fn check_detail_rows(t: &Tower, place: &Placement, map: &ElementMap, coplanar: Coplanar) {
    const NAME: &str = "TrimTest";
    // The parts' class: a trim layer.
    const LAYER: DetailLayer = DetailLayer::Rib;
    let (stone, oak) = (key_of(entry::CONCRETE), key_of(entry::OAK));
    // A fixed slab whose top is at z = 10, and two parts: one standing on it (foot to top, back to back, so it stays)
    // and one let into it with its top in the slab's top's plane (it steps back).
    let slab = PartRow::of(
        &cuboid(Vec3::new(0.0, 0.0, 9.0), Vec3::X, Vec3::Y, [20.0, 20.0, 2.0]),
        &stone,
        NO_TAG,
    )
    .unwrap();
    let part = |at: [u32; 3], centre: Vec3, size: [f64; 3], name| DetailPart {
        at,
        solid: cuboid(centre, Vec3::X, Vec3::Y, size),
        finish: oak.clone(),
        tag: NO_TAG,
        layer: LAYER,
        flags: DECOR,
        name,
    };
    let fixed = [&slab];
    let inputs = DetailInputs {
        t,
        place,
        map,
        fixed: &fixed,
        stops: &[],
        coplanar,
        gate: None,
    };
    let parts = vec![
        part([1, 2, 3], Vec3::new(0.0, 0.0, 11.0), [2.0, 2.0, 2.0], Some(NAME)),
        part([1, 2, 3], Vec3::new(5.0, 0.0, 9.5), [8.0, 4.0, 1.0], None),
        part([4, 0, 0], Vec3::new(0.0, 0.0, 30.0), [1.0, 1.0, 1.0], None),
    ];
    let out = detail_rows(DetailKind::Trim, parts.clone(), &inputs).unwrap();
    let first = ElementId::new(place.tower, ElementKind::Trim, 1, 2, 3);
    let second = ElementId::new(place.tower, ElementKind::Trim, 4, 0, 0);
    assert_eq!(out.rows.keys().copied().collect::<Vec<_>>(), [first, second]);
    assert!(out.lights.is_empty());
    let rows = &out.rows[&first];
    assert_eq!(rows.len(), 2);
    assert_eq!((rows[0].name, rows[0].flags), (Some(NAME), DECOR));
    assert_eq!(rows[0].part.size, Vec3::new(2.0, 2.0, 2.0));
    // The second part's top was in the slab's top's plane: it steps down by its layer's sets.
    let step = coplanar.set * LAYER.sets().unwrap() as f64;
    assert_eq!(rows[1].name, None);
    assert!((rows[1].part.size.z - (1.0 - step)).abs() < 1e-9, "{:?}", rows[1].part);
    assert!((rows[1].part.centre.z - (9.5 - step / 2.0)).abs() < 1e-9);
    assert_eq!(out.rows[&second].len(), 1);
    assert_eq!(out.rows[&second][0].part.finish, oak);
    // No parts, no elements; a part under the part limit is an error.
    assert!(
        detail_rows(DetailKind::Trim, Vec::new(), &inputs)
            .unwrap()
            .rows
            .is_empty()
    );
    let thin = vec![part(
        [0, 0, 0],
        Vec3::new(0.0, 0.0, 40.0),
        [1.0, 1.0, MIN_THICKNESS / 2.0],
        None,
    )];
    assert!(detail_rows(DetailKind::Trim, thin, &inputs).is_err());
    // Each kind's parts go in that kind's elements.
    let glazed = detail_rows(DetailKind::Glazing, parts, &inputs).unwrap();
    assert!(glazed.rows.keys().all(|id| id.kind() == Some(ElementKind::Glazing)));
}

#[test]
fn each_tower_has_its_items_parts_and_needle_none() {
    for t in &world().towers {
        let counts: Vec<(Item, usize)> = ITEMS
            .iter()
            .map(|item| (*item, t.item(*item).len()))
            .filter(|(_, n)| *n > 0)
            .collect();
        println!("{}: {counts:?}", t.tower.key());
        let expected: &[(Item, usize)] = match t.tower {
            TowerKey::Needle => &[],
            TowerKey::Gust => &GUST_COUNTS,
            TowerKey::SkyGate => &GATE_COUNTS,
        };
        assert_eq!(counts, expected, "{}", t.tower.key());
        let trim: usize = t
            .rows
            .iter()
            .filter(|(id, _)| id.kind() == Some(ElementKind::Trim))
            .map(|(_, rows)| rows.len())
            .sum();
        assert_eq!(trim, counts.iter().map(|(_, n)| n).sum::<usize>());
        for r in t.trim() {
            assert!(r.centre.z - reach(r) > COLLAR_TOP, "{r:?}");
            assert!(sizes(r).iter().all(|s| *s >= MIN_THICKNESS), "{r:?}");
        }
    }
}

#[test]
fn rafter_ends_hang_from_the_eaves_underside_behind_the_lip() {
    let t = tower(TowerKey::Gust);
    let ring = |mat, site| rings(&t.study().prims, &t.place, mat, site).remove(0);
    let (eave, lip) = (ring(Mat::Giwa, JUNCTION_EAVE), ring(Mat::Line, JUNCTION_LIP));
    let under = plates(&eave, Side::Under);
    let giwa = key_of(entry::GIWA);
    let (mut flat, mut swept) = (0, 0);
    for r in t.item(Item::Rafters) {
        assert_eq!((r.shape, &r.finish), (Shape::Box, &giwa));
        let ax = axes(r);
        // It hangs: its depth points down, and it is the package's section.
        assert!(ax[2].z < 0.0, "{r:?}");
        assert!((r.size.y - rafters::WIDTH).abs() <= ROW_TOL && r.size.x >= rafters::MIN_LEN - ROW_TOL);
        assert!((r.size.z - (rafters::DEPTH + SEAT)).abs() <= ROW_TOL, "{r:?}");
        // Its top's line is SEAT inside the plate it hangs from.
        for end in seat_ends(r, r.size.z / 2.0 - SEAT) {
            let off = off_plate(&under, end).unwrap_or_else(|| panic!("{r:?} is under no plate"));
            assert!(off.abs() <= PLATE_FIT, "{r:?} is {off} off its plate");
        }
        if ax[1].z.abs() <= LEVEL {
            flat += 1
        } else {
            swept += 1
        }
        // Behind the lip: no point of it is further out than the lip's back over its segment.
        let (seg, back) = eave
            .iter()
            .zip(&lip)
            .filter_map(|(seg, lip)| {
                let lane = Lane::of(&seg.face(Side::Under))?;
                let l = lane.local(r.centre);
                (l.x >= 0.0 && l.x <= lane.len).then(|| (lane, lip.rows.map(|row| lane.local(row[0]).y)))
            })
            .min_by(|a, b| a.0.local(r.centre).y.abs().total_cmp(&b.0.local(r.centre).y.abs()))
            .unwrap();
        let out = extent(r, seg.origin, &[seg.along, seg.out, Vec3::Z])[1][1];
        assert!(out <= back[0].max(back[1]) + ROW_TOL + rafters::DEPTH, "{r:?}");
    }
    let covered = cover(&eave, Side::Under, rafters::PITCH, &t.item(Item::Rafters));
    println!("rafter ends: {flat} on flat runs, {swept} on sweeps; {covered}");
    assert!(flat > 0 && swept > 0);
}

#[test]
fn rolls_lie_on_their_bands_top() {
    for key in [TowerKey::Gust, TowerKey::SkyGate] {
        let t = tower(key);
        let band = roll_band(t);
        let top = plates(&band, Side::Top);
        let giwa = key_of(entry::GIWA);
        let (mut flat, mut swept) = (0, 0);
        for r in t.item(Item::Rolls) {
            assert_eq!((r.shape, &r.finish), (Shape::Cyl, &giwa));
            assert!((r.size.y - rolls::DIA).abs() <= ROW_TOL && (r.size.z - rolls::DIA).abs() <= ROW_TOL);
            assert!(r.size.x >= rolls::MIN_LEN - ROW_TOL, "{r:?}");
            // It lies on the top: its normal points up, and its lowest line is SEAT inside its plate.
            assert!(axes(r)[2].z > 0.0, "{r:?}");
            for end in seat_ends(r, rolls::DIA / 2.0 - SEAT) {
                let off = off_plate(&top, end).unwrap_or_else(|| panic!("{r:?} is over no plate"));
                assert!(off.abs() <= PLATE_FIT, "{r:?} is {off} off its plate");
            }
            if axes(r)[0].z.abs() <= LEVEL {
                flat += 1
            } else {
                swept += 1
            }
        }
        let covered = cover(&band, Side::Top, rolls::PITCH, &t.item(Item::Rolls));
        println!("{} rolls: {flat} on flat runs, {swept} on sweeps; {covered}", key.key());
        assert!(flat > 0 && swept > 0);
    }
}

#[test]
fn the_plates_the_trims_seat_on_are_the_lowerings() {
    for (key, site, side) in [
        (TowerKey::Gust, JUNCTION_EAVE, Side::Under),
        (TowerKey::Gust, GUST_BAND, Side::Top),
        (TowerKey::SkyGate, GATE_BAND, Side::Top),
    ] {
        let t = tower(key);
        let drawn: Vec<(&[[f64; 3]; 8], bool, PieceTag)> = t
            .study()
            .prims
            .iter()
            .filter_map(|p| match p {
                Prim::RingSegment {
                    mat: Mat::Giwa,
                    tag,
                    corners,
                    lifted,
                } if Site::drew(&site, tag) => Some((corners, *lifted, *tag)),
                _ => None,
            })
            .collect();
        let segs: Vec<Seg> = rings(&t.study().prims, &t.place, Mat::Giwa, site)
            .into_iter()
            .flatten()
            .collect();
        assert_eq!(drawn.len(), segs.len());
        let mut folded = 0;
        for (seg, (corners, lifted, tag)) in segs.iter().zip(drawn) {
            let lowered = ring::segment(Mat::Giwa, corners, lifted, tag, &t.place).unwrap();
            let face = seg.face(side);
            let lane = Lane::of(&face).unwrap();
            let made = lane.plates(&face);
            folded += usize::from(made.len() > 1);
            for plate in made {
                // Just inside the plate's middle is inside a part the lowering makes of the segment.
                let n = plate.points.len() as f64;
                let mid = plate.points.iter().fold(Vec3::ZERO, |a, p| a + *p) * (1.0 / n);
                let inside = lane.world(mid - plate.normal * (MIN_THICKNESS / 2.0));
                let held = lowered.parts.iter().any(|(_, s)| {
                    (0..3).all(|k| ((inside - s.centre).dot(s.axes[k])).abs() <= s.size[k] / 2.0 + ROW_TOL)
                });
                assert!(held, "{} {tag:?}: no lowered part under {plate:?}", key.key());
            }
        }
        assert!(folded > 0, "{}: no lifted segment", key.key());
    }
}

#[test]
fn joint_bands_lie_on_concrete_faces_level_and_at_the_pitch() {
    let t = tower(TowerKey::SkyGate);
    let set = world().coplanar.set;
    let stone = key_of(entry::CONCRETE);
    let masses: Vec<&PartRow> = t
        .standing()
        .into_iter()
        .map(|(r, _)| r)
        .filter(|r| r.shape == Shape::Box && r.finish == stone)
        .collect();
    let mut by_element: BTreeMap<ElementId, Vec<&PartRow>> = BTreeMap::new();
    for (id, rows) in &t.rows {
        if matches!(id.part, ElementPart::Element { kind: ElementKind::Trim, b, .. } if b == Item::Bands.index()) {
            by_element.entry(*id).or_default().extend(rows);
        }
    }
    assert_eq!(by_element.len(), 8, "the eight leg masses");
    for (id, rows) in &by_element {
        // Each band is split either side of its mass's light line: two pieces at each height.
        let mut heights: Vec<f64> = rows.iter().map(|r| r.centre.z).collect();
        heights.sort_by(f64::total_cmp);
        let pieces = heights.len();
        heights.dedup_by(|a, b| (*a - *b).abs() <= ROW_TOL);
        assert_eq!(pieces, 2 * heights.len(), "{id}: a band not split in two");
        assert!(
            heights
                .windows(2)
                .all(|w| (w[1] - w[0] - bands::PITCH).abs() <= ROW_TOL),
            "{id}"
        );
        for r in rows {
            assert_eq!(r.finish, joint());
            assert!(r.centre.z - bands::WIDTH / 2.0 >= bands::FROM && r.centre.z + bands::WIDTH / 2.0 <= bands::TO);
            // On a concrete face: proud of it by the set, let in by the sink, inside its edges.
            let on = masses.iter().any(|m| {
                let (ax, half) = (axes(m), sizes(m).map(|s| s / 2.0));
                let e = extent(r, m.centre, &ax);
                (0..3).any(|k| {
                    let proud = [e[k][1] - half[k], -half[k] - e[k][0]];
                    let sunk = [half[k] - e[k][0], e[k][1] + half[k]];
                    let on_face =
                        (0..2).any(|s| (proud[s] - set).abs() <= ROW_TOL && (sunk[s] - bands::SINK).abs() <= ROW_TOL);
                    on_face
                        && (0..3)
                            .filter(|j| *j != k)
                            .all(|j| e[j][0] >= -half[j] - ROW_TOL && e[j][1] <= half[j] + ROW_TOL)
                })
            });
            assert!(on, "{id}: {r:?} lies on no concrete face");
            // Level: its height on the face is its width.
            let up = extent(r, r.centre, &[Vec3::X, Vec3::Y, Vec3::Z])[2];
            assert!((up[1] - up[0] - bands::WIDTH).abs() <= ROW_TOL, "{r:?}");
        }
    }
}

#[test]
fn ribs_hang_from_the_terrace_slabs_and_the_trim_from_the_lintel() {
    let t = tower(TowerKey::SkyGate);
    let standing: Vec<&PartRow> = t.standing().into_iter().map(|(r, _)| r).collect();
    // The box of `finish` whose underside `r`'s top is SEAT inside, `r` within its outline.
    let hangs_from = |r: &PartRow, finish: &FinishKey| {
        let top = extent(r, Vec3::ZERO, &[Vec3::X, Vec3::Y, Vec3::Z])[2][1];
        standing.iter().copied().find(|h| {
            let (ax, half) = (axes(h), sizes(h).map(|s| s / 2.0));
            let e = extent(r, h.centre, &ax);
            h.shape == Shape::Box
                && h.finish == *finish
                && ax
                    .iter()
                    .zip(half)
                    .any(|(a, hf)| a.z.abs() > 0.999 && (h.centre.z - hf - (top - SEAT)).abs() <= ROW_TOL)
                && (0..3)
                    .filter(|k| ax[*k].z.abs() < 0.001)
                    .all(|k| e[k][0] >= -half[k] && e[k][1] <= half[k])
        })
    };
    let soffit = key_of(entry::SOFFIT);
    let mut terraces: BTreeMap<ElementId, usize> = BTreeMap::new();
    for (id, rows) in &t.rows {
        if matches!(id.part, ElementPart::Element { kind: ElementKind::Trim, b, .. } if b == Item::Ribs.index()) {
            terraces.insert(*id, rows.len());
        }
    }
    assert_eq!(terraces.len(), 6);
    assert!(terraces.values().all(|n| *n == ribs::COUNT as usize), "{terraces:?}");
    for r in t.item(Item::Ribs) {
        assert_eq!(r.finish, soffit);
        let slab = hangs_from(r, &soffit).unwrap_or_else(|| panic!("{r:?} hangs from no slab"));
        // Along the terrace: the slab's longer way.
        let e = extent(r, slab.centre, &axes(slab));
        let long = (0..3)
            .max_by(|a, b| sizes(slab)[*a].total_cmp(&sizes(slab)[*b]))
            .unwrap();
        assert!((e[long][1] - e[long][0] - (sizes(slab)[long] - 2.0 * ribs::END_SET)).abs() <= ROW_TOL);
    }
    // The lintel's trim: its courses along the underside's front and back edges, each hanging from the lintel, none
    // over the glass under it (which carries the lit ceiling painting) and none below the glass's foot.
    let stone = key_of(entry::CONCRETE);
    let glass_key = key_of(entry::GLASS);
    let glass = standing
        .iter()
        .copied()
        .filter(|g| g.finish == glass_key && g.shape == Shape::Box)
        .max_by(|a, b| (sizes(a)[0] * sizes(a)[1]).total_cmp(&(sizes(b)[0] * sizes(b)[1])))
        .unwrap();
    let (gax, ghalf) = (axes(glass), sizes(glass).map(|s| s / 2.0));
    let foot = glass.centre.z - (0..3).map(|k| gax[k].z.abs() * ghalf[k]).sum::<f64>();
    let trim = t.item(Item::Lintel);
    assert_eq!(trim.len(), 2 * lintel::COURSES.len());
    for r in trim {
        assert_eq!(r.finish, stone);
        assert!(hangs_from(r, &stone).is_some(), "{r:?} hangs from no lintel");
        // In the glass's own frame: off its outline across the ground, and above its foot.
        let e = extent(r, glass.centre, &gax);
        let over = (0..3)
            .filter(|k| gax[*k].z.abs() < LEVEL)
            .all(|k| e[k][0] < ghalf[k] - ROW_TOL && e[k][1] > -ghalf[k] + ROW_TOL);
        assert!(!over, "{r:?} passes under the glass");
        let low = extent(r, Vec3::ZERO, &[Vec3::X, Vec3::Y, Vec3::Z])[2][0];
        assert!(low > foot, "{r:?} hangs below the glass");
    }
}

#[test]
fn no_trim_part_enters_the_show_or_shares_a_plane_with_another_finish() {
    for t in &world().towers {
        // The rafter ends and rolls keep SHOW_CLEAR off the show's parts (less the rows' rounding); the rest stay out.
        let mut tightest = f64::INFINITY;
        let eave: Vec<&PartRow> = [Item::Rafters, Item::Rolls].iter().flat_map(|i| t.item(*i)).collect();
        let trim = t.trim();
        let standing = t.standing();
        let mut near: Vec<&PartRow> = Vec::new();
        for (s, show) in &standing {
            let close: Vec<&&PartRow> = trim
                .iter()
                .filter(|r| (r.centre - s.centre).length() <= reach(r) + reach(s) + 1.0)
                .collect();
            if close.is_empty() {
                continue;
            }
            near.push(s);
            if *show {
                let lit = polyhedron(s);
                for r in close {
                    let least = if eave.iter().any(|e| std::ptr::eq(*e, *r)) {
                        SHOW_CLEAR - ROW_TOL
                    } else {
                        0.0
                    };
                    // The two parts' gap along the axis that parts them most.
                    let gap = -least_overlap(&polyhedron(r), &lit).unwrap().depth;
                    tightest = tightest.min(gap);
                    assert!(gap >= least, "{}: {r:?} is {gap} from the show's {s:?}", t.tower.key());
                }
            }
        }
        println!(
            "{}: the nearest trim part is {tightest:.3} from a show part",
            t.tower.key()
        );
        // The set-back over the finished rows: a trim face still in another finish's plane would step back.
        let mut placed: Vec<Placed> = t
            .rows
            .iter()
            .filter(|(id, _)| id.kind() == Some(ElementKind::Trim))
            .flat_map(|(id, rows)| {
                rows.iter().map(|r| Placed {
                    element: *id,
                    solid: Solid {
                        shape: r.shape,
                        centre: r.centre,
                        axes: axes(r),
                        size: sizes(r),
                    },
                    finish: r.finish.clone(),
                    tag: r.tag,
                })
            })
            .collect();
        let moved = set_back_against(&mut placed, &near, world().coplanar).unwrap();
        assert_eq!(moved, 0, "{}", t.tower.key());
    }
}
