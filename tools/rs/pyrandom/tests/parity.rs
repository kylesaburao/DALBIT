//! Regression for [`Random`] against a committed snapshot of its own output ([`SNAPSHOT`]): each [`Program`] runs one
//! list of calls on a generator under every seed in [`seeds`], and every result must match the snapshot's line exactly
//! (floats by their 64-bit patterns, refusals by their message). A line is `<program><TAB><seed index><TAB><call
//! index><TAB><result>`, in call order. A change to a result fails here until the snapshot is rewritten with
//! `CARGO_BUILD_JOBS=2 cargo test -p pyrandom --test parity -- --ignored bless_snapshot`. No Python runs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::path::PathBuf;

use pyrandom::Random;

/// The snapshot, relative to the crate.
const SNAPSHOT: &str = "tests/fixtures/programs.tsv";

/// The int seeds every program runs under: zero, the plan's kind of small seed, one over 2^32, negatives, one over 2^64
/// and the generators' own seeds.
const INT_SEEDS: [i128; 9] = [
    0,
    1,
    4207,
    (1 << 32) + 5,
    (1 << 40) + 12_345,
    -4207,
    -1,
    (1 << 64) + 7,
    20_261_030,
];

/// The str seeds every program runs under: empty; the strings the plan generators seed with (district_plan.py's
/// `lot_rng` and `st_maple`, maple_plan.py's limb stream and skyceiling_plan.py's `rng` and `shape_rng`, built from
/// their formats); an int's digits, which seed differently from the int; and unicode.
const TEXT_SEEDS: [&str; 15] = [
    "",
    "20261030 SW S",
    "20261030 DALBIT Dalbit back alley N",
    "20261030 SE back",
    "20261030 edge W",
    "20261035 12.000 -146.500",
    "12.000 -146.500 0 7.250000",
    "-393.125 100.000 0 11.062500",
    "2026103016:birobong:1",
    "2026103016:birobong",
    "2026103016:clefts:2",
    "2026103016:forest3g",
    "4207",
    "\u{b2ec}\u{bc1b} Moonlight \u{1f319} \u{fc}n\u{ef}c\u{f6}d\u{e9}",
    "\0 nul and \"quotes\" and 'apostrophes' \\ \n",
];

/// The long str seeds' text and repeats: about 20 KB of ASCII, and unicode of every UTF-8 width.
const LONG_ASCII: &str = "moonlight ";
const LONG_ASCII_REPEATS: usize = 2000;
const LONG_UNICODE: &str = "a\u{e9}\u{b2ec}\u{1f319}";
const LONG_UNICODE_REPEATS: usize = 999;

/// A seed a program runs under.
#[derive(Clone, Debug)]
enum Seed {
    Int(i128),
    Text(String),
}

impl Seed {
    /// A generator seeded with it.
    fn random(&self) -> Random {
        match self {
            Self::Int(n) => Random::new(*n),
            Self::Text(s) => Random::new_str(s),
        }
    }
}

/// Every seed: the int seeds, the str seeds and the long str seeds.
fn seeds() -> Vec<Seed> {
    let mut out: Vec<Seed> = INT_SEEDS.into_iter().map(Seed::Int).collect();
    out.extend(TEXT_SEEDS.into_iter().map(|s| Seed::Text(s.to_string())));
    out.push(Seed::Text(LONG_ASCII.repeat(LONG_ASCII_REPEATS)));
    out.push(Seed::Text(LONG_UNICODE.repeat(LONG_UNICODE_REPEATS)));
    out
}

/// `random()` calls per seed: each draws two words, so 700 calls cross the 624-word state's twist twice.
const RANDOM_CALLS: usize = 700;

/// One call on the generator.
#[derive(Clone, Copy, Debug)]
enum Op {
    Random,
    Bits(u32),
    Below(u128),
    RangeBelow(i64),
    Range(i64, i64, i64),
    Int(i64, i64),
    Uniform(f64, f64),
    Choice(usize),
    Sample(usize, usize),
    Reseed(i128),
    ReseedText(&'static str),
}

/// An op's result as one line: an int, a float's bits, a bracketed list, `seeded`, or `ERR <message>`.
fn result_line(r: &mut Random, op: Op) -> String {
    let text = |v: Result<i64, pyrandom::Error>| v.map_or_else(|e| format!("ERR {e}"), |v| v.to_string());
    match op {
        Op::Random => r.random().to_bits().to_string(),
        Op::Bits(k) => r.getrandbits(k).unwrap().to_string(),
        Op::Below(n) => r.randbelow(n).to_string(),
        Op::RangeBelow(stop) => text(r.randrange_below(stop)),
        Op::Range(a, b, s) => text(r.randrange(a, b, s)),
        Op::Int(a, b) => text(r.randint(a, b)),
        Op::Uniform(a, b) => r.uniform(a, b).to_bits().to_string(),
        Op::Choice(n) => {
            let seq: Vec<usize> = (0..n).collect();
            r.choice(&seq).unwrap().to_string()
        }
        Op::Sample(n, k) => r.sample_indices(n, k).map_or_else(
            |e| format!("ERR {e}"),
            |v| format!("[{}]", v.iter().map(ToString::to_string).collect::<Vec<_>>().join(",")),
        ),
        Op::Reseed(s) => {
            r.seed(s);
            "seeded".to_string()
        }
        Op::ReseedText(s) => {
            r.seed_str(s);
            "seeded".to_string()
        }
    }
}

/// A list of calls run under every seed; its name is the snapshot's first column.
#[derive(Clone, Copy, Debug)]
enum Program {
    RandomFloats,
    GetrandbitsWidths,
    RandbelowEdges,
    RandrangeForms,
    RandintBounds,
    UniformRanges,
    ChoiceLengths,
    SampleStrategies,
    ReseedingRestarts,
    Mixed,
}

impl Program {
    /// Every program, in the snapshot's order.
    const ALL: [Self; 10] = [
        Self::RandomFloats,
        Self::GetrandbitsWidths,
        Self::RandbelowEdges,
        Self::RandrangeForms,
        Self::RandintBounds,
        Self::UniformRanges,
        Self::ChoiceLengths,
        Self::SampleStrategies,
        Self::ReseedingRestarts,
        Self::Mixed,
    ];

    /// Its name in the snapshot.
    fn name(self) -> &'static str {
        match self {
            Self::RandomFloats => "random_floats",
            Self::GetrandbitsWidths => "getrandbits_widths",
            Self::RandbelowEdges => "randbelow_edges",
            Self::RandrangeForms => "randrange_forms",
            Self::RandintBounds => "randint_bounds",
            Self::UniformRanges => "uniform_ranges",
            Self::ChoiceLengths => "choice_lengths",
            Self::SampleStrategies => "sample_strategies",
            Self::ReseedingRestarts => "reseeding_restarts",
            Self::Mixed => "mixed_program",
        }
    }

    /// Its calls.
    fn ops(self) -> Vec<Op> {
        match self {
            Self::RandomFloats => vec![Op::Random; RANDOM_CALLS],
            Self::GetrandbitsWidths => [0, 1, 2, 31, 32, 33, 53, 63, 64, 65, 96, 100, 127, 128]
                .map(Op::Bits)
                .to_vec(),
            Self::RandbelowEdges => [
                0,
                1,
                2,
                3,
                7,
                8,
                9,
                1000,
                1 << 31,
                (1 << 32) - 1,
                1 << 32,
                (1 << 32) + 1,
                u64::MAX as u128,
                1 << 70,
            ]
            .map(Op::Below)
            .to_vec(),
            Self::RandrangeForms => vec![
                Op::RangeBelow(1),
                Op::RangeBelow(5),
                Op::RangeBelow(4),
                Op::RangeBelow(0),
                Op::RangeBelow(-3),
                Op::RangeBelow(i64::MAX),
                Op::Range(1, 1 << 30, 1),
                Op::Range(-10, 10, 1),
                Op::Range(5, 5, 1),
                Op::Range(5, 2, 1),
                Op::Range(0, 10, 3),
                Op::Range(0, 9, 3),
                Op::Range(10, 0, -3),
                Op::Range(10, -1, -4),
                Op::Range(-5, -20, -2),
                Op::Range(0, 10, -1),
                Op::Range(10, 0, 2),
                Op::Range(0, 10, 0),
                Op::Range(i64::MIN, i64::MAX, 1),
                Op::Range(i64::MIN, i64::MAX, 7),
                Op::Range(i64::MAX, i64::MIN, -5),
            ],
            Self::RandintBounds => vec![
                Op::Int(0, 1),
                Op::Int(1, 1),
                Op::Int(-3, 3),
                Op::Int(2, 1),
                Op::Int(3, 7),
                Op::Int(0, 255),
                Op::Int(i64::MIN, i64::MAX),
                Op::Int(i64::MAX - 1, i64::MAX),
            ],
            Self::UniformRanges => vec![
                Op::Uniform(0.0, 1.0),
                Op::Uniform(-0.6, 0.6),
                Op::Uniform(3.25, -7.5),
                Op::Uniform(1e-9, 1e9),
                Op::Uniform(-123.456, -0.001),
                Op::Uniform(5.0, 5.0),
                Op::Uniform(0.1, 0.7),
            ],
            Self::ChoiceLengths => [1usize, 2, 3, 4, 17, 1000].map(Op::Choice).to_vec(),
            // Each k at n = setsize (the pool) and setsize + 1 (the set): k 0 to 5 have setsize 21; 6 to 21 have 85;
            // 22 has 277.
            Self::SampleStrategies => vec![
                Op::Sample(0, 0),
                Op::Sample(10, 0),
                Op::Sample(21, 5),
                Op::Sample(22, 5),
                Op::Sample(85, 6),
                Op::Sample(86, 6),
                Op::Sample(85, 21),
                Op::Sample(86, 21),
                Op::Sample(277, 22),
                Op::Sample(278, 22),
                Op::Sample(5, 5),
                Op::Sample(30, 30),
                Op::Sample(100, 50),
                Op::Sample(1000, 3),
                Op::Sample(4, 5),
            ],
            Self::ReseedingRestarts => vec![
                Op::Random,
                Op::Reseed(4207),
                Op::Random,
                Op::Bits(40),
                Op::Reseed(-(1 << 33)),
                Op::Uniform(-1.0, 1.0),
                Op::Reseed(0),
                Op::Below(10),
                Op::ReseedText("2026103016:rim"),
                Op::Random,
                Op::Int(3, 7),
                Op::ReseedText(""),
                Op::Choice(17),
                Op::Reseed(4207),
                Op::ReseedText("4207"),
                Op::Sample(30, 5),
            ],
            Self::Mixed => {
                let mut ops = Vec::new();
                for i in 0..200i64 {
                    let u = usize::try_from(i).unwrap();
                    ops.push(Op::Uniform(-0.25 * i as f64, 0.5 * i as f64));
                    ops.push(Op::Range(1, 1 << 30, 1));
                    ops.push(Op::Int(-i, i + 3));
                    ops.push(Op::Choice(u % 4 + 1));
                    ops.push(Op::Sample(u + 30, u % 25));
                    ops.push(Op::Random);
                }
                ops
            }
        }
    }

    /// Its snapshot lines: every op's result under every seed, in call order.
    fn lines(self) -> Vec<String> {
        let ops = self.ops();
        let mut out = Vec::new();
        for (s, seed) in seeds().iter().enumerate() {
            let mut r = seed.random();
            for (o, &op) in ops.iter().enumerate() {
                out.push(format!("{}\t{s}\t{o}\t{}", self.name(), result_line(&mut r, op)));
            }
        }
        out
    }
}

/// The snapshot's path.
fn snapshot_path() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join(SNAPSHOT)
}

/// The committed snapshot's text.
fn snapshot() -> String {
    std::fs::read_to_string(snapshot_path()).unwrap_or_else(|e| panic!("{SNAPSHOT} can't be read ({e}); bless it"))
}

/// Every program's lines as the snapshot's text.
fn render() -> String {
    Program::ALL
        .into_iter()
        .flat_map(Program::lines)
        .map(|l| l + "\n")
        .collect()
}

/// Compares `program`'s results with its lines in the snapshot, call by call.
fn check(program: Program) {
    let text = snapshot();
    let prefix = format!("{}\t", program.name());
    let want: Vec<&str> = text.lines().filter(|l| l.starts_with(&prefix)).collect();
    let ours = program.lines();
    assert!(!want.is_empty(), "{SNAPSHOT} has no {} lines; bless it", program.name());
    for (mine, theirs) in ours.iter().zip(&want) {
        assert_eq!(mine, theirs, "{SNAPSHOT}");
    }
    assert_eq!(
        ours.len(),
        want.len(),
        "{SNAPSHOT} has a different count of {} lines",
        program.name()
    );
}

#[test]
fn random_floats() {
    check(Program::RandomFloats);
}

#[test]
fn getrandbits_widths() {
    check(Program::GetrandbitsWidths);
}

#[test]
fn randbelow_edges() {
    check(Program::RandbelowEdges);
}

#[test]
fn randrange_forms() {
    check(Program::RandrangeForms);
}

#[test]
fn randint_bounds() {
    check(Program::RandintBounds);
}

#[test]
fn uniform_ranges() {
    check(Program::UniformRanges);
}

#[test]
fn choice_lengths() {
    check(Program::ChoiceLengths);
}

#[test]
fn sample_strategies() {
    check(Program::SampleStrategies);
}

#[test]
fn reseeding_restarts() {
    check(Program::ReseedingRestarts);
}

#[test]
fn mixed_program() {
    check(Program::Mixed);
}

/// The snapshot holds only the programs' lines, in their order, each with four fields.
#[test]
fn snapshot_holds_only_the_programs() {
    let text = snapshot();
    let names: BTreeSet<&str> = Program::ALL.into_iter().map(Program::name).collect();
    let mut order: Vec<&str> = Vec::new();
    for l in text.lines() {
        let fields: Vec<&str> = l.split('\t').collect();
        assert_eq!(fields.len(), 4, "{SNAPSHOT} line {l:?}");
        assert!(
            names.contains(fields[0]),
            "{SNAPSHOT} has a line no program owns: {l:?}"
        );
        if order.last() != Some(&fields[0]) {
            order.push(fields[0]);
        }
    }
    let want: Vec<&str> = Program::ALL.into_iter().map(Program::name).collect();
    assert_eq!(order, want, "{SNAPSHOT} isn't in the programs' order; bless it");
    assert!(text.ends_with('\n'), "{SNAPSHOT} doesn't end its last line; bless it");
}

/// Writes the snapshot from [`Random`]'s results (the command is in this file's doc).
#[test]
#[ignore = "writes the snapshot"]
fn bless_snapshot() {
    let path = snapshot_path();
    std::fs::create_dir_all(path.parent().unwrap()).unwrap();
    std::fs::write(path, render()).unwrap();
}

#[test]
fn choice_of_nothing_draws_nothing() {
    let mut a = Random::new(4207);
    let mut b = Random::new(4207);
    let empty: [u8; 0] = [];
    assert_eq!(a.choice(&empty), Err(pyrandom::Error::EmptySequence));
    assert_eq!(a.random().to_bits(), b.random().to_bits());
}

#[test]
fn sample_of_values() {
    let mut a = Random::new(7);
    let mut b = Random::new(7);
    let population = ["a", "b", "c", "d", "e", "f"];
    let picks: Vec<&str> = b
        .sample_indices(population.len(), 4)
        .unwrap()
        .into_iter()
        .map(|i| population[i])
        .collect();
    assert_eq!(a.sample(&population, 4).unwrap(), picks);
}

#[test]
fn getrandbits_refuses_too_wide() {
    let mut r = Random::new(1);
    assert_eq!(r.getrandbits(129), Err(pyrandom::Error::TooManyBits { bits: 129 }));
}
