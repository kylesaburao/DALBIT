//! The deck against the committed Roof pages (package P16; inputs `tests/deck`): each lobe's cover and runs, and the
//! boards laid against the page's members, lattice, nodes and skin.
//!
//! - The runs: every lobe's bays as the Python's (35 fan bays and 1 strip per lobe on the pages), asserted.
//! - The boards: per run, the Python's and the Rust's board counts; the boards both lay, by sourceId, their part
//!   counts and how far their parts' centres stand apart (printed; design rows C3, C6 and C7 change boards, so the
//!   differences are the diff report's).
//! - The three kept boards `house.roof.deck.1.1.000.001` to `.003` (decision 12) are laid, asserted.
//! - The invariants: no laid part meets a `structure`, `lattice` or `node` keep-out past `PEN_TOL` (counted, asserted);
//!   the boards lost at source, the misfits by id (design row F4), the run ends still short of S and the windows that
//!   took the two-pass form (printed).
//!
//! One run per pass of lobe 1 by default; the whole deck, with its timing:
//! cargo test --release -p seoul-roof --test deck_oracle -- --ignored --nocapture
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod deck;

use std::collections::BTreeMap;
use std::sync::Arc;
use std::time::Instant;

use geom::Prepared;
use graph::{BuildInputs, InputId, NodeId};
use keepout::{KeepOut, KeepOutSource, Registry, TileGrid, TileKeepOuts, TileKey, clash_prepared, tile_node_id};
use plandiff::MOVE_TOL;
use seoul_core::consts::RoofDims;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_ASPECT_PATH, JOINT_TOL_PATH, SEAM_W_PATH};
use seoul_core::facts::RoofBand;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::sources::kit_path;
use seoul_core::tolerance::COPLANAR_TOL_PATH;
use seoul_roof::ElementOut;
use seoul_roof::deck::consts::{DeckRules, PASS_FAN, PASS_STRIP};
use seoul_roof::deck::cover::{DeckCover, Hub, build_cover, cover_id, deck_cover};
use seoul_roof::deck::fit::FitCtx;
use seoul_roof::deck::lay::{LaidBoard, LiftSource};
use seoul_roof::deck::lift::solid_of;
use seoul_roof::deck::run::{RunFacts, RunSpec, build_run, deck_run};
use seoul_roof::lattice::lines::lobe_lines;
use seoul_roof::lattice::lines_id;
use seoul_roof::names::ids;
use seoul_roof::names::keepout::{LATTICE, NODE, SKIN_INNER, STRUCTURE, class};
use seoul_roof::names::kinds::{Layer, SLOT as SLOT_KIND};
use seoul_roof::names::rows::board_id;
use seoul_roof::primaries::slot::SlotLines;
use seoul_roof::primaries::{shell_id, tower_kind_id};
use seoul_roof::spines::crown::{CrownFacts, hub_keep_out};
use seoul_roof::spines::crown_id;
use seoul_roofshell::ShellData;

/// The Python's fan bays per lobe on the pages.
const FAN_BAYS: usize = 35;
/// Its strips per lobe.
const STRIPS: usize = 1;
/// The lobe of the three kept boards.
const KEPT_LOBE: u32 = 1;
/// How many kept boards.
const KEPT: u32 = 3;
/// How many lines of a list to print.
const SHOWN: usize = 12;

/// The covers of every lobe.
fn covers(shell: &ShellData, rules: &DeckRules) -> Vec<DeckCover> {
    let hub = Hub {
        c: shell.root,
        r: RoofDims::HUB_CLEAR,
    };
    (0..shell.edges.len())
        .map(|k| deck_cover(&lobe_lines(shell, k).unwrap(), shell, hub, &[], rules).unwrap())
        .collect()
}

/// One run laid against the page's keep-outs.
fn lay(
    shell: &ShellData,
    rules: &DeckRules,
    reg: &Registry,
    cover: &DeckCover,
    pass: u32,
    index: u32,
) -> (Vec<LaidBoard>, RunFacts) {
    let bay = cover.bays.iter().find(|b| b.pass == pass && b.index == index).unwrap();
    let sz = rules.sizes();
    let ctx = FitCtx {
        shell,
        bay,
        rules,
        sz: &sz,
    };
    let over = [class(STRUCTURE).unwrap(), class(LATTICE).unwrap(), class(NODE).unwrap()];
    let under = [class(SKIN_INNER).unwrap()];
    let src = LiftSource {
        source: reg,
        over: &over,
        under: &under,
    };
    deck_run(&ctx, &src).unwrap()
}

/// The laid parts that meet a `structure`, `lattice` or `node` keep-out past `PEN_TOL`.
fn meets(boards: &[LaidBoard], reg: &Registry, rules: &DeckRules) -> Vec<String> {
    let over = [class(STRUCTURE).unwrap(), class(LATTICE).unwrap(), class(NODE).unwrap()];
    let mut out = Vec::new();
    for b in boards {
        for (s, w) in &b.parts {
            let solid = solid_of(s, *w).unwrap();
            let mine = Prepared::new(&solid).unwrap();
            for h in reg.near(&solid.aabb().unwrap(), &over).unwrap() {
                if clash_prepared(&mine, &h.prepare().unwrap(), rules.pen_tol).unwrap() {
                    out.push(format!("{} x {}", b.fact.sid, h.keep_out.class().as_str()));
                }
            }
        }
    }
    out
}

/// Every lobe's runs are the Python's.
fn same_runs(covers: &[DeckCover], page: &deck::Page) {
    let mut py: BTreeMap<(u32, u32), std::collections::BTreeSet<u32>> = BTreeMap::new();
    for sid in page.boards.keys() {
        let (lobe, pass, bay) = deck::run_of(sid);
        py.entry((lobe, pass)).or_default().insert(bay);
    }
    for c in covers {
        let fan = c.bays.iter().filter(|b| b.pass == PASS_FAN).count();
        let strip = c.bays.iter().filter(|b| b.pass == PASS_STRIP).count();
        println!("lobe {}: {fan} fan bays, {strip} strips", c.lobe);
        assert_eq!((fan, strip), (FAN_BAYS, STRIPS), "lobe {}", c.lobe);
        for pass in [PASS_FAN, PASS_STRIP] {
            let ours: std::collections::BTreeSet<u32> =
                c.bays.iter().filter(|b| b.pass == pass).map(|b| b.index).collect();
            assert_eq!(Some(&ours), py.get(&(c.lobe, pass)), "lobe {} pass {pass}", c.lobe);
        }
    }
}

/// What a set of runs gives, against the page.
#[derive(Default)]
struct Tally {
    runs: usize,
    boards: usize,
    py_boards: usize,
    count_off: Vec<String>,
    same_parts: usize,
    parts_off: usize,
    worst_move: (f64, String),
    lost: Vec<String>,
    misfits: Vec<String>,
    ends_off: usize,
    ends_worst: f64,
    ends_list: Vec<(f64, String, bool)>,
    moved: usize,
    two_pass: u32,
    lifted: usize,
    capped: usize,
    meets: Vec<String>,
    sids: std::collections::BTreeSet<String>,
}

impl Tally {
    fn add(
        &mut self,
        key: (u32, u32, u32),
        boards: &[LaidBoard],
        facts: &RunFacts,
        page: &deck::Page,
        reg: &Registry,
        rules: &DeckRules,
    ) {
        self.runs += 1;
        let py: Vec<&String> = page.boards.keys().filter(|s| deck::run_of(s) == key).collect();
        self.py_boards += py.len();
        self.boards += boards.len();
        let ours = facts.boards.len() + facts.lost.len();
        let same_count = ours == py.len();
        if !same_count {
            self.count_off
                .push(format!("{key:?}: python {}, rust {ours}", py.len()));
        }
        for b in boards {
            self.sids.insert(b.fact.sid.clone());
            let Some(theirs) = page.boards.get(&b.fact.sid).filter(|_| same_count) else {
                continue;
            };
            if theirs.len() != b.parts.len() {
                self.parts_off += 1;
                continue;
            }
            self.same_parts += 1;
            let mut a: Vec<[f64; 3]> = b.parts.iter().map(|(s, _)| s.c.to_array()).collect();
            let mut t: Vec<[f64; 3]> = theirs.iter().map(|p| p.centre_f64()).collect();
            a.sort_by(|x, y| x.partial_cmp(y).unwrap());
            t.sort_by(|x, y| x.partial_cmp(y).unwrap());
            let mut most: f64 = 0.0;
            for (x, y) in a.iter().zip(&t) {
                most = most.max(((x[0] - y[0]).powi(2) + (x[1] - y[1]).powi(2) + (x[2] - y[2]).powi(2)).sqrt());
            }
            self.moved += usize::from(most > MOVE_TOL);
            if most > self.worst_move.0 {
                self.worst_move = (most, b.fact.sid.clone());
            }
        }
        for l in &facts.lost {
            self.lost.push(format!("{} ({:?}, lift {:.3})", l.sid, l.why, l.lift));
        }
        for b in &facts.boards {
            if b.misfit {
                self.misfits.push(b.sid.clone());
            }
            self.lifted += usize::from(b.lift > 0.0);
            self.capped += usize::from(b.capped > 0.0);
        }
        self.ends_off += facts.ends_off.len();
        self.ends_worst = facts.ends_off.iter().fold(self.ends_worst, |m, e| m.max(e.1));
        for &(k, off) in &facts.ends_off {
            let sid = board_id(key.0, key.1, key.2, 0);
            let mis = facts
                .boards
                .iter()
                .any(|b| b.misfit && b.length > 0.0 && b.sid.starts_with(&sid[..sid.len() - 3]));
            self.ends_list
                .push((off, format!("{}{:03}", &sid[..sid.len() - 3], k + 1), mis));
        }
        self.two_pass += facts.counts.window_two_pass;
        self.meets.extend(meets(boards, reg, rules));
    }

    fn print(&self) {
        println!(
            "deck: {} runs, {} boards laid (python {}), {} lost, {} misfits, {} lifted, {} capped by the skin",
            self.runs,
            self.boards,
            self.py_boards,
            self.lost.len(),
            self.misfits.len(),
            self.lifted,
            self.capped
        );
        println!(
            "in runs of the Python's board count, boards by id with its part count {}, other part counts {}; {} with a \
             part's centre moved past the diff's 0.1 (MOVE_TOL), the most {:.4} ({})",
            self.same_parts, self.parts_off, self.moved, self.worst_move.0, self.worst_move.1
        );
        println!(
            "runs whose board count differs ({}): {:?}",
            self.count_off.len(),
            &self.count_off[..self.count_off.len().min(SHOWN)]
        );
        println!("lost ({}): {:?}", self.lost.len(), self.lost);
        println!("misfits ({}): {:?}", self.misfits.len(), self.misfits);
        println!(
            "boards still short of S after the re-lay: {} (the most {:.4} off its chord); two-pass windows: {}",
            self.ends_off, self.ends_worst, self.two_pass
        );
        let mut ends = self.ends_list.clone();
        ends.sort_by(|a, b| b.0.total_cmp(&a.0));
        let over = |x: f64| ends.iter().filter(|e| e.0 > x).count();
        println!(
            "  of them past JOINT_TOL {}, past MOVE_TOL {}; the worst (off, cut place, run has a misfit): {:?}",
            over(deck::rules().joint_tol),
            over(MOVE_TOL),
            &ends[..ends.len().min(SHOWN)]
        );
        println!(
            "parts meeting structure, lattice or node past PEN_TOL ({}): {:?}",
            self.meets.len(),
            &self.meets[..self.meets.len().min(SHOWN)]
        );
    }
}

#[test]
fn one_run_per_pass_of_lobe_1() {
    let (shell, rules) = (deck::shell(), deck::rules());
    let page = deck::page(&rules);
    let reg = page.registry();
    let covers = covers(&shell, &rules);
    same_runs(&covers, &page);
    let cover = &covers[KEPT_LOBE as usize];
    let mut tally = Tally::default();
    for (pass, index) in [(PASS_STRIP, 0), (PASS_FAN, 0), (PASS_FAN, 17)] {
        let (boards, facts) = lay(&shell, &rules, &reg, cover, pass, index);
        tally.add((KEPT_LOBE, pass, index), &boards, &facts, &page, &reg, &rules);
    }
    tally.print();
    for n in 1..=KEPT {
        let sid = board_id(KEPT_LOBE, PASS_STRIP, 0, n);
        assert!(tally.sids.contains(&sid), "the kept board {sid} is laid");
    }
    assert!(tally.meets.is_empty());
}

#[test]
#[ignore = "the whole deck, about a minute in release"]
fn the_whole_deck() {
    let (shell, rules) = (deck::shell(), deck::rules());
    let page = deck::page(&rules);
    let reg = page.registry();
    let t = Instant::now();
    let covers = covers(&shell, &rules);
    same_runs(&covers, &page);
    let mut tally = Tally::default();
    let mut laid = Vec::new();
    for c in &covers {
        for b in &c.bays {
            laid.push(((c.lobe, b.pass, b.index), lay(&shell, &rules, &reg, c, b.pass, b.index)));
        }
    }
    let took = t.elapsed();
    for (key, (boards, facts)) in &laid {
        tally.add(*key, boards, facts, &page, &reg, &rules);
    }
    tally.print();
    println!("the deck built in {took:?} (one thread)");
    for n in 1..=KEPT {
        let sid = board_id(KEPT_LOBE, PASS_STRIP, 0, n);
        assert!(tally.sids.contains(&sid), "the kept board {sid} is laid");
    }
    assert!(tally.meets.is_empty());
}

/// An element with no rows holding `facts` and `keep_outs`, encoded as a node's output.
fn encoded<T: serde::Serialize>(id: &NodeId, facts: T, keep_outs: Vec<KeepOut>) -> Arc<[u8]> {
    let out = ElementOut {
        rows: seoul_core::ElementRows::new(seoul_core::ElementId::new(id.as_str()).unwrap()),
        keep_outs,
        facts,
        layout: (),
    };
    graph::encode(&out).unwrap().into_bytes().into()
}

/// The two node kinds built through their graph inputs give what the pure functions give: lobe 1's cover (its hub the
/// crown's keep-out, its slots none) and its first strip's run (its tile one tile holding the page's keep-outs).
#[test]
fn the_nodes_build_through_their_inputs() {
    let (shell, rules) = (deck::shell(), deck::rules());
    let page = deck::page(&rules);
    let k = KEPT_LOBE;
    let lines = lobe_lines(&shell, k as usize).unwrap();
    let mut values: BTreeMap<InputId, Arc<[u8]>> = BTreeMap::new();
    let mut put = |id: &NodeId, bytes: Arc<[u8]>| {
        values.insert(ids::link(Layer::Fill, id).unwrap(), bytes);
    };
    put(
        &shell_id().unwrap(),
        encoded(&shell_id().unwrap(), shell.clone(), Vec::new()),
    );
    put(
        &lines_id(k).unwrap(),
        encoded(&lines_id(k).unwrap(), lines.clone(), Vec::new()),
    );
    let crown = crown_id().unwrap();
    let hub = hub_keep_out(&crown, shell.root, 0.0, 1.0).unwrap();
    let crown_facts = CrownFacts {
        hexagon: Vec::new(),
        z0: 0.0,
        z1: 1.0,
        pieces: Vec::new(),
    };
    put(&crown, encoded(&crown, crown_facts, vec![hub]));
    for t in TowerKey::ALL {
        let id = tower_kind_id(SLOT_KIND, t).unwrap();
        let lines = SlotLines {
            band: RoofBand { z0: 0.0, z1: 1.0 },
            heights: Vec::new(),
            outlines: Vec::new(),
        };
        put(&id, encoded(&id, lines, Vec::new()));
    }
    let lists: Vec<&[KeepOut]> = page.keep_outs.iter().map(Vec::as_slice).collect();
    let all: Vec<KeepOut> = page.keep_outs.iter().flatten().cloned().collect();
    let bounds = keepout::bounds_of(&all).unwrap().unwrap();
    let grid = TileGrid::new(bounds.min(), (bounds.max() - bounds.min()).length()).unwrap();
    let key = TileKey { i: 0, j: 0, k: 0 };
    let tile = TileKeepOuts::build(&grid, key, &lists).unwrap();
    let tile_id = tile_node_id(seoul_core::element::TOOL, ids::SECTION, key).unwrap();
    values.insert(
        ids::link(Layer::Fill, &tile_id).unwrap(),
        graph::encode(&tile).unwrap().into_bytes().into(),
    );
    for (path, v) in [
        (&SEAM_W_PATH[..], rules.seam_w),
        (&JOINT_TOL_PATH[..], rules.joint_tol),
        (&COPLANAR_SET_PATH[..], rules.coplanar_set),
        (&COPLANAR_TOL_PATH[..], rules.pen_tol),
        (&JOINT_ASPECT_PATH[..], rules.joint_aspect),
    ] {
        values.insert(
            InputId::Source(kit_path(path).unwrap()),
            graph::encode(&v).unwrap().into_bytes().into(),
        );
    }
    let cover = build_cover(&BuildInputs::new(values.clone()), k, &TowerKey::ALL).unwrap();
    let want = &covers(&shell, &rules)[k as usize];
    assert_eq!(&cover.facts, want);
    values.insert(
        ids::link(Layer::Fill, &cover_id(k).unwrap()).unwrap(),
        graph::encode(&cover).unwrap().into_bytes().into(),
    );
    let spec = RunSpec {
        lobe: k,
        pass: PASS_STRIP,
        bay: 0,
        tiles: vec![tile_id],
    };
    let built = build_run(&BuildInputs::new(values), &spec).unwrap();
    let (boards, facts) = lay(&shell, &rules, &page.registry(), want, PASS_STRIP, 0);
    assert_eq!(built.facts, facts);
    assert_eq!(
        built.rows.parts.len(),
        boards.iter().map(|b| b.parts.len()).sum::<usize>()
    );
    assert!(built.keep_outs.is_empty());
    println!(
        "lobe {k}'s first strip through its inputs: {} boards, {} parts",
        facts.boards.len(),
        built.rows.parts.len()
    );
}
