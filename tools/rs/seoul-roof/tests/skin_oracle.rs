//! The skin as the nodes lay it, against the committed Roof page (package P15; inputs `tests/skin`): every lobe's
//! domain (decision 3), its bays' low and high courses split at the crest seams (decision 4) and lifted over the page's
//! members (`structure`) and ribs (`lattice`), the high courses over the low courses' `skin-inner` (decision 5), the
//! seams' joint strips, the spine caps and the crown.
//!
//! - Numbering: 428 courses, each lobe's first course number the Python's (asserted: a shift moves sourceIds).
//! - Per course and per bay: each strip's parts by kind against the page's rows of its sourceId (printed: decisions 3
//!   to 5 change the strips they reach; the strips the page and the lay both hold are asserted the same set).
//! - Invariants (asserted): no stretch dropped; every seam split's joint strip finds parts under both ends; no plate
//!   meets a `structure` or `lattice` keep-out past `COPLANAR_TOL` once lifted. Printed: the high plates still meeting
//!   the low courses' `skin-inner` after the one re-lay, the head joints' verdict (`skin::accept`, a warning), and each
//!   lay's joints past the hairline and strips that differ from the page, rule by rule (`joints_rule_by_rule`).
//! - The nodes built through their graph inputs agree with the pure lay (`the_nodes_build_through_their_inputs`).
//! - The timing: the whole skin, release, one thread (printed).
//!
//! cargo test --release -p seoul-roof --test skin_oracle -- --nocapture
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::print_stdout)]

mod skin;

use std::collections::{BTreeMap, BTreeSet};
use std::sync::Arc;
use std::time::Instant;

use geom::Prepared;
use graph::{BuildInputs, InputId, NodeId, SourceId};
use keepout::{KeepOut, KeepOutSource, Registry, TileGrid, TileKeepOuts, TileKey, clash_prepared, tile_node_id};
use kit::Kit;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_ASPECT_PATH, JOINT_TOL_PATH, KitDetail, SEAM_W_PATH};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::Finishes;
use seoul_core::sources::kit_path;
use seoul_core::tolerance::COPLANAR_TOL_PATH;
use seoul_roof::ElementOut;
use seoul_roof::lattice::lines::lobe_lines;
use seoul_roof::lattice::lines_id;
use seoul_roof::names::ids;
use seoul_roof::names::keepout::{LATTICE, SKIN_INNER, STRUCTURE, class};
use seoul_roof::names::kinds::{Layer, SLOT};
use seoul_roof::primaries::{shell_id, tower_kind_id};
use seoul_roof::skin::accept::{ACCEPTED, judge};
use seoul_roof::skin::bay::{Laid, Level, SkinCtx, bay_courses, bay_of, lay_cap, lay_courses, lay_crown};
use seoul_roof::skin::caps::{build_cap, build_crown};
use seoul_roof::skin::consts::SkinRules;
use seoul_roof::skin::courses::pencils;
use seoul_roof::skin::crest::CrestRules;
use seoul_roof::skin::crown::crown;
use seoul_roof::skin::domain::{SkinDomain, build_domain, course_count, domain_id, skin_domain};
use seoul_roof::skin::emit::{self, finish_keys};
use seoul_roof::skin::lay::{BaySpec, SkinOut, build_high, build_low, crest_seam_path, low_id};
use seoul_roof::skin::lift::{LiftRule, Lifter, lattice_floor};
use seoul_roof::skin::part::{PartKind, SkinPart};
use seoul_roof::spines::crown_id;
use seoul_roofshell::{ShellData, ShellEval};

/// The Python's course count.
const COURSES: u32 = 428;
/// How many lines of a list to print.
const SHOWN: usize = 24;

/// Per sourceId, its part count per component.
type Counts = BTreeMap<String, BTreeMap<String, usize>>;

fn count(out: &mut Counts, parts: &[SkinPart]) {
    for p in parts {
        *out.entry(p.tag.strip.source_id())
            .or_default()
            .entry(p.kind.component().to_owned())
            .or_default() += 1;
    }
}

/// Every lobe's domain.
fn domains(s: &ShellData, r: &SkinRules) -> Vec<SkinDomain> {
    let lines: Vec<_> = (0..s.seats.len()).map(|k| lobe_lines(s, k).unwrap()).collect();
    (0..lines.len())
        .map(|k| skin_domain(k, &lines, s, r).unwrap())
        .collect()
}

/// The towers whose crest seam switch is on.
fn switched_on(kit: &Kit) -> Vec<TowerKey> {
    TowerKey::ALL
        .into_iter()
        .filter(|t| kit.boolean(&crest_seam_path(*t)).unwrap())
        .collect()
}

/// The plates of `parts` that meet a keep-out of class `name` past `tol`.
fn meets_class(parts: &[SkinPart], reg: &Registry, name: &str, tol: f64) -> Vec<String> {
    meets_any(parts, reg, &[class(name).unwrap()], tol)
}

/// The plates of `parts` that meet a `structure` or `lattice` keep-out past `tol`.
fn meets(parts: &[SkinPart], reg: &Registry, tol: f64) -> Vec<String> {
    meets_any(parts, reg, &[class(STRUCTURE).unwrap(), class(LATTICE).unwrap()], tol)
}

/// The plates of `parts` that meet a keep-out of `classes` past `tol`.
fn meets_any(parts: &[SkinPart], reg: &Registry, classes: &[keepout::KeepOutClass], tol: f64) -> Vec<String> {
    let mut n = Vec::new();
    for p in parts
        .iter()
        .filter(|p| !matches!(p.kind, PartKind::Raised | PartKind::CrestSeam(_)))
    {
        let solid = p.solid().unwrap();
        let mine = Prepared::new(&solid).unwrap();
        for h in reg.near(&solid.aabb().unwrap(), classes).unwrap() {
            if clash_prepared(&mine, &h.prepare().unwrap(), tol).unwrap() {
                n.push(format!(
                    "{} {} at ({:.2}, {:.2})",
                    p.tag.strip.source_id(),
                    p.kind.component(),
                    p.centre.x,
                    p.centre.y
                ));
                break;
            }
        }
    }
    n
}

/// The whole skin as the nodes lay it: each lobe's low bays, then its high bays over them, then the caps and crown.
fn whole(
    s: &ShellData,
    r: &SkinRules,
    doms: &[SkinDomain],
    page: &[KeepOut],
    crest: CrestRules,
    over: &[&str],
) -> (Laid, usize, Vec<String>) {
    let cr = crown(s, r).unwrap();
    let ctx = SkinCtx {
        shell: s,
        rules: *r,
        crown: &cr,
        crest: Some(crest),
    };
    let low_rules = [
        LiftRule {
            class: class(STRUCTURE).unwrap(),
            floor: 0.0,
        },
        LiftRule {
            class: class(LATTICE).unwrap(),
            floor: lattice_floor(r.coplanar_set),
        },
    ];
    let low_rules: Vec<LiftRule> = low_rules
        .into_iter()
        .filter(|l| over.contains(&l.class.as_str()))
        .collect();
    let mut high_rules = low_rules.clone();
    if over.contains(&SKIN_INNER) {
        high_rules.push(LiftRule {
            class: class(SKIN_INNER).unwrap(),
            floor: 0.0,
        });
    }
    let base = skin::roof_page::registry(&[page.to_vec()]);
    let mut all = Laid::default();
    let mut bays = 0;
    let mut under = Vec::new();
    let add = |all: &mut Laid, l: Laid| {
        all.parts.extend(l.parts);
        all.joints.extend(l.joints);
        all.cells.extend(l.cells);
        all.dropped.extend(l.dropped);
        all.lifted = all.lifted.max(l.lifted);
        all.splits += l.splits;
        all.missed += l.missed;
    };
    for d in doms {
        let (first, last) = (d.pencils.0.first, d.pencils.0.last - 1);
        let mut lows = Vec::new();
        for b in bay_of(first)..=bay_of(last) {
            let list = bay_courses(d, r, b, Level::Low).unwrap();
            let lifter = Lifter {
                source: &base,
                rules: &low_rules,
                pen_tol: r.coplanar_tol,
            };
            let laid = lay_courses(&ctx, d, &list, (!over.is_empty()).then_some(lifter)).unwrap();
            let owner = ids::roof("skin_low", &ids::lobe_key(u32::try_from(d.lobe).unwrap())).unwrap();
            lows.extend(emit::keep_outs(&owner, &laid.parts, r.coplanar_set).unwrap());
            add(&mut all, laid);
            bays += 1;
        }
        let upper = skin::roof_page::registry(&[page.to_vec(), lows]);
        for b in bay_of(first)..=bay_of(last) {
            let list = bay_courses(d, r, b, Level::High).unwrap();
            let lifter = Lifter {
                source: &upper,
                rules: &high_rules,
                pen_tol: r.coplanar_tol,
            };
            let laid = lay_courses(&ctx, d, &list, (!over.is_empty()).then_some(lifter)).unwrap();
            under.extend(meets_class(&laid.parts, &upper, SKIN_INNER, r.coplanar_tol));
            add(&mut all, laid);
        }
    }
    let caps = SkinCtx { crest: None, ..ctx };
    for (i, d) in doms.iter().enumerate() {
        add(&mut all, lay_cap(&caps, d, i, None).unwrap());
    }
    add(&mut all, lay_crown(&caps).unwrap());
    (all, bays, under)
}

#[test]
fn the_skin_against_the_page() {
    let s = skin::shell();
    let r = skin::rules();
    let kit = Kit::load(&skin::repo()).unwrap();
    let seam_w = KitDetail::load(&kit).unwrap().seam_w.value;
    let on = switched_on(&kit);
    let page_keep = skin::page_keep_outs();
    let start = Instant::now();
    let doms = domains(&s, &r);
    let crest = CrestRules {
        seam_w,
        coplanar_set: r.coplanar_set,
        on: &on,
    };
    let (laid, bays, under) = whole(&s, &r, &doms, &page_keep, crest, &[STRUCTURE, LATTICE, SKIN_INNER]);
    let took = start.elapsed();
    // Numbering.
    let mut py_before = 0u32;
    for d in &doms {
        let poly = skin::python_poly(&s, d.lobe, &r);
        let p = pencils(&s, d.lobe, &poly).unwrap();
        println!(
            "lobe {}: first course {} (python {}), courses {} (python {}), local {}..{}",
            d.lobe,
            d.before + 1,
            py_before + 1,
            course_count(&d.pencils).unwrap(),
            course_count(&p).unwrap(),
            d.pencils.0.first,
            d.pencils.0.last
        );
        assert_eq!(d.before, py_before, "lobe {}'s numbering moved", d.lobe);
        py_before += course_count(&p).unwrap();
    }
    let total: u32 = doms.iter().map(|d| course_count(&d.pencils).unwrap()).sum();
    assert_eq!(total, COURSES);
    // Counts against the page.
    let mut ours: Counts = BTreeMap::new();
    count(&mut ours, &laid.parts);
    let mut theirs: Counts = BTreeMap::new();
    for (sid, parts) in skin::page_skin() {
        for (_, comp) in parts {
            *theirs.entry(sid.clone()).or_default().entry(comp).or_default() += 1;
        }
    }
    let parts = |c: &Counts| c.values().flat_map(BTreeMap::values).sum::<usize>();
    let keys: BTreeSet<&String> = ours.keys().chain(theirs.keys()).collect();
    let off: Vec<&&String> = keys.iter().filter(|k| ours.get(**k) != theirs.get(**k)).collect();
    println!(
        "{bays} low bays and as many high; strips rust {} python {}; parts rust {} python {}; strips that differ {}",
        ours.len(),
        theirs.len(),
        parts(&ours),
        parts(&theirs),
        off.len()
    );
    for k in off.iter().take(SHOWN) {
        println!("  {k}: rust {:?} python {:?}", ours.get(**k), theirs.get(**k));
    }
    let seams: usize = laid
        .parts
        .iter()
        .filter(|p| matches!(p.kind, PartKind::CrestSeam(_)))
        .count();
    println!(
        "seam splits {}, joint strips {seams}, strips with no part under an end {}; most lift {:.4}",
        laid.splits, laid.missed, laid.lifted
    );
    // Invariants.
    for d in &laid.dropped {
        println!("  dropped: {d}");
    }
    let reg = skin::roof_page::registry(&[page_keep]);
    let clashing = meets(&laid.parts, &reg, r.coplanar_tol);
    println!(
        "plates meeting structure or lattice past COPLANAR_TOL: {}; high plates meeting the low courses' skin-inner \
         past it after the one re-lay: {}",
        clashing.len(),
        under.len()
    );
    for u in &under {
        println!("  {u}");
    }
    let verdict = judge(&laid.joints, &ACCEPTED);
    for (j, _) in &verdict.accepted {
        println!(
            "ACCEPTED roof.skin-head-joints {} at ({:.2}, {:.2}): {:.4}",
            j.strip.source_id(),
            j.at.x,
            j.at.y,
            j.opening
        );
    }
    for j in &verdict.open {
        println!(
            "OPEN {} at ({:.2}, {:.2}): {:.4}",
            j.strip.source_id(),
            j.at.x,
            j.at.y,
            j.opening
        );
    }
    for e in &verdict.unmatched {
        println!("UNMATCHED entry {} at {:?}: {}", e.strip.source_id(), e.at, e.opening);
    }
    println!("the whole skin: {:.3} s", took.as_secs_f64());
    let both: BTreeSet<&String> = ours.keys().filter(|k| theirs.contains_key(*k)).collect();
    assert_eq!(both.len(), theirs.len(), "every page strip is laid");
    assert!(laid.dropped.is_empty());
    assert_eq!(laid.missed, 0);
    assert!(clashing.is_empty());
}

/// The Python's domain as a skin domain (`_lobe_poly`, its caps' outline, no seam).
fn python_domains(s: &ShellData, r: &SkinRules) -> Vec<SkinDomain> {
    let mut before = 0;
    (0..s.seats.len())
        .map(|k| {
            let poly = skin::python_poly(s, k, r);
            let pens = pencils(s, k, &poly).unwrap();
            let d = SkinDomain {
                lobe: k,
                poly,
                pencils: pens,
                before,
                outline: skin::python_outline(s, r),
                seams: Vec::new(),
            };
            before += course_count(&pens).unwrap();
            d
        })
        .collect()
}

/// The head joints past the hairline under each rule (printed for the director): the Python's domain with no seam,
/// the decision-3 domain with no seam, with the crest seams, with the lifts over `structure` and `lattice`, and with
/// the high courses' lift over the low courses' `skin-inner` too.
#[test]
fn joints_rule_by_rule() {
    let s = skin::shell();
    let r = skin::rules();
    let kit = Kit::load(&skin::repo()).unwrap();
    let seam_w = KitDetail::load(&kit).unwrap().seam_w.value;
    let on = switched_on(&kit);
    let page_keep = skin::page_keep_outs();
    let crest = CrestRules {
        seam_w,
        coplanar_set: r.coplanar_set,
        on: &on,
    };
    let doms = domains(&s, &r);
    let bare: Vec<SkinDomain> = doms
        .iter()
        .map(|d| SkinDomain {
            seams: Vec::new(),
            ..d.clone()
        })
        .collect();
    let python = python_domains(&s, &r);
    let mut theirs: Counts = BTreeMap::new();
    for (sid, parts) in skin::page_skin() {
        for (_, comp) in parts {
            *theirs.entry(sid.clone()).or_default().entry(comp).or_default() += 1;
        }
    }
    let lays: [(&str, &[SkinDomain], &[&str]); 5] = [
        ("python domain, no seam", &python, &[]),
        ("decision-3 domain, no seam", &bare, &[]),
        ("decision-3, seams", &doms, &[]),
        (
            "decision-3, seams, lift over structure and lattice",
            &doms,
            &[STRUCTURE, LATTICE],
        ),
        ("decision-3, seams, all lifts", &doms, &[STRUCTURE, LATTICE, SKIN_INNER]),
    ];
    for (name, ds, over) in lays {
        let (laid, _, under) = whole(&s, &r, ds, &page_keep, crest, over);
        let mut open: Vec<_> = judge(&laid.joints, &[]).open;
        open.sort_by(|a, b| b.opening.total_cmp(&a.opening));
        let worst = open.first().map_or(String::new(), |j| {
            format!(
                "{:.4} {} ({:.2}, {:.2})",
                j.opening,
                j.strip.source_id(),
                j.at.x,
                j.at.y
            )
        });
        println!(
            "{name}: {} past the hairline, worst {worst}; most lift {:.4}; dropped {}; high plates in low skin-inner \
             {}; parts {}",
            open.len(),
            laid.lifted,
            laid.dropped.len(),
            under.len(),
            laid.parts.len()
        );
        let mut ours: Counts = BTreeMap::new();
        count(&mut ours, &laid.parts);
        let off: Vec<String> = ours
            .iter()
            .filter(|(k, v)| theirs.get(*k) != Some(*v))
            .map(|(k, v)| format!("{k} {v:?} (page {:?})", theirs.get(k)))
            .collect();
        println!("  strips that differ from the page: {}", off.len());
        for o in &off {
            println!("    {o}");
        }
        for j in &open {
            println!(
                "  {:.4} {} ({:.2}, {:.2}), {:.1} from a mouth spring",
                j.opening,
                j.strip.source_id(),
                j.at.x,
                j.at.y,
                s.spring_distance(j.at).unwrap()
            );
        }
    }
}

/// One bay laid as its node lays it (the pure functions), over `reg` with the classes the low bays lift over and
/// `extra` (a high bay's `skin-inner`).
fn pure_bay(
    s: &ShellData,
    r: &SkinRules,
    d: &SkinDomain,
    over: (&Registry, &[&str]),
    bay: u32,
    level: Level,
    crest: CrestRules,
) -> Laid {
    let cr = crown(s, r).unwrap();
    let ctx = SkinCtx {
        shell: s,
        rules: *r,
        crown: &cr,
        crest: Some(crest),
    };
    let mut rules = vec![
        LiftRule {
            class: class(STRUCTURE).unwrap(),
            floor: 0.0,
        },
        LiftRule {
            class: class(LATTICE).unwrap(),
            floor: lattice_floor(r.coplanar_set),
        },
    ];
    for c in over.1 {
        rules.push(LiftRule {
            class: class(c).unwrap(),
            floor: 0.0,
        });
    }
    let lifter = Lifter {
        source: over.0,
        rules: &rules,
        pen_tol: r.coplanar_tol,
    };
    let list = bay_courses(d, r, i64::from(bay), level).unwrap();
    lay_courses(&ctx, d, &list, Some(lifter)).unwrap()
}

/// An element output's encoding with no rows, as a node input.
fn encoded<T: serde::Serialize>(id: &NodeId, facts: T, keep_outs: Vec<KeepOut>) -> Arc<[u8]> {
    let out = ElementOut {
        rows: seoul_core::ElementRows::new(seoul_core::ElementId::new(id.as_str()).unwrap()),
        keep_outs,
        facts,
        layout: (),
    };
    graph::encode(&out).unwrap().into_bytes().into()
}

/// The skin's node kinds built through their graph inputs give what the pure functions give: lobe 1's domain, and the
/// low and high bays holding course 0229 (their tile one tile of the page's members and ribs; facts and part counts
/// equal); spine 1's cap and the crown build.
#[test]
fn the_nodes_build_through_their_inputs() {
    let s = skin::shell();
    let r = skin::rules();
    let kit = Kit::load(&skin::repo()).unwrap();
    let seam_w = KitDetail::load(&kit).unwrap().seam_w.value;
    let on = switched_on(&kit);
    let k: u32 = 1;
    let towers = TowerKey::ALL.to_vec();
    let mut values: BTreeMap<InputId, Arc<[u8]>> = BTreeMap::new();
    let put = |values: &mut BTreeMap<InputId, Arc<[u8]>>, id: &NodeId, bytes: Arc<[u8]>| {
        values.insert(ids::link(Layer::Fill, id).unwrap(), bytes);
    };
    put(
        &mut values,
        &shell_id().unwrap(),
        encoded(&shell_id().unwrap(), s.clone(), Vec::new()),
    );
    for l in 0..u32::try_from(s.seats.len()).unwrap() {
        let id = lines_id(l).unwrap();
        put(
            &mut values,
            &id,
            encoded(&id, lobe_lines(&s, l as usize).unwrap(), Vec::new()),
        );
    }
    let src = |values: &mut BTreeMap<InputId, Arc<[u8]>>, id: SourceId, bytes: Vec<u8>| {
        values.insert(InputId::Source(id), bytes.into());
    };
    for (path, v) in [
        (&COPLANAR_SET_PATH[..], r.coplanar_set),
        (&COPLANAR_TOL_PATH[..], r.coplanar_tol),
        (&JOINT_TOL_PATH[..], r.joint_tol),
        (&JOINT_ASPECT_PATH[..], r.joint_aspect),
        (&SEAM_W_PATH[..], seam_w),
    ] {
        src(
            &mut values,
            kit_path(path).unwrap(),
            graph::encode(&v).unwrap().into_bytes(),
        );
    }
    for &t in &towers {
        let path = crest_seam_path(t);
        src(
            &mut values,
            kit_path(&path).unwrap(),
            graph::encode(&on.contains(&t)).unwrap().into_bytes(),
        );
    }
    let finishes = Finishes::load(&skin::repo()).unwrap();
    for key in finish_keys(&towers).unwrap() {
        let (id, _, out) = finishes.source(&key).unwrap();
        src(&mut values, id, out.into_bytes());
    }
    let lobes: Vec<u32> = (0..u32::try_from(s.seats.len()).unwrap()).collect();
    let dom = build_domain(&BuildInputs::new(values.clone()), &lobes, k).unwrap();
    let doms = domains(&s, &r);
    assert_eq!(dom.facts, doms[k as usize]);
    put(
        &mut values,
        &domain_id(k).unwrap(),
        graph::encode(&dom).unwrap().into_bytes().into(),
    );
    let page = skin::page_keep_outs();
    let bounds = keepout::bounds_of(&page).unwrap().unwrap();
    let grid = TileGrid::new(bounds.min(), (bounds.max() - bounds.min()).length()).unwrap();
    let key = TileKey { i: 0, j: 0, k: 0 };
    let tile = TileKeepOuts::build(&grid, key, &[page.as_slice()]).unwrap();
    let tile_id = tile_node_id(seoul_core::element::TOOL, ids::SECTION, key).unwrap();
    put(&mut values, &tile_id, graph::encode(&tile).unwrap().into_bytes().into());
    let bay = 21;
    let base = skin::roof_page::registry(std::slice::from_ref(&page));
    let crest = CrestRules {
        seam_w,
        coplanar_set: r.coplanar_set,
        on: &on,
    };
    let mut lows: Vec<KeepOut> = Vec::new();
    let spec = |low: Vec<u32>| BaySpec {
        lobe: k,
        bay,
        towers: towers.clone(),
        tiles: vec![tile_id.clone()],
        low,
    };
    for b in [bay, bay + 1] {
        let low = build_low(
            &BuildInputs::new(values.clone()),
            &BaySpec {
                bay: b,
                ..spec(Vec::new())
            },
        )
        .unwrap();
        let pure = pure_bay(&s, &r, &dom.facts, (&base, &[]), b, Level::Low, crest);
        assert_eq!(low.facts, SkinOut::of(&pure));
        assert_eq!(low.rows.parts.len(), pure.parts.len());
        lows.extend(low.keep_outs.iter().cloned());
        put(
            &mut values,
            &low_id(k, b).unwrap(),
            graph::encode(&low).unwrap().into_bytes().into(),
        );
    }
    let high = build_high(&BuildInputs::new(values.clone()), &spec(vec![bay, bay + 1])).unwrap();
    let upper = skin::roof_page::registry(&[page.clone(), lows]);
    let pure = pure_bay(&s, &r, &dom.facts, (&upper, &[SKIN_INNER]), bay, Level::High, crest);
    assert_eq!(high.facts, SkinOut::of(&pure));
    assert_eq!(high.rows.parts.len(), pure.parts.len());
    assert!(
        high.facts
            .joints
            .iter()
            .any(|j| j.strip == seoul_roof::skin::part::StripId::Course(229))
    );
    put(
        &mut values,
        &crown_id().unwrap(),
        encoded(&crown_id().unwrap(), (), Vec::new()),
    );
    for t in &towers {
        let id = tower_kind_id(SLOT, *t).unwrap();
        put(&mut values, &id, encoded(&id, (), Vec::new()));
    }
    let cap = build_cap(&BuildInputs::new(values.clone()), towers[k as usize], k).unwrap();
    let crown_out = build_crown(&BuildInputs::new(values)).unwrap();
    println!(
        "through its inputs: bay {bay}'s high {} parts, {} keep-outs; cap {} parts; crown {} part",
        high.rows.parts.len(),
        high.keep_outs.len(),
        cap.rows.parts.len(),
        crown_out.rows.parts.len()
    );
    assert!(!cap.rows.parts.is_empty());
    assert_eq!(crown_out.rows.parts.len(), 1);
}
