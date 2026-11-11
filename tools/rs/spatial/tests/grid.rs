//! Grid3 against brute force: random boxes from a fixed seed (a tiny inline LCG, no rand dependency), some spanning
//! many cells (the overflow list), at several cell sizes, through inserts and removals; and the typed errors.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::{Aabb3, Vec3};
use spatial::{Grid3, SpatialError};

/// Knuth's MMIX LCG constants.
const LCG_MUL: u64 = 6_364_136_223_846_793_005;
const LCG_ADD: u64 = 1_442_695_040_888_963_407;
const SEED: u64 = 62;
/// The boxes per run.
const ITEMS: u32 = 300;
/// The queries per run.
const QUERIES: u32 = 100;

struct Lcg(u64);

impl Lcg {
    /// A float in [0, 1) from the state's top 53 bits.
    fn next(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(LCG_MUL).wrapping_add(LCG_ADD);
        (self.0 >> 11) as f64 / (1u64 << 53) as f64
    }

    fn range(&mut self, lo: f64, hi: f64) -> f64 {
        lo + (hi - lo) * self.next()
    }

    /// A box in a 200-stud world: mostly small, one in ten large (many cells), some flat (zero thickness).
    fn aabb(&mut self) -> Aabb3 {
        let big = self.next() < 0.1;
        let reach = if big { 150.0 } else { 12.0 };
        let lo = Vec3::new(
            self.range(-100.0, 100.0),
            self.range(-100.0, 100.0),
            self.range(-20.0, 20.0),
        );
        let flat = self.next() < 0.05;
        let size = Vec3::new(
            self.range(0.0, reach),
            self.range(0.0, reach),
            if flat { 0.0 } else { self.range(0.0, reach) },
        );
        Aabb3::new(lo, lo + size).unwrap()
    }
}

fn brute_query(items: &[(u32, Aabb3)], q: &Aabb3) -> Vec<u32> {
    let mut out: Vec<u32> = items.iter().filter(|(_, b)| b.intersects(q)).map(|(i, _)| *i).collect();
    out.sort_unstable();
    out
}

fn brute_pairs(items: &[(u32, Aabb3)]) -> Vec<(u32, u32)> {
    let mut out = Vec::new();
    for (k, (a, x)) in items.iter().enumerate() {
        for (b, y) in items.iter().skip(k + 1) {
            if x.intersects(y) {
                out.push(((*a).min(*b), (*a).max(*b)));
            }
        }
    }
    out.sort_unstable();
    out
}

#[test]
fn matches_brute_force_at_several_cell_sizes() {
    for cell in [0.7, 4.0, 16.0, 64.0] {
        let mut rng = Lcg(SEED);
        let mut grid = Grid3::new(cell).unwrap();
        let mut items: Vec<(u32, Aabb3)> = Vec::new();
        for id in 0..ITEMS {
            let b = rng.aabb();
            grid.insert(id, b).unwrap();
            items.push((id, b));
        }
        // Remove every seventh and put a few back elsewhere.
        for id in (0..ITEMS).step_by(7) {
            let had = items.iter().position(|(i, _)| *i == id).unwrap();
            assert_eq!(grid.remove(id), Some(items.remove(had).1));
            if id % 2 == 0 {
                let b = rng.aabb();
                grid.insert(id, b).unwrap();
                items.push((id, b));
            }
        }
        assert_eq!(grid.remove(ITEMS + 1), None);
        assert_eq!(grid.pairs(), brute_pairs(&items), "cell {cell}");
        for _ in 0..QUERIES {
            let q = rng.aabb();
            assert_eq!(grid.query(&q).unwrap(), brute_query(&items, &q), "cell {cell}");
        }
        // A query wider than the cap scans every item.
        let all = Aabb3::new(Vec3::new(-500.0, -500.0, -500.0), Vec3::new(500.0, 500.0, 500.0)).unwrap();
        assert_eq!(grid.query(&all).unwrap().len(), items.len());
    }
}

#[test]
fn a_huge_box_goes_on_the_overflow_list() {
    // A cell of 1 and a box two million cells wide, far past MAX_CELLS_PER_ITEM: one entry, found by queries and
    // pairs.
    let mut grid = Grid3::new(1.0).unwrap();
    let huge = Aabb3::new(Vec3::new(-1e6, -1e6, -1e6), Vec3::new(1e6, 1e6, 1e6)).unwrap();
    grid.insert(1u32, huge).unwrap();
    let small = Aabb3::new(Vec3::new(3.0, 3.0, 3.0), Vec3::new(3.5, 3.5, 3.5)).unwrap();
    grid.insert(2, small).unwrap();
    assert_eq!(grid.query(&small).unwrap(), vec![1, 2]);
    assert_eq!(grid.pairs(), vec![(1, 2)]);
    assert_eq!(grid.remove(1), Some(huge));
    assert_eq!(grid.pairs(), Vec::<(u32, u32)>::new());
}

#[test]
fn typed_errors() {
    for bad in [0.0, -1.0, f64::NAN, f64::INFINITY] {
        assert!(matches!(Grid3::<u32>::new(bad), Err(SpatialError::InvalidCellSize(_))));
    }
    let mut grid = Grid3::new(1.0).unwrap();
    let b = Aabb3::new(Vec3::ZERO, Vec3::new(1.0, 1.0, 1.0)).unwrap();
    grid.insert(7u32, b).unwrap();
    assert_eq!(grid.insert(7, b), Err(SpatialError::DuplicateId));
    let far = Aabb3::new(Vec3::new(1e300, 0.0, 0.0), Vec3::new(1e300, 1.0, 1.0)).unwrap();
    assert_eq!(grid.insert(8, far), Err(SpatialError::CoordinateRange));
    assert_eq!(grid.query(&far), Err(SpatialError::CoordinateRange));
    assert_eq!(grid.cell_size(), 1.0);
}
