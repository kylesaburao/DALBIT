//! The registry: keys and their order, the class filter, the typed errors, the grid's answers against a linear scan of
//! the same keep-outs, and determinism (producer lists in a shuffled order give identical entries and queries).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use geom::Vec3;
use keepout::{Entry, KeepOut, KeepOutError, KeepOutSource, Registry, bounds_of, number};
use support::{FIXTURE, Lcg, STRUCTURE, aabb, class, keep_out, owner, random_keep_out};

const CELL: f64 = 8.0;
const SEED: u64 = 6_203;
const PRODUCERS: usize = 30;
const PER_PRODUCER: usize = 6;
const QUERIES: usize = 60;
const SHUFFLES: usize = 5;

/// Producer lists, each one owner's keep-outs, of both classes.
fn producers(rng: &mut Lcg) -> Vec<Vec<KeepOut>> {
    (0..PRODUCERS)
        .map(|p| {
            let key = format!("p{p:02}");
            (0..PER_PRODUCER)
                .map(|n| random_keep_out(rng, &key, if n % 2 == 0 { STRUCTURE } else { FIXTURE }))
                .collect()
        })
        .collect()
}

fn keys(hits: &[keepout::Hit<'_>]) -> Vec<(String, usize)> {
    hits.iter()
        .map(|h| (h.keep_out.owner().as_str().to_owned(), h.index))
        .collect()
}

#[test]
fn keys_count_each_owners_keep_outs_in_list_order() {
    let a0 = keep_out("a", STRUCTURE, Vec3::ZERO, Vec3::new(1.0, 1.0, 1.0));
    let b0 = keep_out("b", STRUCTURE, Vec3::X, Vec3::new(1.0, 1.0, 1.0));
    let a1 = keep_out("a", FIXTURE, Vec3::Y, Vec3::new(1.0, 1.0, 1.0));
    let entries = number(&[vec![a0.clone(), b0.clone(), a1.clone()]]).unwrap();
    let got: Vec<(&str, usize, &KeepOut)> = entries
        .iter()
        .map(|e| (e.keep_out.owner().as_str(), e.index, &e.keep_out))
        .collect();
    let (oa, ob) = (owner("a"), owner("b"));
    assert_eq!(
        got,
        vec![(oa.as_str(), 0, &a0), (oa.as_str(), 1, &a1), (ob.as_str(), 0, &b0)]
    );
}

#[test]
fn one_owner_in_two_lists_is_an_error() {
    let a = keep_out("a", STRUCTURE, Vec3::ZERO, Vec3::new(1.0, 1.0, 1.0));
    let err = Registry::from_lists(&[vec![a.clone()], vec![a]], CELL).unwrap_err();
    assert!(matches!(err, KeepOutError::DuplicateKey { index: 0, .. }));
}

#[test]
fn queries_filter_by_class_and_region_in_key_order() {
    let lists = vec![
        vec![keep_out("b", STRUCTURE, Vec3::ZERO, Vec3::new(2.0, 2.0, 2.0))],
        vec![
            keep_out("a", FIXTURE, Vec3::new(0.5, 0.0, 0.0), Vec3::new(1.0, 1.0, 1.0)),
            keep_out("a", STRUCTURE, Vec3::new(40.0, 0.0, 0.0), Vec3::new(1.0, 1.0, 1.0)),
            keep_out("a", STRUCTURE, Vec3::new(-0.5, 0.0, 0.0), Vec3::new(1.0, 1.0, 1.0)),
        ],
    ];
    let reg = Registry::from_lists(&lists, CELL).unwrap();
    assert_eq!(reg.len(), 4);
    let region = aabb(Vec3::new(-1.0, -1.0, -1.0), Vec3::new(1.0, 1.0, 1.0));
    let both = reg.near(&region, &[class(STRUCTURE), class(FIXTURE)]).unwrap();
    let a = owner("a").as_str().to_owned();
    let b = owner("b").as_str().to_owned();
    assert_eq!(keys(&both), vec![(a.clone(), 0), (a.clone(), 2), (b.clone(), 0)]);
    let structure = reg.query(&region, &[class(STRUCTURE)]).unwrap();
    assert_eq!(structure.len(), 2);
    assert!(structure.iter().all(|k| k.class() == &class(STRUCTURE)));
    assert!(matches!(reg.query(&region, &[]), Err(KeepOutError::NoClasses { .. })));
    let slice: &[KeepOut] = &lists[1];
    assert!(matches!(slice.near(&region, &[]), Err(KeepOutError::NoClasses { .. })));
}

#[test]
fn bad_cell_size_is_an_error() {
    let lists: Vec<Vec<KeepOut>> = Vec::new();
    assert!(matches!(
        Registry::from_lists(&lists, 0.0),
        Err(KeepOutError::Spatial(_))
    ));
}

#[test]
fn the_grid_answers_as_a_scan_of_the_lists_and_entries() {
    let mut rng = Lcg(SEED);
    let lists = producers(&mut rng);
    let reg = Registry::from_lists(&lists, CELL).unwrap();
    let flat: Vec<KeepOut> = lists.iter().flatten().cloned().collect();
    let entries: Vec<Entry> = reg.entries().to_vec();
    let classes = [class(STRUCTURE)];
    for _ in 0..QUERIES {
        let c = Vec3::new(rng.range(-60.0, 60.0), rng.range(-60.0, 60.0), rng.range(-60.0, 60.0));
        let h = rng.range(0.0, 20.0);
        let region = aabb(c - Vec3::new(h, h, h), c + Vec3::new(h, h, h));
        let grid = keys(&reg.near(&region, &classes).unwrap());
        assert_eq!(grid, keys(&flat.as_slice().near(&region, &classes).unwrap()));
        assert_eq!(grid, keys(&entries.as_slice().near(&region, &classes).unwrap()));
        let mut sorted = grid.clone();
        sorted.sort();
        assert_eq!(grid, sorted, "key order");
    }
}

#[test]
fn shuffled_producers_give_identical_registries() {
    let mut rng = Lcg(SEED);
    let lists = producers(&mut rng);
    let reference = Registry::from_lists(&lists, CELL).unwrap();
    let region = aabb(Vec3::new(-20.0, -20.0, -20.0), Vec3::new(20.0, 20.0, 20.0));
    let classes = [class(FIXTURE), class(STRUCTURE)];
    let want = reference.query(&region, &classes).unwrap();
    assert!(!want.is_empty());
    for _ in 0..SHUFFLES {
        let shuffled = rng.shuffled(&lists);
        let reg = Registry::from_lists(&shuffled, CELL).unwrap();
        assert_eq!(reg.entries(), reference.entries());
        assert_eq!(reg.query(&region, &classes).unwrap(), want);
    }
}

#[test]
fn bounds_cover_every_keep_out() {
    assert_eq!(bounds_of(&[]).unwrap(), None);
    let a = keep_out("a", STRUCTURE, Vec3::ZERO, Vec3::new(2.0, 2.0, 2.0));
    let b = keep_out("a", STRUCTURE, Vec3::new(10.0, 0.0, 0.0), Vec3::new(2.0, 2.0, 2.0));
    let got = bounds_of(&[a.clone(), b.clone()]).unwrap().unwrap();
    assert_eq!(got, a.aabb().unwrap().union(&b.aabb().unwrap()));
}
