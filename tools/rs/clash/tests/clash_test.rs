//! The clash crate's behaviour, offline and deterministic (`cargo test -p clash`). Each test names the failure it
//! catches. The scenes are built here from blocks; the tolerances below are test values standing in for a
//! generator's named ones.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use cache::{Cache, Fingerprint, FingerprintBuilder};
use checks::{CheckId, ElementId, TierTable};
use clash::{
    Cells, Check, ContactKind, Contacts, Declaration, Element, Finding, Hidden, Kind, MemoryStore, Outcome, Params,
    Part, PartRef, Scope, Visibility, part_finding, run,
};
use geom::solid::Block;
use geom::{Frame, Mat3, RowAngles, Solid, Vec3};
use pyrandom::Random;

/// The touching and coplanar tolerance of these scenes.
const TOL: f64 = 0.001;
/// Parts this far apart touch (keepout's `CONTACT`).
const CLEARANCE: f64 = 0.0;
/// The grids' cells.
const CELLS: Cells = Cells {
    element: 16.0,
    part: 4.0,
};
/// The random scene's seed, element count, parts per element, spread and lattice step.
const SEED: i128 = 6201;
const RANDOM_ELEMENTS: usize = 60;
const MAX_PARTS: i64 = 6;
const SPREAD: f64 = 80.0;
const PART_SPREAD: f64 = 6.0;
const STEP: f64 = 0.5;
const MIN_SIZE: f64 = 0.5;
const MAX_SIZE: f64 = 5.0;
/// One random part in this many is turned.
const TURNED_ONE_IN: i64 = 4;
const MAX_YAW: f64 = 90.0;
/// A box longer than 64 cells of [`CELLS`], so it sits on the grid's overflow list.
const HUGE_LENGTH: f64 = 2000.0;
/// The overflowing element's id.
const HUGE: &str = "huge";
/// The scope of these tests' fingerprints.
const FP_DOMAIN: &str = "clash-test";
/// The disk cache's tool name.
const CACHE_TOOL: &str = "clash-test";

type Fin = &'static str;
type Scene = Vec<Element<String, Fin>>;

fn contact() -> Check {
    Check::Contact {
        tol: TOL,
        clearance: CLEARANCE,
    }
}

fn coplanar() -> Check {
    Check::Coplanar {
        tol: TOL,
        sliver: planar::sliver_area(TOL),
    }
}

fn params(check: Check, scope: Scope) -> Params {
    Params {
        check,
        cells: CELLS,
        scope,
    }
}

fn block(centre: [f64; 3], size: [f64; 3]) -> Solid {
    let frame = Frame {
        position: Vec3::new(centre[0], centre[1], centre[2]),
        rotation: Mat3::IDENTITY,
    };
    Solid::Block(Block::new(frame, Vec3::new(size[0], size[1], size[2])).unwrap())
}

fn turned(centre: [f64; 3], size: [f64; 3], yaw: f64) -> Solid {
    let frame = Frame::from_row(
        Vec3::new(centre[0], centre[1], centre[2]),
        RowAngles {
            yaw,
            pitch: 0.0,
            roll: 0.0,
        },
    );
    Solid::Block(Block::new(frame, Vec3::new(size[0], size[1], size[2])).unwrap())
}

fn fp(text: &str) -> Fingerprint {
    FingerprintBuilder::new(FP_DOMAIN).str(text).finish()
}

fn element(id: &str, parts: Vec<(Solid, Fin)>) -> Element<String, Fin> {
    Element {
        id: id.to_owned(),
        fingerprint: fp(id),
        parts: parts.into_iter().map(|(s, f)| Part::new(&s, f).unwrap()).collect(),
    }
}

fn is_opaque(f: &Fin) -> bool {
    *f != "glass"
}

fn is_textured(f: &Fin) -> bool {
    f.starts_with("tex-")
}

fn never(_: &Fin) -> bool {
    false
}

fn check_with(scene: &Scene, p: &Params, contacts: &Contacts<String>, vis: &Visibility<'_, Fin>) -> Outcome<String> {
    run(scene, p, contacts, vis, None).unwrap()
}

/// Every finding of an outcome, whatever list it landed in, sorted.
fn all_findings(o: &Outcome<String>) -> Vec<Finding<String>> {
    let mut all: Vec<Finding<String>> = o.counted.clone();
    all.extend(o.declared.iter().map(|(f, _, _)| f.clone()));
    all.extend(o.hidden.iter().map(|(f, _)| f.clone()));
    all.sort_by(|x, y| (&x.a, &x.b).cmp(&(&y.a, &y.b)));
    all
}

fn snap(v: f64) -> f64 {
    (v / STEP).round() * STEP
}

/// A seeded scene on a half-stud lattice, so parts touch and share face planes often; one turned part in four; one
/// huge box (the grid's overflow list) through the first part; negative coordinates throughout.
fn random_scene() -> Scene {
    let mut rng = Random::new(SEED);
    let mut scene = Vec::new();
    // The overflowing rod runs through the first part's centre, so it has findings.
    let mut rod_at: Option<[f64; 3]> = None;
    for e in 0..RANDOM_ELEMENTS {
        let c = [
            snap(rng.uniform(-SPREAD, SPREAD)),
            snap(rng.uniform(-SPREAD, SPREAD)),
            snap(rng.uniform(-SPREAD / 4.0, SPREAD / 4.0)),
        ];
        let n = rng.randint(1, MAX_PARTS).unwrap();
        let mut parts = Vec::new();
        for _ in 0..n {
            let at = [
                c[0] + snap(rng.uniform(-PART_SPREAD, PART_SPREAD)),
                c[1] + snap(rng.uniform(-PART_SPREAD, PART_SPREAD)),
                c[2] + snap(rng.uniform(-PART_SPREAD, PART_SPREAD)),
            ];
            let size = [
                snap(rng.uniform(MIN_SIZE, MAX_SIZE)).max(STEP),
                snap(rng.uniform(MIN_SIZE, MAX_SIZE)).max(STEP),
                snap(rng.uniform(MIN_SIZE, MAX_SIZE)).max(STEP),
            ];
            let solid = if rng.randint(1, TURNED_ONE_IN).unwrap() == 1 {
                turned(at, size, rng.uniform(0.0, MAX_YAW))
            } else {
                block(at, size)
            };
            rod_at.get_or_insert(at);
            parts.push((solid, "f"));
        }
        scene.push(element(&format!("e{e:03}"), parts));
    }
    let rod = rod_at.unwrap();
    scene.push(element(
        HUGE,
        vec![(block([0.0, rod[1], rod[2]], [HUGE_LENGTH, STEP, STEP]), "f")],
    ));
    scene
}

/// Every part pair of every element pair (an element with itself included), tested exactly with no prefilter at
/// all, in the run's order (lesser element, then lesser part, first). Returns the findings and the tests made.
fn all_pairs(scene: &Scene, check: &Check) -> (Vec<Finding<String>>, u64) {
    let mut sorted: Vec<&Element<String, Fin>> = scene.iter().collect();
    sorted.sort_by(|a, b| a.id.cmp(&b.id));
    let mut out = Vec::new();
    let mut tests = 0;
    for (i, ea) in sorted.iter().enumerate() {
        for eb in sorted.iter().skip(i) {
            let within = ea.id == eb.id;
            for (a, pa) in ea.parts.iter().enumerate() {
                for (b, pb) in eb.parts.iter().enumerate() {
                    if within && b <= a {
                        continue;
                    }
                    tests += 1;
                    if let Some(kind) = part_finding(pa, pb, check).unwrap() {
                        out.push(Finding {
                            a: PartRef::new(ea.id.clone(), a),
                            b: PartRef::new(eb.id.clone(), b),
                            kind,
                        });
                    }
                }
            }
        }
    }
    out.sort_by(|x, y| (&x.a, &x.b).cmp(&(&y.a, &y.b)));
    (out, tests)
}

/// Catches a broad phase that drops a pair: a cell or growth bug, the overflow list, negative cells, exactly touching
/// boxes or a turned part's box. Each check (a contact with a clearance of a lattice step, so bounds grow) must find
/// exactly what the all-pairs scan finds, between elements and on the overflowing box too, while testing fewer part
/// pairs; the counts print for the report (`--nocapture`).
#[test]
fn broad_phase_finds_every_all_pairs_finding() {
    let scene = random_scene();
    let vis = Visibility::new(&never, &never);
    let reaching = Check::Contact {
        tol: TOL,
        clearance: STEP,
    };
    for check in [contact(), reaching, coplanar()] {
        let o = check_with(&scene, &params(check, Scope::BetweenAndWithin), &Contacts::new(), &vis);
        let (expected, brute_tests) = all_pairs(&scene, &check);
        assert!(
            !expected.is_empty(),
            "{} finds nothing: the scene tests nothing",
            check.name()
        );
        assert_eq!(all_findings(&o), expected, "{}", check.name());
        if !matches!(check, Check::Coplanar { .. }) {
            assert!(
                expected.iter().any(|f| f.a.element != f.b.element),
                "no finding between elements"
            );
            let huge = |f: &Finding<String>| f.a.element == HUGE || f.b.element == HUGE;
            assert!(expected.iter().any(huge), "no finding on the overflowing box");
        }
        // Every part shares one finish and nothing is opaque: only the same-finish rule hides, and only coplanar pairs.
        let same_finish = o.hidden.iter().all(|(_, h)| *h == Hidden::SameFinish);
        assert!(same_finish, "nothing is opaque, so nothing is buried");
        let hides = matches!(check, Check::Coplanar { .. });
        assert_eq!(o.hidden.len(), if hides { expected.len() } else { 0 });
        assert!(o.stats.part_tests < brute_tests);
        eprintln!(
            "{} (reach {}): {} findings; broad phase {} element pairs, {} part tests; all-pairs {} part tests",
            check.name(),
            check.reach(),
            expected.len(),
            o.stats.element_pairs,
            o.stats.part_tests,
            brute_tests
        );
    }
}

/// Catches findings that change with the elements' input order (hash order or insertion order leaking out).
#[test]
fn input_order_does_not_change_the_outcome() {
    let scene = random_scene();
    let mut reversed = scene.clone();
    reversed.reverse();
    let vis = Visibility::new(&is_opaque, &is_textured);
    let p = params(contact(), Scope::BetweenAndWithin);
    let a = check_with(&scene, &p, &Contacts::new(), &vis);
    let b = check_with(&reversed, &p, &Contacts::new(), &vis);
    assert_eq!(a, b);
}

/// A scene of declared and undeclared contacts: a beam bearing on a column, a shoe overlapping its bearer, a lamp
/// declared on a wall it doesn't reach, and a rail against a post excepted by the tier table.
fn contact_scene() -> Scene {
    vec![
        element("beam", vec![(block([0.0, 0.0, 5.5], [8.0, 1.0, 1.0]), "steel")]),
        element("column", vec![(block([0.0, 0.0, 2.5], [1.0, 1.0, 5.0]), "steel")]),
        element("shoe", vec![(block([20.0, 0.0, 0.5], [2.0, 2.0, 1.0]), "steel")]),
        element("bearer", vec![(block([20.0, 0.0, 1.0], [1.0, 1.0, 1.0]), "steel")]),
        element("lamp", vec![(block([40.0, 0.0, 0.5], [1.0, 1.0, 1.0]), "brass")]),
        element("wall", vec![(block([50.0, 0.0, 0.5], [1.0, 1.0, 1.0]), "plaster")]),
        element("rail", vec![(block([60.0, 0.0, 0.5], [2.0, 1.0, 1.0]), "steel")]),
        element("post", vec![(block([61.5, 0.0, 0.5], [1.0, 1.0, 1.0]), "steel")]),
    ]
}

/// Catches declarations that don't excuse their pair, undeclared contacts that go unreported, a declared joint that
/// doesn't touch going unnoticed, and a tier-table exception vanishing instead of reaching the caller as excepted.
#[test]
fn declared_contacts_are_excused_and_undeclared_reported() {
    let scene = contact_scene();
    let check_id = CheckId::new("seoul.towers.contact").unwrap();
    let table = TierTable::parse("except seoul.towers.contact rail post  # the rail ends in the post\n").unwrap();
    let mut contacts = Contacts::new();
    contacts.declare_elements("column".to_owned(), "beam".to_owned(), ContactKind::Bearing);
    let lamp = PartRef::new("lamp".to_owned(), 0);
    let wall = PartRef::new("wall".to_owned(), 0);
    contacts
        .declare_parts(lamp.clone(), wall.clone(), ContactKind::Joint)
        .unwrap();
    let added = contacts.add_exceptions(&table, &check_id, |id: &ElementId| Some(id.as_str().to_owned()));
    assert_eq!(added, 1);

    let vis = Visibility::new(&is_opaque, &is_textured);
    let o = check_with(&scene, &params(contact(), Scope::Between), &contacts, &vis);

    let counted: Vec<(&str, &str)> = o
        .counted
        .iter()
        .map(|f| (f.a.element.as_str(), f.b.element.as_str()))
        .collect();
    assert_eq!(
        counted,
        vec![("bearer", "shoe")],
        "only the undeclared shoe on its bearer counts"
    );
    assert!(matches!(o.counted[0].kind, Kind::Overlap { .. }));

    let declared: Vec<(&str, &str, ContactKind)> = o
        .declared
        .iter()
        .map(|(f, _, k)| (f.a.element.as_str(), f.b.element.as_str(), *k))
        .collect();
    assert_eq!(
        declared,
        vec![
            ("beam", "column", ContactKind::Bearing),
            ("post", "rail", ContactKind::Exception)
        ]
    );
    assert!(
        matches!(o.declared[0].0.kind, Kind::Touch { .. }),
        "the beam sits on the column"
    );
    assert_eq!(o.unmet, vec![(Declaration::Parts(lamp, wall), ContactKind::Joint)]);
}

/// Catches a touch that ignores the tolerance on the gap side: parts half a tolerance apart (a lattice rounding) and a
/// turned block seated on a face both touch with a clearance of 0, and parts a clearance plus a tolerance apart don't.
#[test]
fn a_touch_holds_within_the_tolerance() {
    let left = Part::new(&block([0.0, 0.0, 0.0], [1.0, 1.0, 1.0]), "steel").unwrap();
    let near = Part::new(&block([1.0 + TOL / 2.0, 0.0, 0.0], [1.0, 1.0, 1.0]), "steel").unwrap();
    let seated = Part::new(&turned([0.0, 0.0, 1.0], [0.5, 0.5, 1.0], MAX_YAW / 2.0), "steel").unwrap();
    let far = Part::new(&block([1.0 + 2.0 * TOL, 0.0, 0.0], [1.0, 1.0, 1.0]), "steel").unwrap();
    assert!(matches!(
        part_finding(&left, &near, &contact()).unwrap(),
        Some(Kind::Touch { .. })
    ));
    assert!(matches!(
        part_finding(&left, &seated, &contact()).unwrap(),
        Some(Kind::Touch { .. })
    ));
    assert_eq!(part_finding(&left, &far, &contact()).unwrap(), None);
}

/// Catches a part declared in contact with itself being accepted.
#[test]
fn a_part_cannot_contact_itself() {
    let mut contacts: Contacts<String> = Contacts::new();
    let p = PartRef::new("beam".to_owned(), 0);
    assert!(contacts.declare_parts(p.clone(), p, ContactKind::Joint).is_err());
}

/// Two slabs whose top faces share 8 square studs in one plane, in the given finishes.
fn coplanar_pair(fa: Fin, fb: Fin) -> Scene {
    vec![
        element("a", vec![(block([0.0, 0.0, 0.0], [4.0, 4.0, 1.0]), fa)]),
        element("b", vec![(block([2.0, 0.0, 0.0], [4.0, 4.0, 1.0]), fb)]),
    ]
}

/// Catches same-finish coplanar pairs counted (they can't z-fight visibly), different finishes not counted, and the
/// textured switch not reaching the classifier from the call site.
#[test]
fn coplanar_counts_only_different_finishes() {
    let p = params(coplanar(), Scope::Between);
    let none = Contacts::new();
    let vis = Visibility::new(&is_opaque, &is_textured);

    let same = check_with(&coplanar_pair("brick", "brick"), &p, &none, &vis);
    assert!(same.counted.is_empty());
    assert!(!same.hidden.is_empty());
    assert!(same.hidden.iter().all(|(_, h)| *h == Hidden::SameFinish));

    let different = check_with(&coplanar_pair("brick", "stone"), &p, &none, &vis);
    assert!(!different.counted.is_empty());
    assert!(different.hidden.is_empty());
    assert!(
        different
            .counted
            .iter()
            .all(|f| matches!(f.kind, Kind::Coplanar { .. }))
    );

    let textured = coplanar_pair("tex-wood", "tex-wood");
    assert!(!vis.textured_same_finish_counts(), "the switch defaults off");
    assert!(check_with(&textured, &p, &none, &vis).counted.is_empty());
    let on = Visibility::new(&is_opaque, &is_textured).with_textured_same_finish_counts(true);
    assert!(!check_with(&textured, &p, &none, &on).counted.is_empty());
}

/// Catches an overlap buried in an opaque solid being counted, a see-through cover burying it, and a coplanar patch
/// flush with a cover's face (which still shows) being called buried.
#[test]
fn buried_overlaps_are_not_counted() {
    let p = params(contact(), Scope::Between);
    let none = Contacts::new();
    let vis = Visibility::new(&is_opaque, &is_textured);
    let inside = |cover: Fin| -> Scene {
        vec![
            element("pin", vec![(block([0.0, 0.0, 0.0], [1.0, 1.0, 1.0]), "steel")]),
            element("plug", vec![(block([0.5, 0.0, 0.0], [1.0, 1.0, 1.0]), "steel")]),
            element("slab", vec![(block([0.0, 0.0, 0.0], [10.0, 10.0, 10.0]), cover)]),
        ]
    };
    let o = check_with(&inside("concrete"), &p, &none, &vis);
    let pin_plug = |f: &Finding<String>| f.a.element == "pin" && f.b.element == "plug";
    assert!(!o.counted.iter().any(pin_plug));
    let by = o.hidden.iter().find(|(f, _)| pin_plug(f)).map(|(_, h)| h.clone());
    assert_eq!(
        by,
        Some(Hidden::Buried {
            by: PartRef::new("slab".to_owned(), 0)
        })
    );

    let glass = check_with(&inside("glass"), &p, &none, &vis);
    assert!(glass.counted.iter().any(pin_plug), "glass buries nothing");

    // Two panels flush with the slab's top face, sharing a patch of it: in the slab's solid but on its face.
    let flush: Scene = vec![
        element("pa", vec![(block([0.0, 0.0, 4.5], [2.0, 2.0, 1.0]), "brick")]),
        element("pb", vec![(block([1.0, 0.0, 4.5], [2.0, 2.0, 1.0]), "stone")]),
        element("slab", vec![(block([0.0, 0.0, 0.0], [10.0, 10.0, 10.0]), "concrete")]),
    ];
    let o = check_with(&flush, &params(coplanar(), Scope::Between), &none, &vis);
    let panels = |f: &Finding<String>| f.a.element == "pa" && f.b.element == "pb";
    assert!(o.counted.iter().any(panels), "a patch on the cover's face shows");
}

/// A row of elements, each touching the next, the middle one in two parts.
fn row_scene() -> Scene {
    (0..5)
        .map(|i| {
            let x = f64::from(i) * 2.0;
            let mut parts = vec![(block([x, 0.0, 0.0], [2.0, 1.0, 1.0]), "steel")];
            if i == 2 {
                parts.push((block([x, 0.0, 1.0], [2.0, 1.0, 1.0]), "steel"));
            }
            element(&format!("r{i}"), parts)
        })
        .collect()
}

/// Catches a cache that re-tests unchanged pairs, or misses that a changed element's pairs need re-testing: with one
/// fingerprint changed, only that element's pairs (its two neighbours and itself) run the narrow phase again,
/// counted by the run's stats, and the outcome is the same as a cold run's.
#[test]
fn a_changed_fingerprint_reruns_only_its_pairs() {
    let mut scene = row_scene();
    let p = params(contact(), Scope::BetweenAndWithin);
    let none = Contacts::new();
    let vis = Visibility::new(&is_opaque, &is_textured);
    let store = MemoryStore::new();

    let cold = run(&scene, &p, &none, &vis, Some(&store)).unwrap();
    // Four neighbour pairs and the middle element with itself.
    assert_eq!(cold.stats.element_pairs, 5);
    assert_eq!((cold.stats.computed_pairs, cold.stats.cached_pairs), (5, 0));
    assert_eq!(store.len(), 5);

    let warm = run(&scene, &p, &none, &vis, Some(&store)).unwrap();
    assert_eq!((warm.stats.computed_pairs, warm.stats.cached_pairs), (0, 5));
    assert_eq!(warm.stats.part_tests, 0);
    assert_eq!(warm.counted, cold.counted);
    assert_eq!(warm.declared, cold.declared);
    assert_eq!(warm.hidden, cold.hidden);

    scene[2].fingerprint = fp("r2 changed");
    let changed = run(&scene, &p, &none, &vis, Some(&store)).unwrap();
    assert_eq!((changed.stats.computed_pairs, changed.stats.cached_pairs), (3, 2));
    assert_eq!(changed.counted, cold.counted);
    assert_eq!(store.len(), 5, "a new result replaces its pair's entry");
}

/// Catches the disk cache keeping more than one entry per pair, or a warm run on it re-testing pairs.
#[test]
fn the_disk_cache_keeps_one_entry_per_pair() {
    let root = std::path::Path::new(env!("CARGO_TARGET_TMPDIR")).join("clash-disk-cache");
    let cache = Cache::open(&root, CACHE_TOOL).unwrap();
    cache.clear().unwrap();
    let mut scene = row_scene();
    let p = params(contact(), Scope::BetweenAndWithin);
    let none = Contacts::new();
    let vis = Visibility::new(&is_opaque, &is_textured);
    let entries = |c: &Cache| std::fs::read_dir(c.dir()).unwrap().count();

    let cold = run(&scene, &p, &none, &vis, Some(&cache)).unwrap();
    assert_eq!(entries(&cache), cold.stats.element_pairs);
    let warm = run(&scene, &p, &none, &vis, Some(&cache)).unwrap();
    assert_eq!(warm.stats.cached_pairs, cold.stats.element_pairs);
    assert_eq!(warm.counted, cold.counted);

    scene[2].fingerprint = fp("r2 changed");
    let changed = run(&scene, &p, &none, &vis, Some(&cache)).unwrap();
    assert_eq!(changed.stats.computed_pairs, 3);
    assert_eq!(entries(&cache), cold.stats.element_pairs);
    cache.clear().unwrap();
}

/// Catches two elements with one id being accepted (their pairs would share cache entries).
#[test]
fn duplicate_element_ids_are_refused() {
    let scene: Scene = vec![
        element("x", vec![(block([0.0, 0.0, 0.0], [1.0, 1.0, 1.0]), "f")]),
        element("x", vec![(block([5.0, 0.0, 0.0], [1.0, 1.0, 1.0]), "f")]),
    ];
    let vis = Visibility::new(&is_opaque, &is_textured);
    assert!(run(&scene, &params(contact(), Scope::Between), &Contacts::new(), &vis, None).is_err());
}
