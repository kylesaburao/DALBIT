//! Stage 2 and the game layer for one tower (the plan's sections 3 items 2 and 3, and 6): the element map, the show
//! runs, the lowering through the map, then each game package's rows, merged by element into [`TowerGame`].
//!
//! The calls are whole-tower: the lowering merges coincident boxes across elements and the show moves played pieces
//! into their runs' elements, so one element's rows can't be made from its own pieces alone. The run caches the result
//! per element ([`super::entries`]) and runs this once for a tower with any element missing.
//!
//! The order in an element is the lowering's rows first (the study's draw order), then the lit rooms and backings
//! (L3, each glass face's in its own side's Rooms element, none in a ground-level stop's reserved volume), the
//! planting (L4), the seals' strokes (L6), the interface band's rows (G2) and the ground level's (G3, its plinth band,
//! hall and stops; the lowering replaces the plinth prisms and lowers GUST's junction prism hollow), each in their own
//! elements, then L5's: the park as a place on a tower with a park (its core block
//! replaced by the lift lobby, which the lowering leaves out; the lobby's `LiftLobby` model rows and zone as
//! [`Hook::LiftLobby`]) and the ceiling painting under SKY GATE's lintel (each block's tiles as
//! [`Hook::SkyArtTiles`], or with the park's runtime hooks on its one glow Model, `run::park_hooks`), then the move's
//! junction (`game::junction`, behind its switch, in GUST's junction element), the hall (`game::hall`, behind its own
//! switch inside the move's, in GUST's hall elements), the detail pass and the fit-out (`game::fitout`, after it, in its
//! own elements), and with the park's runtime hooks on the jeongja's tablet place (`run::park_hooks`).

use std::collections::BTreeMap;

use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;

use crate::checks::joint::{JointData, Route};
use crate::game::ceiling::{SEAM_LAYER, ceiling};
use crate::game::elements::{ElementMap, Floor, lift_path};
use crate::game::fitout::pieces::PieceValues;
use crate::game::fitout::{AllValues, FitoutInputs, fitout};
use crate::game::ground::check::walks;
use crate::game::ground::places::Places;
use crate::game::ground::{Ground, Inputs as GroundInputs, SKY_GARDEN, StoreyRule, StudyChange, layout_switched};
use crate::game::hall::detail::HallDetailValues;
use crate::game::hall::{HallInputs, hall as build_hall};
use crate::game::junction::{JunctionInputs, Switch, junction};
use crate::game::park::guards::{gate_split, gated};
use crate::game::park::lobby::names::name::ZONE;
use crate::game::park::{ParkOut, ParkValues, lobby_element, park, park_boxes};
use crate::game::planting::planting_against;
use crate::game::rooms::rooms;
use crate::game::seal::{SealBlock, seal};
use crate::game::show::{ShowKit, ShowOut, ShowRole, show_sampled};
use crate::game::skycar::values::Values as SkyCarValues;
use crate::game::skycar::{BaysInputs, BaysOut, bays as build_bays, park_gate};
use crate::game::{DetailInputs, GameLight, GameOut, GameRow, GameSign, detail_pass};
use crate::keep::Junction;
use crate::lower::{Coplanar, Lowered, MapReport, PartRow, Placement, lower_switched};
use crate::names::{ElementId, ElementPart, Mat, StudyTower};
use crate::page::hooks::{Hook, SeatRow, TabletPlaceHook};
use crate::page::park_plan::ParkPlan;
use crate::run::error::{Result, RunError};
use crate::run::floors::merge_ground;
use crate::run::lifts::{LiftFact, LiftHeights, StopNames, check_banks};
use crate::run::openings::{self, DoorFact, HallFact, LobbyOpeningFact};
use crate::run::park_hooks;
use crate::run::park_runtime::ParkRuntime;
use crate::run::stage1::Built;
use crate::study::ceiling::ceiling_art;
use crate::study::rooms::RoomGrid;
use crate::study::{PieceTag, Tower};
use seoul_core::rows::cframe;

/// One part's show data: the row it is in its element's rows, its run's id (ShowDomain) and its sample (ShowSample).
#[derive(Clone, Debug, PartialEq)]
pub struct ShowAttr {
    /// The row's index in the element's rows, from 0.
    pub row: usize,
    /// The run's id.
    pub domain: String,
    /// The strip's place in the run, from 1.
    pub sample: u32,
}

/// One element's rows before they are written: its game rows, its lights and signs (each on one of its rows), the show
/// data of its run's parts and the hooks for what rows can't carry.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct ElementGame {
    /// The rows, in the module doc's order.
    pub rows: Vec<GameRow>,
    /// The lights; a light's `part` indexes `rows`.
    pub lights: Vec<GameLight>,
    /// The signs; a sign's `part` indexes `rows`.
    pub signs: Vec<GameSign>,
    /// The show data, for a run's element.
    pub show: Vec<ShowAttr>,
    /// The hooks ([`Hook`]).
    pub hooks: Vec<Hook>,
}

/// One tower's elements and its show.
#[derive(Clone, Debug)]
pub struct TowerGame {
    /// The tower.
    pub tower: TowerKey,
    /// Every element with rows, by id.
    pub elements: BTreeMap<ElementId, ElementGame>,
    /// The show runs.
    pub show: ShowOut,
    /// The lowering's map report (`towers.study-map` reads it).
    pub report: MapReport,
    /// Every lift stop's `Lifts` row (the ground level's and the park's), lowest first; `towers.lift-paths` checks
    /// their paths.
    pub lifts: Vec<LiftFact>,
    /// The lobby's `LobbyOpenings` rows (the ground level's street entrance).
    pub openings: Vec<LobbyOpeningFact>,
    /// The doorways into the hall (the facts' `doors`).
    pub doors: Vec<DoorFact>,
    /// The hall and the junction seat (the facts' `hall`, `core`, `columns`, `jambs`).
    pub hall: HallFact,
    /// The ground level's recorded intrusions.
    pub intrusions: Vec<Intrusion>,
    /// The junction seat's and the hall's check data (`checks::joint`), when [`Stage2::routes`] asks for the walks.
    pub joint: JointData,
}

/// What stage 2 reads besides the tower.
pub struct Stage2<'a> {
    /// The lit-room grids.
    pub grids: &'a [RoomGrid; 3],
    /// The tower's placement.
    pub place: &'a Placement,
    /// Each material's finish.
    pub finish: &'a dyn Fn(Mat) -> FinishKey,
    /// The show roles Kit switches on.
    pub roles: &'a [ShowRole],
    /// A chamfer line's sample length (`game::show::chamfer_sample`), studs.
    pub chamfer_sample: f64,
    /// The park's house values.
    pub park: &'a ParkValues,
    /// The tower's interface band's rows (G2, `ground::interface`), each class its own element.
    pub interface: &'a GameOut,
    /// The places the ground level keeps from today's tower (G3).
    pub places: &'a Places,
    /// The ground level's storey rule.
    pub storey: &'a StoreyRule,
    /// The Kit heights of a `Lifts` row's call panel and directory.
    pub heights: &'a LiftHeights,
    /// The coplanar set-back's Kit values (the lowering's and the game packages').
    pub coplanar: Coplanar,
    /// The fit-out's shared pieces' house values.
    pub pieces: &'a PieceValues,
    /// The fit-out packages' own values (`fitout::read_values`).
    pub package_values: &'a AllValues,
    /// Whether to flood the primary walks for the checks (`checks::joint`).
    pub routes: bool,
    /// The move's junction switch (`game::junction::GLAZING`).
    pub glazing: Switch,
    /// The hall's switch (`game::hall::HALL`), inside the move's: the junction reads it for what the hall takes out
    /// and adds, and the hall package builds with it on.
    pub hall: Switch,
    /// The hall's fine detail's Kit values (`game::hall::detail::HallDetailValues`), read with the hall and the
    /// glazing on; `None` otherwise, when no hall is built.
    pub hall_detail: Option<HallDetailValues>,
    /// The sky car's switch (`game::skycar::BAYS`), read once by the run: the bays and the changes they key in the
    /// hall and the park.
    pub bays: Switch,
    /// The names the bays' runtime finds them by (`game::skycar::values`), read with the switch on.
    pub skycar: Option<&'a SkyCarValues>,
    /// The building's plate, the junction's keep-out under the move (`keep::plate`); `None` with the switch off.
    pub plate: Option<&'a Junction>,
    /// The park's runtime hooks' values (`run::park_runtime`); `None` with their switch off.
    pub park_runtime: Option<&'a ParkRuntime>,
    /// The SKY GATE park's plan (`RunInputs::park`), for the fit-out; `None` with its switch off.
    pub park_plan: Option<&'a ParkPlan>,
}

/// The junction seat's and the hall's check data: the passage floor's samples, the named rows of `out` (the ground
/// level's rows, as it names them), each ground stop's shafts, and, when [`Stage2::routes`] asks, every ground-level
/// walk flooded over the ground level with the interface band's rows among its obstacles (one flood per start and
/// width, as the walk check's own test floods them), with the unguarded edges the floods met.
fn joint_data(ground: &Ground, inputs: &Stage2<'_>, out: &GameOut) -> Result<JointData> {
    let named = out
        .rows
        .iter()
        .flat_map(|(id, rows)| {
            rows.iter()
                .filter_map(move |r| r.name.map(|n| (*id, n, r.part.clone())))
        })
        .collect();
    let mut routes = Vec::new();
    let mut unguarded = Vec::new();
    if inputs.routes {
        let mut g = ground.clone();
        g.out.merge(inputs.interface.clone());
        // One flood per start and width, to each of the walks' ends from there.
        let mut done = vec![false; g.walks.len()];
        for i in 0..g.walks.len() {
            if done[i] {
                continue;
            }
            let (from, width) = (g.walks[i].from, g.walks[i].width);
            let set: Vec<usize> = (i..g.walks.len())
                .filter(|&k| g.walks[k].from == from && g.walks[k].width == width)
                .collect();
            let ends: Vec<_> = set.iter().map(|&k| g.walks[k].to).collect();
            let r = walks(&g, from, width, &ends);
            for (n, &k) in set.iter().enumerate() {
                let w = &g.walks[k];
                routes.push(Route {
                    name: w.name,
                    from: w.from,
                    to: w.to,
                    width: w.width,
                    reached: r.reached.get(n).copied().unwrap_or(false),
                });
                done[k] = true;
            }
            unguarded.extend(r.unguarded);
        }
    }
    Ok(JointData {
        passage: ground.passage.clone(),
        routes,
        unguarded,
        named,
        shafts: ground
            .lifts
            .iter()
            .map(|l| (l.floor.to_owned(), l.shafts.clone()))
            .collect(),
        car_slab: inputs.park.lobby.car_slab,
    })
}

/// A ground-level row entering a study solid deeper than the ground level's tolerance (G3's recorded intrusions,
/// [`StudyChange::Intrusion`]), with the row's element and the study piece's.
#[derive(Clone, Debug, PartialEq)]
pub struct Intrusion {
    /// The ground level's element holding the row.
    pub element: ElementId,
    /// The study piece entered.
    pub study: PieceTag,
    /// The study piece's element.
    pub study_element: ElementId,
    /// The row.
    pub row: PieceTag,
    /// How deep.
    pub depth: f64,
}

/// Stage 2 and the game layer of `built` (module doc).
pub fn stage2(built: &Built, inputs: &Stage2<'_>) -> Result<TowerGame> {
    let t = &built.t;
    let tower = built.tower.tower_key();
    let place = inputs.place;
    let mut map = ElementMap::of(tower, t, &t.prims)?;
    let show_kit = ShowKit {
        roles: inputs.roles,
        chamfer_sample: inputs.chamfer_sample,
    };
    let shown = show_sampled(t, &t.prims, place, &show_kit)?;
    map.assign_runs(&shown)?;
    let element_of = |tag: &PieceTag| map.element_of(tag);
    // The sky car's gate in the park's guard (`game::skycar::park_gate`), with its switch on.
    let gate = park_gate(inputs.bays)?;
    let parked = park_of(t, place, inputs.park)?;
    let core = parked.as_ref().map_or(&[][..], |p| &p.replaced[..]);
    // The ground level first: the lowering cuts the glass at its stops' doors.
    let ground = layout_switched(
        t,
        &built.bay,
        place,
        &GroundInputs {
            places: inputs.places,
            lobby: &inputs.park.lobby,
            storey: inputs.storey,
        },
        inputs.glazing,
    )?;
    let interface: Vec<&PartRow> = inputs.interface.rows.values().flatten().map(|r| &r.part).collect();
    let Lowered { rows: lowered, report } = lower_switched(
        t,
        &t.prims,
        place,
        inputs.finish,
        &element_of,
        core,
        inputs.coplanar,
        show_kit.chamfer_cut(),
        &ground.doors,
        &interface,
        inputs.glazing,
    )?;
    let mut out = GameOut::default();
    for (id, rows) in lowered {
        let rows = rows
            .into_iter()
            .map(|part| GameRow {
                flags: map.flags(&part.tag),
                part,
                name: None,
            })
            .collect();
        out.rows.insert(id, rows);
    }
    // The sky car's gate parts the park's guard toward GUST where its lowered rows lie. It stays ahead of the park,
    // planting and detail merges: garden_fit's guard posts carry the gated glass's tag, so a later split would part them.
    if let Some(g) = &gate {
        let gated = gated(&park_boxes(t), g);
        for rows in out.rows.values_mut() {
            gate_split(rows, &gated, place, g, inputs.coplanar.set)?;
        }
    }
    let room_of = |tag: &PieceTag, side: usize| map.rooms(tag, side);
    let lowered_parts: Vec<&PartRow> = out.rows.values().flatten().map(|r| &r.part).collect();
    let lit = rooms(
        &t.prims,
        inputs.grids,
        place,
        &room_of,
        &ground.stops,
        &lowered_parts,
        inputs.coplanar,
    )?;
    out.merge(lit.out);
    let made: Vec<&PartRow> = out.rows.values().flatten().map(|r| &r.part).collect();
    let planted = planting_against(t, place, &element_of, &made, inputs.coplanar)?;
    out.merge(planted);
    for block in SealBlock::in_tower(t, &element_of)? {
        out.merge(seal(tower, &block, place)?);
    }
    out.merge(inputs.interface.clone());
    let mut hooks: BTreeMap<ElementId, Vec<Hook>> = BTreeMap::new();
    let went = merge_ground(&ground, &mut out, &mut hooks)?;
    let intrusions = intrusions(&ground, &went, &|tag| map.element_of(tag))?;
    let openings = openings::of_changes(&ground.changes);
    let doors = openings::doors_of_changes(&ground.changes)?;
    let hall = openings::hall_of_changes(&ground.changes)?;
    let joint = joint_data(&ground, inputs, &ground.out)?;
    let mut lifts = Vec::new();
    for r in &ground.lifts {
        let names = StopNames {
            floor: r.floor,
            wall: r.wall,
            role: None,
            storey: r.storey,
            path: &r.path,
        };
        lifts.push(LiftFact::of(names, &r.stop, inputs.heights)?);
    }
    if let Some(p) = parked {
        if let Some(stop) = &p.stop {
            let path = lift_path(tower, Floor::SkyFloor);
            let names = StopNames {
                floor: Floor::SkyFloor.as_str(),
                wall: None,
                role: Some(SKY_GARDEN),
                storey: Some(inputs.storey.storey(stop.z)),
                path: &path,
            };
            lifts.push(LiftFact::of(names, stop, inputs.heights)?);
        }
        if let Some(from) = p.lobby_model {
            let id = lobby_element(place);
            let at = out.rows.get(&id).map_or(0, Vec::len);
            let rows = p.out.rows.get(&id).map_or(&[][..], Vec::as_slice);
            let zone = rows
                .iter()
                .position(|r| r.name == Some(ZONE))
                .ok_or_else(|| RunError::Value(format!("{id}: the lift lobby has no {ZONE}")))?;
            hooks.entry(id).or_default().push(Hook::LiftLobby {
                rows: (at + from..at + rows.len()).collect(),
                zone: at + zone,
            });
        }
        out.merge(p.out);
    }
    check_banks(&lifts)?;
    if built.tower == StudyTower::Gate {
        let mut painting = ceiling(&ceiling_art(), place)?;
        if let Some(rt) = inputs.park_runtime {
            let first = |id: &ElementId| out.rows.get(id).map_or(0, Vec::len);
            park_hooks::add(
                &mut hooks,
                park_hooks::glow(&mut painting, (&rt.spill, &rt.spill_values), &first)?,
            );
        }
        for (id, rows) in painting.rows.iter().filter(|_| inputs.park_runtime.is_none()) {
            let ElementPart::Element { t: layer, .. } = id.part else {
                continue;
            };
            if layer != SEAM_LAYER {
                let at = out.rows.get(id).map_or(0, Vec::len);
                hooks
                    .entry(*id)
                    .or_default()
                    .push(Hook::SkyArtTiles((at..at + rows.len()).collect()));
            }
        }
        out.merge(painting);
    }
    // The move's junction: its glazing in GUST's junction element, placed against every row made so far.
    let glazed = {
        let fixed: Vec<&PartRow> = out.rows.values().flatten().map(|r| &r.part).collect();
        junction(&JunctionInputs {
            switch: inputs.glazing,
            t,
            place,
            element_of: &element_of,
            fixed: &fixed,
            plate: inputs.plate,
            coplanar: inputs.coplanar,
            hall: inputs.hall,
        })?
    };
    out.merge(glazed);
    // The hall (`game::hall`): J's interior hall and park in GUST's hall elements, placed against every row made so far,
    // the glazing's among them. It stands inside the move: built only with its detail values read, with the glazing
    // and the hall on.
    if let Some(detail) = inputs.hall_detail {
        let fixed: Vec<&PartRow> = out.rows.values().flatten().map(|r| &r.part).collect();
        let hall_rows = build_hall(&HallInputs {
            switch: inputs.hall,
            t,
            place,
            element_of: &element_of,
            fixed: &fixed,
            coplanar: inputs.coplanar,
            seat_t: inputs.park.seat_t,
            detail,
            bays: inputs.bays,
        })?;
        out.merge(hall_rows);
    }
    // The detail pass: each package's rows in elements of its own kind, placed against every row made before it.
    let detail = {
        let fixed: Vec<&PartRow> = out.rows.values().flatten().map(|r| &r.part).collect();
        let inputs = DetailInputs {
            t,
            place,
            map: &map,
            fixed: &fixed,
            stops: &ground.stops,
            coplanar: inputs.coplanar,
            gate,
        };
        detail_pass(&inputs)?
    };
    out.merge(detail);
    // The fit-out: each of the tower's packages' rows in its own stops' Fitout elements.
    out.merge(fitout(
        &FitoutInputs {
            t,
            place,
            stops: &ground.stops,
            walks: &ground.walks,
            pieces: inputs.pieces,
            values: None,
            park: inputs.park_plan,
        },
        inputs.package_values,
    )?);
    // The park's tablet place, on the tea table, its seats the fit-out's cushions.
    if let Some(rt) = inputs.park_runtime {
        park_hooks::add(&mut hooks, park_hooks::tablet_place(t, place, &mut out, &rt.tablet)?);
    }
    // The sky car's bay (`game::skycar`), in its own elements, placed against every row made so far.
    let bays_out = {
        let fixed: Vec<&PartRow> = out.rows.values().flatten().map(|r| &r.part).collect();
        build_bays(&BaysInputs {
            bays: inputs.bays,
            t,
            tower,
            place,
            fixed: &fixed,
            coplanar: inputs.coplanar,
            values: inputs.skycar,
        })?
    };
    skycar_hooks(bays_out, &mut out, &mut hooks)?;
    lifts.sort_by(|a, b| a.z.total_cmp(&b.z).then_with(|| a.floor.cmp(&b.floor)));
    let mut elements: BTreeMap<ElementId, ElementGame> = BTreeMap::new();
    for (id, rows) in out.rows {
        elements.entry(id).or_default().rows = rows;
    }
    for (id, lights) in out.lights {
        elements.entry(id).or_default().lights = lights;
    }
    for (id, signs) in out.signs {
        elements.entry(id).or_default().signs = signs;
    }
    for (id, hooks) in hooks {
        elements.entry(id).or_default().hooks = hooks;
    }
    show_attrs(&shown, &mut elements)?;
    Ok(TowerGame {
        tower,
        elements,
        show: shown,
        report,
        lifts,
        openings,
        doors,
        hall,
        intrusions,
        joint,
    })
}

/// The bays' rows merged into `out` (their elements are their own) and their marks and tablet place as hooks: each
/// element's [`Hook::Marks`], and the bar's [`Hook::TabletPlace`] at the page's tablet on the counter, its tablet the
/// page's own (the runtime builds none), its seats the stools.
fn skycar_hooks(bays: BaysOut, out: &mut GameOut, hooks: &mut BTreeMap<ElementId, Vec<Hook>>) -> Result<()> {
    let BaysOut {
        out: rows,
        marks,
        tablet,
    } = bays;
    if rows.rows.keys().any(|id| out.rows.contains_key(id)) {
        return Err(RunError::Value("a bay's element is another package's".to_owned()));
    }
    out.merge(rows);
    for (id, m) in marks {
        hooks.entry(id).or_default().push(Hook::Marks(Box::new(m)));
    }
    if let Some((id, t)) = tablet {
        let table = out
            .rows
            .get(&id)
            .and_then(|rows| rows.get(t.table))
            .ok_or_else(|| RunError::Value(format!("{id}: the bar's tablet place has no counter")))?;
        let offset = park_hooks::foot_offset(table, t.out, t.inset)?;
        let seats = t.seats.into_iter().map(|(row, name)| SeatRow { row, name }).collect();
        let hook = TabletPlaceHook {
            table: t.table,
            offset: cframe("tablet_place", offset)?,
            place: t.place,
            key: t.key,
            title: t.title,
            tablet: false,
            seats,
        };
        hooks.entry(id).or_default().push(Hook::TabletPlace(Box::new(hook)));
    }
    Ok(())
}

/// The ground level's recorded intrusions, each with the element holding its row (as [`merge_ground`] placed it,
/// `went`) and its study piece's (`element_of`).
fn intrusions(
    ground: &Ground,
    went: &BTreeMap<ElementId, ElementId>,
    element_of: &dyn Fn(&PieceTag) -> ElementId,
) -> Result<Vec<Intrusion>> {
    let mut out = Vec::new();
    for change in &ground.changes {
        let StudyChange::Intrusion { study, row, depth } = change else {
            continue;
        };
        let element = ground
            .out
            .rows
            .iter()
            .find(|(_, rows)| rows.iter().any(|r| r.part.tag == *row))
            .map(|(id, _)| went.get(id).copied().unwrap_or(*id))
            .ok_or_else(|| RunError::Value(format!("an intrusion's row {row:?} is in no ground element")))?;
        out.push(Intrusion {
            element,
            study: *study,
            study_element: element_of(study),
            row: *row,
            depth: *depth,
        });
    }
    Ok(out)
}

/// The park's game side on a tower with a park (any of the study's park pieces), else `None`.
fn park_of(t: &Tower, place: &Placement, values: &ParkValues) -> Result<Option<ParkOut>> {
    if park_boxes(t).is_empty() {
        return Ok(None);
    }
    Ok(Some(park(t, place, values)?))
}

/// Each run part's show data, by the row the lowering wrote it to: the `part`-th row of its piece in its run's element.
/// A run part the lowering didn't write there is an error.
fn show_attrs(shown: &ShowOut, elements: &mut BTreeMap<ElementId, ElementGame>) -> Result<()> {
    for run in &shown.runs {
        let missing = || {
            RunError::Value(format!(
                "show run {}: a part the lowering didn't write in {}",
                run.id, run.element
            ))
        };
        let element = elements.get_mut(&run.element).ok_or_else(missing)?;
        let mut by_tag: BTreeMap<PieceTag, Vec<usize>> = BTreeMap::new();
        for (i, row) in element.rows.iter().enumerate() {
            by_tag.entry(row.part.tag).or_default().push(i);
        }
        for part in &run.parts {
            let row = *by_tag
                .get(&part.tag)
                .and_then(|rows| rows.get(part.part))
                .ok_or_else(missing)?;
            element.show.push(ShowAttr {
                row,
                domain: part.domain.clone(),
                sample: part.sample,
            });
        }
    }
    Ok(())
}
