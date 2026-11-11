//! Parity with the interpreter the tools run under: each test runs one program of calls on a seeded generator in a
//! `python3 -I -c` child and in [`Random`], and compares every result exactly (floats by their 64-bit patterns,
//! refusals by CPython's message). The child must be Python 3.9; any other version fails the test.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::process::Command;

use pyrandom::Random;

/// The interpreter the parity runs against, and the version it must report.
const PYTHON: &str = "python3";
const PYTHON_VERSION: &str = "3.9";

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
    /// The seed as a Python expression.
    fn python(&self) -> String {
        match self {
            Self::Int(n) => n.to_string(),
            Self::Text(s) => python_str(s),
        }
    }

    /// A Rust generator seeded with it.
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

/// A str as a Python expression: its UTF-8 bytes in hex, decoded, so no character needs escaping.
fn python_str(s: &str) -> String {
    let hex: String = s.bytes().map(|b| format!("{b:02x}")).collect();
    format!("bytes.fromhex('{hex}').decode()")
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

/// The Python call for an op on `r`, printing one line: an int, a float's bits, a list, or `ERR <message>`. Floats
/// cross as their 64-bit patterns (`bits` and `fl` in the script).
fn python_line(op: Op) -> String {
    let call = match op {
        Op::Random => "bits(r.random())".to_string(),
        Op::Bits(k) => format!("r.getrandbits({k})"),
        Op::Below(n) => format!("r._randbelow({n})"),
        Op::RangeBelow(stop) => format!("r.randrange({stop})"),
        Op::Range(a, b, s) => format!("r.randrange({a}, {b}, {s})"),
        Op::Int(a, b) => format!("r.randint({a}, {b})"),
        Op::Uniform(a, b) => format!("bits(r.uniform(fl({}), fl({})))", a.to_bits(), b.to_bits()),
        Op::Choice(n) => format!("r.choice(range({n}))"),
        Op::Sample(n, k) => format!("','.join(map(str, r.sample(range({n}), {k})))"),
        Op::Reseed(s) => format!("r.seed({s}) or 'seeded'"),
        Op::ReseedText(s) => format!("r.seed({}) or 'seeded'", python_str(s)),
    };
    format!("run(lambda: {call})")
}

/// The same line from the Rust generator.
fn rust_line(r: &mut Random, op: Op) -> String {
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
            |v| v.iter().map(ToString::to_string).collect::<Vec<_>>().join(","),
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

/// Runs `ops` under every seed in Python and in Rust and compares them line by line.
fn check_program(ops: &[Op]) {
    let mut script = String::from(concat!(
        "import random, struct, sys\n",
        "assert '%d.%d' % sys.version_info[:2] == 'VERSION', 'python3 is not VERSION: ' + sys.version\n",
        "bits = lambda x: struct.unpack('<Q', struct.pack('<d', x))[0]\n",
        "fl = lambda n: struct.unpack('<d', struct.pack('<Q', n))[0]\n",
        "def run(f):\n",
        "    try:\n",
        "        print(f())\n",
        "    except ValueError as e:\n",
        "        print('ERR %s' % e)\n",
    ));
    script = script.replace("VERSION", PYTHON_VERSION);
    script.push_str("def program(r):\n");
    for &op in ops {
        script.push_str(&format!("    {}\n", python_line(op)));
    }
    let seeds = seeds();
    for seed in &seeds {
        script.push_str(&format!("program(random.Random({}))\n", seed.python()));
    }
    let out = Command::new(PYTHON)
        .args(["-I", "-c", &script])
        .output()
        .expect("python3 runs");
    assert!(
        out.status.success(),
        "python3 failed: {}",
        String::from_utf8_lossy(&out.stderr)
    );
    let python = String::from_utf8(out.stdout).unwrap();
    let mut lines = python.lines();
    for seed in &seeds {
        let mut r = seed.random();
        for &op in ops {
            let want = lines.next().expect("a python line per op");
            assert_eq!(rust_line(&mut r, op), want, "seed {seed:?}, {op:?}");
        }
    }
    assert!(lines.next().is_none(), "python printed extra lines");
}

#[test]
fn random_floats() {
    check_program(&[Op::Random; RANDOM_CALLS]);
}

#[test]
fn getrandbits_widths() {
    let widths = [0, 1, 2, 31, 32, 33, 53, 63, 64, 65, 96, 100, 127, 128];
    check_program(&widths.map(Op::Bits));
}

#[test]
fn randbelow_edges() {
    let ns = [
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
    ];
    check_program(&ns.map(Op::Below));
}

#[test]
fn randrange_forms() {
    check_program(&[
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
    ]);
}

#[test]
fn randint_bounds() {
    check_program(&[
        Op::Int(0, 1),
        Op::Int(1, 1),
        Op::Int(-3, 3),
        Op::Int(2, 1),
        Op::Int(3, 7),
        Op::Int(0, 255),
        Op::Int(i64::MIN, i64::MAX),
        Op::Int(i64::MAX - 1, i64::MAX),
    ]);
}

#[test]
fn uniform_ranges() {
    check_program(&[
        Op::Uniform(0.0, 1.0),
        Op::Uniform(-0.6, 0.6),
        Op::Uniform(3.25, -7.5),
        Op::Uniform(1e-9, 1e9),
        Op::Uniform(-123.456, -0.001),
        Op::Uniform(5.0, 5.0),
        Op::Uniform(0.1, 0.7),
    ]);
}

#[test]
fn choice_lengths() {
    check_program(&[1usize, 2, 3, 4, 17, 1000].map(Op::Choice));
}

#[test]
fn sample_strategies() {
    // Each k at n = setsize (the pool) and setsize + 1 (the set): k 0 to 5 have setsize 21; 6 to 21 have 85; 22 has
    // 277.
    check_program(&[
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
    ]);
}

#[test]
fn reseeding_restarts() {
    check_program(&[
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
    ]);
}

#[test]
fn mixed_program() {
    let mut ops = Vec::new();
    for i in 0..200i64 {
        ops.push(Op::Uniform(-0.25 * i as f64, 0.5 * i as f64));
        ops.push(Op::Range(1, 1 << 30, 1));
        ops.push(Op::Int(-i, i + 3));
        ops.push(Op::Choice(usize::try_from(i).unwrap() % 4 + 1));
        ops.push(Op::Sample(
            usize::try_from(i).unwrap() + 30,
            usize::try_from(i).unwrap() % 25,
        ));
        ops.push(Op::Random);
    }
    check_program(&ops);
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
