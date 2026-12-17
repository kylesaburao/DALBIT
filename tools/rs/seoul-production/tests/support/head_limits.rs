//! Brief 85 item 19. Compare the committed Production block to the current Kit inputs
//! through the generator's formulas and page rounding. Run with cargo test -p seoul-production --test kit_inputs.
use std::collections::{BTreeMap, BTreeSet};
use std::f64::consts::{FRAC_PI_2, PI};
use std::fs;

use cache::Fingerprint;
use luaupage::{FloatRule, Number};
use pysource::PySource;

use super::repo;

const KIT_LUAU: &str = "studio/build/Kit.luau"; // seoul_production.py:43
const PAGE: &str = "studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau";
const CLIENT: &str = "studio/context/seoul_production_client.py";
const WRITER: &str = "studio/context/seoul_plan_luau.py";
const PRODUCTION: &str = "studio/context/seoul_production.py";
/// seoul_production_client.py:41
const HEAD_TILT_MAX_DEG: f64 = 30.0;
/// seoul_plan_luau.py:79
const DIGITS: f64 = 3.0;
const BLOCK: &str = "\t\tHeadLimits = {";
const END: &str = "\t\t},";
type Limits = BTreeMap<String, f64>;

/// seoul_production.py:243–248 scans the entire file by name. Only a decimal literal
/// followed immediately by a comma counts, even if an expression has the same value.
fn kit_number(text: &str, name: &str) -> Result<f64, String> {
    let prefix = format!("{name} = ");
    let matches: Vec<_> = text
        .lines()
        .filter_map(|line| {
            let (literal, _) = line.trim_start().strip_prefix(&prefix)?.split_once(',')?;
            let digits = literal.strip_prefix('-').unwrap_or(literal);
            (!digits.is_empty() && digits.bytes().all(|b| b.is_ascii_digit() || b == b'.')).then_some(literal)
        })
        .collect();
    let [literal] = matches.as_slice() else {
        return Err(format!(
            "seoul_production: Kit.luau assigns {name} {} times, expected once",
            matches.len()
        ));
    };
    literal
        .parse()
        .map_err(|_| format!("invalid Kit number {name} = {literal}"))
}

#[test]
fn kit_number_rejects_unrelated_duplicates_and_equivalent_expressions() {
    for key in [
        "PanHalfTurns",
        "MomentPanSpeed",
        "MomentTiltSpeed",
        "MomentAccel",
        "HeadTiltPastDown",
    ] {
        let single = format!("\t{key} = 3, -- assignment\n");
        assert_eq!(kit_number(&single, key).unwrap(), 3.0);
        for (text, count) in [
            (format!("{single}Other = {{\n{single}}}"), 2),
            (format!("\t{key} = 1 + 2,"), 0),
        ] {
            assert_eq!(
                kit_number(&text, key).unwrap_err(),
                format!("seoul_production: Kit.luau assigns {key} {count} times, expected once")
            );
        }
    }
}

/// seoul_production_client.py:46–50,210–219. The page writer uses the three-place lattice.
fn head_limits(kit: &str) -> Limits {
    let number = |name| kit_number(kit, name).unwrap_or_else(|e| panic!("{e}"));
    let cones = |name| number(name).to_radians();
    let pan = number("PanHalfTurns") * PI;
    let acceleration = cones("MomentAccel");
    [
        ("PanMin", -pan),
        ("PanMax", pan),
        ("TiltMin", -(FRAC_PI_2 + cones("HeadTiltPastDown"))),
        ("TiltMax", HEAD_TILT_MAX_DEG.to_radians()),
        ("PanVelocity", cones("MomentPanSpeed")),
        ("TiltVelocity", cones("MomentTiltSpeed")),
        ("PanAcceleration", acceleration),
        ("TiltAcceleration", acceleration),
    ]
    .into_iter()
    .map(|(k, v)| (k.to_owned(), Number::lattice(v).unwrap().value()))
    .collect()
}

/// Only the data block matches, never the HeadLimits type declaration.
fn page_limits(text: &str) -> Result<Limits, String> {
    let mut lines = text.lines();
    let mut blocks = Vec::new();
    while let Some(line) = lines.next() {
        if line != BLOCK {
            continue;
        }
        let mut fields = Limits::new();
        for row in lines.by_ref() {
            if row == END {
                blocks.push(fields);
                break;
            }
            let Some((key, value)) = row
                .strip_prefix("\t\t\t")
                .and_then(|s| s.strip_suffix(','))
                .and_then(|s| s.split_once(" = "))
            else {
                continue;
            };
            if !key.is_empty()
                && key.chars().all(|c| c.is_alphanumeric() || c == '_')
                && value
                    .trim_start_matches('-')
                    .chars()
                    .all(|c| c.is_ascii_digit() || c == '.')
                && let Ok(number) = value.parse()
            {
                fields.insert(key.to_owned(), number);
            }
        }
    }
    if blocks.len() != 1 {
        return Err(format!(
            "FAIL SeoulShowPlan.luau: {} HeadLimits data blocks, expected 1",
            blocks.len()
        ));
    }
    Ok(blocks.pop().unwrap())
}

fn repr(value: Option<&f64>, generator: bool) -> String {
    let Some(&v) = value else { return "None".to_owned() };
    let mut text = String::new();
    let n = if generator {
        Number::lattice(v)
    } else {
        Number::float(v, FloatRule::PythonRepr)
    };
    n.unwrap().write(&mut text);
    text
}

fn compare(text: &str, generated: &Limits) -> Result<String, String> {
    let written = page_limits(text)?;
    let mut failures = Vec::new();
    for k in generated.keys().chain(written.keys()).collect::<BTreeSet<_>>() {
        if generated.get(k) != written.get(k) {
            failures.push(format!(
                "FAIL HeadLimits.{k}: page {}, generator {}",
                repr(written.get(k), false),
                repr(generated.get(k), true)
            ));
        }
    }
    if failures.is_empty() {
        Ok(format!(
            "PASS SeoulShowPlan HeadLimits equal the generator's ({} fields)",
            generated.len()
        ))
    } else {
        Err(failures.join("\n"))
    }
}

#[test]
fn page_matches_generator() {
    let limits = head_limits(&fs::read_to_string(repo().join(KIT_LUAU)).unwrap());
    let result = compare(&fs::read_to_string(repo().join(PAGE)).unwrap(), &limits);
    match result {
        Ok(pass) => println!("{pass}"),
        Err(fail) => {
            println!("{fail}");
            panic!("SeoulShowPlan HeadLimits drift");
        }
    }
}

/// Keep the port tied to the frozen functions exercised by the parity run. A source
/// change requires checking the port against the generator again, even if the page is unchanged.
fn check_function(source: &PySource, name: &str, expected: &str) {
    let start = source.function_line(name).unwrap() - 1;
    let body = source
        .text()
        .lines()
        .skip(start)
        .take_while(|line| !line.is_empty())
        .collect::<Vec<_>>()
        .join("\n")
        + "\n";
    assert_eq!(
        Fingerprint::of_bytes(body.as_bytes()).to_hex(),
        expected,
        "{}:{name} changed, verify the HeadLimits port",
        source.file()
    );
}

#[test]
fn generator_contract() {
    let client = PySource::load(&repo(), CLIENT).unwrap();
    assert_eq!(client.number("HEAD_TILT_MAX_DEG", &[]).unwrap(), HEAD_TILT_MAX_DEG);
    for (constant, key) in [
        ("PAN_HALF_TURNS", "PanHalfTurns"),
        ("TILT_PAST_DOWN_DEG", "HeadTiltPastDown"),
        ("PAN_SPEED_DEG", "MomentPanSpeed"),
        ("TILT_SPEED_DEG", "MomentTiltSpeed"),
        ("ACCEL_DEG", "MomentAccel"),
    ] {
        client
            .expect(constant, &format!("SP[\"_kit_number\"](\"{key}\")"))
            .unwrap();
    }
    let writer = PySource::load(&repo(), WRITER).unwrap();
    assert_eq!(writer.number("DIGITS", &[]).unwrap(), DIGITS);
    check_function(
        &client,
        "head_limits",
        "577e48ad2fb59d4cedd9918cfed7c71993dc0d7fc96c46b04e2ffd5546fbee60",
    );
    check_function(
        &writer,
        "normalise",
        "4ebbe1e63d9651b56d7d6e48980c6f74903b3b3ba374fc101bf4dfe415af1fe3",
    );
    check_function(
        &PySource::load(&repo(), PRODUCTION).unwrap(),
        "_kit_number",
        "f49dd68179941120c0c163c272174901d00f8fc8ce86c2c7fc4d114024a56d70",
    );
}

#[test]
fn drift_and_block_counts_fail() {
    let block = format!("{BLOCK}\n\t\t\tPanMin = 0,\n\t\t\tExtra = 1,\n{END}\n");
    let generated = Limits::from([("PanMin".into(), -1.5), ("TiltMax".into(), 2.0)]);
    assert_eq!(
        compare(&block, &generated).unwrap_err(),
        "FAIL HeadLimits.Extra: page 1.0, generator None\nFAIL HeadLimits.PanMin: page 0.0, generator -1.5\nFAIL HeadLimits.TiltMax: page None, generator 2"
    );
    for count in [0, 2] {
        assert_eq!(
            compare(&block.repeat(count), &generated).unwrap_err(),
            format!("FAIL SeoulShowPlan.luau: {count} HeadLimits data blocks, expected 1")
        );
    }
}
