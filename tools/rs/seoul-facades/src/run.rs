//! The Towers section's run (brief 64 R1; the plan's sections 3, 10 and 14): stage 1 for every tower, then stage 2
//! and the game layer per tower, cached per element, to the elements the pages ([`crate::page`]) and the facts
//! ([`crate::facts`]) are written from.
//!
//! - [`stage1`]: the study's one random sequence, the lit-room textures, then each tower from its start seed;
//! - [`floors`]: the ground level's lobby elements on the floors' model tree; [`lifts`]: the `Lifts` rows;
//!   [`openings`]: the `LobbyOpenings` rows;
//! - [`park`]: the park's house values from Kit; [`park_runtime`]: the park's runtime hooks' values, read when the run
//!   has the park's plan ([`RunInputs::park`]); [`park_hooks`]: those hooks laid on a tower's rows;
//! - [`place`]: each tower's placed form (`seoul-towers`) and the study frame's placement from it;
//! - [`tower`]: stage 2 and the game packages for one tower, by element;
//! - [`band`]: each tower's interface band (G2), built every run;
//! - [`checks`]: the Towers checks over every tower's stage 2 built in the run;
//! - [`entries`]: the per-element entries and each tower's index in the shared cache;
//! - [`error`]: the run's error, [`RunError`].
//!
//! [`run`] takes the repo (Kit, the archive), the finish map and the cache, so a test runs it on a cache of its own.

pub mod band;
pub mod checks;
pub mod entries;
pub mod error;
pub mod fit;
pub mod floors;
pub mod lifts;
pub mod openings;
mod outlooks;
pub mod park;
pub mod park_hooks;
pub mod park_runtime;
pub mod place;
mod residence;
pub mod stage1;
pub mod tower;

use std::path::Path;
use std::sync::Arc;

use cache::{Cache, Fingerprint, FingerprintBuilder};
use geom::Vec2;
use geom::lattice::snap;
use kit::Kit;
use seoul_core::ElementRows;
use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_towers::context::TowerContext;

pub use error::{Result, RunError};

use crate::CODE_HASH;
use crate::game::fitout;
use crate::game::fitout::pieces::PieceValues;
use crate::game::ground::StoreyRule;
use crate::game::ground::{hall_outline, places};
use crate::game::hall::HALL;
use crate::game::hall::detail::HallDetailValues;
use crate::game::junction::GLAZING;
use crate::game::show::{CHAMFER_SAMPLE_PATHS, ShowRole, chamfer_sample};
use crate::game::skycar::BAYS;
use crate::game::skycar::BaysInputs;
use crate::game::skycar::build::seats as skycar_seats;
use crate::game::skycar::values::Values as SkyCarValues;
use crate::keep::plate::PlateValues;
use crate::lower::section::hull;
use crate::lower::{Coplanar, Placement};
use crate::names::{ElementId, Mat, StudyTower};
use crate::page::element::write_element;
use crate::page::hooks::{Hook, HookValues};
use crate::page::park_plan::ParkPlan;
use crate::study::site::{SiteData, StadiumBay};
use crate::study::{Prim, Tower};
use entries::{
    CachedElement, IndexEntry, RunFact, TowerIndex, TowerKeyParts, element_fingerprint, index_item, tower_fingerprint,
};
use park_runtime::ParkRuntime;
use tower::{Stage2, TowerGame, stage2};

/// Kit's tower kit table, which holds the show switches.
pub const SHOW_TABLE: &str = "SeoulTowerKit";
/// Each show role's switch in [`SHOW_TABLE`] (1 on, 0 off).
pub const SHOW_SWITCHES: [(ShowRole, &str); 2] =
    [(ShowRole::Eave, "SHOW_EAVE_ON"), (ShowRole::Chamfer, "SHOW_CHAMFER_ON")];
/// `Kit.Lifts.LOWER`: the lower floor's key, its storey (the ground level's storey rule).
const LOWER_STOREY: [&str; 2] = ["Lifts", "LOWER"];
/// A switch's value when its role plays.
const SWITCH_ON: f64 = 1.0;
/// The fingerprint domain of the Kit values every element's key reads.
const KIT_DOMAIN: &str = "seoul-facades.run.kit";
/// The study frame's street height: a prism drawn from here stands on the grade.
pub const GRADE_Y: f64 = 0.0;
/// Heights agree to this (studs).
const GRADE_EPS: f64 = 1e-9;

/// What the run reads besides the cache.
pub struct RunInputs<'a> {
    /// The repo's root: Kit, the archive and the pages.
    pub repo: &'a Path,
    /// Each material's finish on each tower.
    pub finish: &'a dyn Fn(Mat, TowerKey) -> FinishKey,
    /// The finish map's name, which keys every element while the map isn't the crate's own code.
    pub finish_name: &'a str,
    /// A tower whose stage 2 runs whatever the cache holds (`--element`'s).
    pub rebuild: Option<TowerKey>,
    /// Whether to run the Towers checks ([`checks`]), which build every tower's stage 2 whatever the cache holds.
    pub checks: bool,
    /// The SKY GATE park's plan (`page::park_plan::plan`, none with its switch `PARK_RUNTIME` off): with it the run
    /// lays the park's runtime hooks ([`park_runtime`]), the glow's spill at its points.
    pub park: Option<&'a ParkPlan>,
}

/// One tower's run.
#[derive(Clone, Debug)]
pub struct TowerRun {
    /// The tower.
    pub tower: TowerKey,
    /// Its start seed.
    pub seed: u32,
    /// Its placed form.
    pub form: PlacedForm,
    /// The study frame's placement.
    pub placement: Placement,
    /// Its grade footprint's outer bound ([`footprint`]): the hull of every piece the study stands at grade,
    /// counter-clockwise in plan.
    pub footprint: Vec<[f64; 2]>,
    /// The pieces it stands at grade, each its plan outline ([`grade_parts`]): their union is the outline Site cuts to.
    pub grade_parts: Vec<Vec<[f64; 2]>>,
    /// Its index: elements and show runs.
    pub index: TowerIndex,
    /// The tower's fingerprint.
    pub fingerprint: Fingerprint,
    /// Whether its stage 2 ran (a miss or a rebuild), else every element came from the cache.
    pub built: bool,
    /// Its parts, over every element.
    pub parts: usize,
}

/// The run's output.
#[derive(Clone, Debug)]
pub struct RunOut {
    /// Every tower's elements' rows, by tower in `TOWERS` order, each tower's in id order.
    pub elements: Vec<ElementRows>,
    /// Each tower's run, in `TOWERS` order.
    pub towers: Vec<TowerRun>,
    /// `LOBBY_TOP` (studs), the Facade table's lobby top.
    pub lobby_top: f64,
    /// `OWN_TOWER_FLOOR` (studs), the Facade table's floor step.
    pub floor: f64,
    /// The hooks' Kit values (their colours the rows can't carry).
    pub hooks: HookValues,
    /// The Towers checks' outcomes, when [`RunInputs::checks`] asks for them.
    pub checks: Vec<::checks::Outcome>,
    /// The `BelowHeads` table the pages write (`game::ground::places::below_heads`).
    pub heads: luaupage::Value,
}

/// Runs stage 1, then each tower's elements from the cache or stage 2 (module doc).
pub fn run(inputs: &RunInputs<'_>, cache: &Cache) -> Result<RunOut> {
    let kit = Arc::new(Kit::load(inputs.repo)?);
    let datum = datum::Datum::from_kit(Arc::clone(&kit))?;
    let cx = TowerContext::load(inputs.repo)?;
    let forms = place::forms(&cx)?;
    let hooks = HookValues::read(&kit)?;
    let (roles, sample, show_fp) = show_roles(&kit)?;
    let (park_values, park_fp) = park::values(&kit)?;
    let (heights, heights_fp) = lifts::LiftHeights::read(&kit)?;
    let (coplanar, coplanar_fp) = Coplanar::read(&kit)?;
    let (pieces, pieces_fp) = PieceValues::read(&kit)?;
    let package_values = fitout::read_values(&kit)?;
    let mut kit_fp = FingerprintBuilder::new(KIT_DOMAIN)
        .fingerprint(&show_fp)
        .fingerprint(&park_fp)
        .fingerprint(&heights_fp)
        .fingerprint(&coplanar_fp)
        .fingerprint(&pieces_fp);
    // The move's junction (`game::junction`): the building's plate is the storey's keep-out, read only with it on.
    let plate = if GLAZING.is_on() {
        let (values, plate_fp) = PlateValues::read(&kit)?;
        kit_fp = kit_fp.fingerprint(&plate_fp);
        Some(values.keep_out())
    } else {
        None
    };
    // The park's runtime hooks (`park_runtime`): their values read only when the run has the park's plan.
    let park_runtime = match inputs.park {
        Some(park) => {
            let (values, runtime_fp) = ParkRuntime::read(&kit, inputs.repo, park)?;
            kit_fp = kit_fp.fingerprint(&runtime_fp);
            Some(values)
        }
        None => None,
    };
    // The hall (`game::hall`), inside the move: its switch, read here once and carried to the build (`Stage2::hall`)
    // and the checks (`checks::TowerCheck::hall`), and its fine detail's Kit values, read only with it and the glazing
    // on.
    let hall = HALL;
    let hall_detail = if GLAZING.is_on() && hall.is_on() {
        let (values, detail_fp) = HallDetailValues::read(&kit)?;
        kit_fp = kit_fp.fingerprint(&detail_fp);
        Some(values)
    } else {
        None
    };
    // The sky car's bays (`game::skycar`): their switch, read here once and carried to the build (`Stage2::bays`), and
    // the names their runtime finds them by, read only with it on.
    let bays = BAYS;
    let skycar = if bays.is_on() {
        let (values, skycar_fp) = SkyCarValues::read(&kit, inputs.repo)?;
        kit_fp = kit_fp.fingerprint(&skycar_fp);
        Some(values)
    } else {
        None
    };
    let kit_fp = kit_fp.finish();
    let pages = inputs.repo.join(checks::PEER_PAGES);
    let mut site = SiteData::load()?;
    let places = places::read_run(inputs.repo, &pages)?;
    let portal = band::page_portal(&pages)?;
    let (mut seat_fit, fit_lines) = fit::seat_fit(&portal, &site)?;
    seat_fit.heads = fit::heads(&places);
    let joints = fit::joints(&cx, &forms)?;
    (seat_fit.openings, seat_fit.drum) = fit::drum(&cx, &joints);
    site.seat_fit = seat_fit;
    let stage1 = stage1::build(&site)?;
    let mut out = RunOut {
        elements: Vec::new(),
        towers: Vec::new(),
        lobby_top: cx.lobby_top.value,
        floor: datum.derived().own_tower_floor,
        hooks,
        checks: Vec::new(),
        heads: places::below_heads(inputs.repo)?,
    };
    let storey = StoreyRule {
        m_per_stud: datum::M_PER_STUD,
        lower_storey: kit
            .str(&LOWER_STOREY)?
            .parse()
            .map_err(|_| RunError::Value("Kit.Lifts.LOWER is not a number".to_owned()))?,
        altitude_m: datum::ALTITUDE_M,
    };
    let mut checked = Vec::new();
    let band_inputs = band::BandInputs::from_portal(&portal, &kit)?;
    let mut band_solids = Vec::new();
    for key in seoul_towers::towers::ALL {
        let built = stage1
            .tower(StudyTower::of_tower_key(key))
            .ok_or_else(|| RunError::Value(format!("stage 1 built no {}", key.key())))?;
        let form = forms
            .get(&key)
            .ok_or_else(|| RunError::Value(format!("no placed form for {}", key.key())))?;
        let placement = place::placement(key, &form.form);
        let record = joints
            .get(&key)
            .ok_or_else(|| RunError::Value(format!("no joint record for {}", key.key())))?;
        let (band_out, band_fp) = band::band(key, (&form.form, record), &cx, &kit, &band_inputs)?;
        band_solids.extend(band_out.band.iter().cloned());
        let tower_places = places
            .get(&key)
            .ok_or_else(|| RunError::Value(format!("no ground places for {}", key.key())))?;
        // The tower's fit-out packages' own values join its key only (`fitout::read_values`).
        let tower_key = package_values.prints.get(&key).into_iter().flatten().fold(
            FingerprintBuilder::new(KIT_DOMAIN)
                .fingerprint(&kit_fp)
                .fingerprint(&band_fp)
                .str(&format!("{tower_places:?} {storey:?} {:?}", site.seat_fit)),
            |b, print| b.fingerprint(print),
        );
        let (residence, tower_key) = residence::read(&kit, key, tower_key)?;
        let (views, tower_kit) = outlooks::read(&kit, &placement, tower_key)?;
        let container = ElementId::container(key);
        let fingerprint = tower_fingerprint(
            &container,
            &TowerKeyParts {
                code: CODE_HASH,
                form: &form.fingerprint,
                seed: built.seed,
                kit: &tower_kit,
                finish: inputs.finish_name,
            },
        );
        let cached = if inputs.checks || inputs.rebuild == Some(key) {
            None
        } else {
            from_cache(cache, &container, &fingerprint, &out.hooks)?
        };
        let built_now = cached.is_none();
        let (index, elements) = match cached {
            Some(found) => found,
            None => {
                let mut game = stage2(
                    built,
                    &Stage2 {
                        grids: &stage1.grids,
                        place: &placement,
                        finish: &|mat| (inputs.finish)(mat, key),
                        roles: &roles,
                        chamfer_sample: sample,
                        park: &park_values,
                        interface: &band_out.rows,
                        places: tower_places,
                        storey: &storey,
                        heights: &heights,
                        coplanar,
                        pieces: &pieces,
                        package_values: &package_values,
                        routes: inputs.checks,
                        glazing: GLAZING,
                        hall,
                        hall_detail,
                        bays,
                        skycar: skycar.as_ref(),
                        plate: plate.as_ref(),
                        park_runtime: park_runtime.as_ref(),
                        park_plan: inputs.park,
                    },
                )?;
                outlooks::open(&mut game.elements, &views, (inputs.finish)(Mat::Oak, key))?;
                if let Some(cuts) = residence {
                    cuts.open(
                        &mut game.elements,
                        &built.t.prims,
                        &(inputs.finish)(Mat::Hanji, key),
                        coplanar.set,
                    )?;
                }
                let study = StudyTower::of_tower_key(key);
                game.report
                    .fits
                    .extend(fit_lines.iter().filter(|f| f.tower == study).map(fit::ColumnFit::line));
                if inputs.checks {
                    checked.push(checks::TowerCheck {
                        tower: key,
                        t: &built.t,
                        place: placement,
                        rows: game
                            .elements
                            .iter()
                            .map(|(id, e)| (*id, e.rows.iter().map(|r| r.part.clone()).collect()))
                            .collect(),
                        collides: game
                            .elements
                            .iter()
                            .map(|(id, e)| (*id, e.rows.iter().map(|r| r.flags.collide).collect()))
                            .collect(),
                        report: game.report.clone(),
                        lifts: game.lifts.clone(),
                        intrusions: game.intrusions.clone(),
                        joint: game.joint.clone(),
                        hall,
                        bay_seats: skycar_seats(&BaysInputs {
                            bays,
                            t: &built.t,
                            tower: key,
                            place: &placement,
                            fixed: &[],
                            coplanar,
                            values: skycar.as_ref(),
                        })?,
                    });
                }
                to_cache(cache, &fingerprint, game, &out.hooks)?
            }
        };
        let parts = elements.iter().map(|e| e.rows.parts.len()).sum();
        for e in elements {
            out.elements.push(e.rows);
        }
        out.towers.push(TowerRun {
            tower: key,
            seed: built.seed,
            form: form.form.clone(),
            footprint: footprint(&built.t, &built.bay, &placement)?,
            grade_parts: grade_parts(&built.t, &built.bay, &placement)?,
            placement,
            index,
            fingerprint,
            built: built_now,
            parts,
        });
    }
    if inputs.checks {
        out.checks = checks::outcomes(
            inputs.repo,
            &kit,
            &joints,
            &checked,
            &band_solids,
            &out.elements,
            plate.as_ref(),
        )?;
    }
    Ok(out)
}

/// The show roles Kit switches on, a chamfer line's sample length (`game::show::chamfer_sample`), and the fingerprint
/// of the switches' and the sample's Kit text.
fn show_roles(kit: &Kit) -> Result<(Vec<ShowRole>, f64, Fingerprint)> {
    let mut roles = Vec::new();
    let mut f = FingerprintBuilder::new(KIT_DOMAIN);
    for (role, switch) in SHOW_SWITCHES {
        let path = [SHOW_TABLE, switch];
        if kit.number(&path)? == SWITCH_ON {
            roles.push(role);
        }
        f = f.fingerprint(&kit.fingerprint(&path)?);
    }
    for path in CHAMFER_SAMPLE_PATHS {
        f = f.fingerprint(&kit.fingerprint(&path)?);
    }
    let sample = chamfer_sample(&seoul_towerkit::values::face_kit(kit)?);
    Ok((roles, sample, f.finish()))
}

/// A tower's index and every element's entry from the cache, or `None` when any is missing.
fn from_cache(
    cache: &Cache,
    container: &ElementId,
    fingerprint: &Fingerprint,
    hooks: &HookValues,
) -> Result<Option<(TowerIndex, Vec<CachedElement>)>> {
    let Some(index) = entries::read::<TowerIndex>(cache, &index_item(container), fingerprint)? else {
        return Ok(None);
    };
    let mut elements = Vec::with_capacity(index.elements.len());
    for entry in &index.elements {
        let key = element_fingerprint(fingerprint, &entry.id, &hooks.fingerprint_of(&entry.hooks));
        match entries::read::<CachedElement>(cache, &entry.id.to_string(), &key)? {
            Some(e) => elements.push(e),
            None => return Ok(None),
        }
    }
    Ok(Some((index, elements)))
}

/// Writes a tower's elements (its container first, with no rows of its own) and its index to the cache, and gives
/// them back as the cache gives them (each element decoded from the bytes written).
fn to_cache(
    cache: &Cache,
    fingerprint: &Fingerprint,
    mut game: TowerGame,
    hooks: &HookValues,
) -> Result<(TowerIndex, Vec<CachedElement>)> {
    let container = ElementId::container(game.tower);
    game.elements.entry(container).or_default();
    let mut index = TowerIndex::default();
    let mut elements = Vec::with_capacity(game.elements.len());
    for (id, element) in &game.elements {
        let written = write_element(id, element, hooks)?;
        let kinds: Vec<_> = element.hooks.iter().map(Hook::kind).collect();
        let key = element_fingerprint(fingerprint, id, &hooks.fingerprint_of(&kinds));
        let entry = CachedElement { rows: written.rows };
        let bytes = entries::write(cache, &id.to_string(), &key, &entry)?;
        elements.push(graph::decode(&bytes)?);
        index.elements.push(IndexEntry { id: *id, hooks: kinds });
    }
    index.runs = game
        .show
        .runs
        .iter()
        .zip(&game.show.arch_domains)
        .map(|(run, domain)| RunFact {
            id: run.id.clone(),
            element: run.element,
            group: domain.group.to_owned(),
            topology: domain.topology.as_str().to_owned(),
            sample_count: domain.sample_count,
            origin: domain.origin,
            direction: domain.direction,
            radius: domain.radius,
        })
        .collect();
    index.lifts = game.lifts;
    index.openings = game.openings;
    index.doors = game.doors;
    index.hall = game.hall;
    let bytes = entries::write(cache, &index_item(&container), fingerprint, &index)?;
    Ok((graph::decode(&bytes)?, elements))
}

/// The plan points of every piece the tower stands at grade, one list per piece: the hall's floor's outline (block 0's,
/// `game::ground::hall_outline`, its collar's `bay`'s), each study prism's outline drawn from the street, and the
/// corners of every other study piece (a box, a ring segment, a quad) reaching down to the street (NEEDLE's fins'
/// strips, html lines 967 to 973, which run to the street proud of the fins' prisms).
fn grade_points(t: &Tower, bay: &StadiumBay, place: &Placement) -> Vec<Vec<Vec2>> {
    let plan = |pts: &[[f64; 3]]| -> Vec<Vec2> {
        pts.iter()
            .map(|p| {
                let at = place.point(*p);
                Vec2::new(at.x, at.y)
            })
            .collect()
    };
    let at_grade = |pts: &[[f64; 3]]| pts.iter().any(|p| p[1] <= GRADE_Y + GRADE_EPS);
    let mut out = vec![hall_outline(bay, place)];
    for prim in &t.prims {
        match prim {
            Prim::Prism { pb, y0, .. } => {
                if (y0 - GRADE_Y).abs() <= GRADE_EPS {
                    out.push(plan(&pb.iter().map(|p| [p[0], GRADE_Y, p[1]]).collect::<Vec<_>>()));
                }
            }
            Prim::RingSegment { corners, .. } if at_grade(corners) => out.push(plan(corners)),
            Prim::Quad { p, .. } if at_grade(p) => out.push(plan(p)),
            Prim::RingSegment { .. } | Prim::Quad { .. } => {}
        }
    }
    for (_, values) in t.boxes.iter() {
        for b in values {
            let c = crate::lower::boxes::corners(&b.piece);
            if at_grade(&c) {
                out.push(plan(&c));
            }
        }
    }
    out
}

/// Plan points on the lattice.
fn on_lattice(points: Vec<Vec2>) -> Result<Vec<[f64; 2]>> {
    points
        .into_iter()
        .map(|p| Ok([snap(p.x)?, snap(p.y)?]))
        .collect::<std::result::Result<Vec<_>, geom::GeomError>>()
        .map_err(|e| RunError::Value(format!("a footprint point off the lattice: {e}")))
}

/// The grade footprint's outer bound: the hull, counter-clockwise in plan and on the lattice, of every piece the study
/// stands at grade ([`grade_points`]). It bridges the hollows between pieces (the drum face's open run, the gaps beside
/// NEEDLE's fins); the outline Site cuts to is the union of [`grade_parts`].
pub fn footprint(t: &Tower, bay: &StadiumBay, place: &Placement) -> Result<Vec<[f64; 2]>> {
    let all: Vec<Vec2> = grade_points(t, bay, place).into_iter().flatten().collect();
    on_lattice(hull(&all))
}

/// The pieces the tower stands at grade ([`grade_points`]), each as its plan outline (the hull of its points,
/// counter-clockwise, on the lattice); a piece whose outline has no area (an upright quad seen from above, which stands
/// on a piece's edge) is left out. Their union is the outline Site cuts to, and it holds the hall's floor: block 0's
/// outline is convex, so its hull is itself, and it is one of the pieces.
pub fn grade_parts(t: &Tower, bay: &StadiumBay, place: &Placement) -> Result<Vec<Vec<[f64; 2]>>> {
    grade_points(t, bay, place)
        .into_iter()
        .map(|pts| hull(&pts))
        .filter(|h| h.len() >= 3)
        .map(on_lattice)
        .collect()
}
