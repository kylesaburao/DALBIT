//! The Luau file: each analysis encoded with TrackCodec, laid out as StyLua lays it out, under the header
//! (track_analysis.py `digits`, `encode_levels`, `encode_times`, `number`, `call`, `items`, `track_lines`, `HEADER`,
//! `write_luau`).

use std::path::Path;

use crate::analyse::Analysis;
use crate::config::{HEADER_GENERATOR, Output, TRACK_DATA};
use crate::consts::{COLUMN_WIDTH, REASON_UNKNOWN, TAB_WIDTH, TRACK_REVISION_BITS, UNITS};
use crate::error::{Result, err};
use crate::inputs::{Codec, KitValues, field};
use crate::py;

/// The header, a Python format string (`{name}` fields, `{{` and `}}` for braces): track_analysis.py:893's HEADER,
/// its command line's `python3 -I {command}` written `{command}` with the run named by [`HEADER_RUN`].
///
/// [`HEADER_RUN`]: crate::config::HEADER_RUN
const HEADER: &str = include_str!("header.luau.txt");
/// The placeholder each track's revision is written as before its CRC is known (track_analysis.py:866).
const REVISION: &str = "REVISION";
/// The Reason alias, written only when a track names a reason so the file has no unused local (track_analysis.py:995).
const REASON_LOCAL: &str = "local Reason = ShowNames.Reason\n";
/// What every line that names a reason holds.
const REASON_USE: &str = "Reason.";
/// The places a file inside Show/ and one beside it give their module path and requires (track_analysis.py:992-993).
const SHOW_PLACE: &str = "Show.";
const SHOW_PLACE_PATH: &str = "Show/";
const SHOW_REQUIRES: &str = "./";
const BESIDE_REQUIRES: &str = "./Show/";
/// The Luau module extension.
const LUAU_EXT: &str = ".luau";
/// The decimals a written number keeps (track_analysis.py:836) and a first knot's (track_analysis.py:828).
const NUMBER_DIGITS: i32 = 3;
const FIRST_KNOT_DIGITS: i32 = 5;

/// `value` as `width` digits of the codec's alphabet, most significant first.
fn digits(value: i64, width: u32, alphabet: &[char]) -> Result<String> {
    let base = alphabet.len() as i64;
    let fits = base.checked_pow(width).is_some_and(|top| (0..top).contains(&value));
    if !fits {
        return err(format!("value {value} doesn't fit {width} digits"));
    }
    let mut out = Vec::new();
    let mut v = value;
    for _ in 0..width {
        out.push(alphabet[usize::try_from(v % base).unwrap_or(0)]);
        v /= base;
    }
    Ok(out.into_iter().rev().collect())
}

/// Levels in [0, 1] as the codec's level digits.
fn encode_levels(values: &[f64], codec: &Codec) -> Result<String> {
    let top = (codec.alphabet.len() as i64).pow(codec.level_digits) - 1;
    values
        .iter()
        .map(|v| digits(py::round(v * top as f64), codec.level_digits, &codec.alphabet))
        .collect()
}

/// Knot times as the first, rounded to the codec's unit, and the deltas as the codec's time digits.
fn encode_times(times: &[f64], codec: &Codec) -> Result<(f64, String)> {
    let unit = codec.time_unit;
    let Some(&t0) = times.first() else {
        return err("no knots to encode");
    };
    let first = py::round(t0 / unit);
    let units: Vec<i64> = times.iter().map(|t| py::round(t / unit) - first).collect();
    let deltas: Vec<i64> = units.windows(2).map(|w| w[1] - w[0]).collect();
    if deltas.iter().min().is_none_or(|&m| m < 1) {
        return err("knots don't strictly increase at the codec's unit");
    }
    let encoded: Result<String> = deltas
        .iter()
        .map(|&d| digits(d, codec.time_digits, &codec.alphabet))
        .collect();
    Ok((py::round_to(first as f64 * unit, FIRST_KNOT_DIGITS), encoded?))
}

/// A float as the file writes it: `repr(round(x, 3))` without a trailing `.0`.
pub fn number(x: f64) -> Result<String> {
    if !x.is_finite() {
        return err("non-finite number");
    }
    let text = py::repr(py::round_to(x, NUMBER_DIGITS));
    Ok(text.strip_suffix(".0").map_or(text.clone(), str::to_owned))
}

/// A line's width as StyLua counts it.
fn width(depth: usize, text: &str) -> usize {
    depth * TAB_WIDTH + text.chars().count()
}

/// `prefix fn(args) suffix` on one line when it fits the column width, else one argument a line.
fn call(depth: usize, prefix: &str, func: &str, args: &[String], suffix: &str) -> Vec<String> {
    let pad = "\t".repeat(depth);
    let inner = "\t".repeat(depth + 1);
    let one = format!("{prefix}{func}({}){suffix}", args.join(", "));
    if width(depth, &one) <= COLUMN_WIDTH {
        return vec![format!("{pad}{one}")];
    }
    let mut out = vec![format!("{pad}{prefix}{func}(")];
    if let Some((last, rest)) = args.split_last() {
        out.extend(rest.iter().map(|a| format!("{inner}{a},")));
        out.push(format!("{inner}{last}"));
    }
    out.push(format!("{pad}){suffix}"));
    out
}

/// `prefix { values } suffix` on one line when it fits, else one value a line.
fn items(depth: usize, prefix: &str, values: &[String], suffix: &str) -> Vec<String> {
    let pad = "\t".repeat(depth);
    let body = if values.is_empty() {
        "{}".to_owned()
    } else {
        format!("{{ {} }}", values.join(", "))
    };
    let one = format!("{prefix}{body}{suffix}");
    if width(depth, &one) <= COLUMN_WIDTH {
        return vec![format!("{pad}{one}")];
    }
    let mut out = vec![format!("{pad}{prefix}{{")];
    out.extend(values.iter().map(|v| format!("{pad}\t{v},")));
    out.push(format!("{pad}}}{suffix}"));
    out
}

/// The ShowNames fields the file writes: label value -> field, reason value -> field.
pub struct Fields<'a> {
    pub label: &'a [(String, String)],
    pub reason: &'a [(String, String)],
}

/// One analysis's body lines, its revision still the placeholder.
fn track_lines(a: &Analysis, codec: &Codec, kit: &KitValues, fields: &Fields<'_>) -> Result<Vec<String>> {
    let last = a.knots.len().saturating_sub(1);
    let (first, encoded) = encode_times(&a.knots, codec)?;
    let mut body = vec![
        format!("\tkey = \"{}\",", a.key),
        format!("\trevision = {REVISION},"),
        format!("\tduration = {},", number(a.duration)?),
    ];
    body.extend(call(
        1,
        "beats = ",
        "TrackCodec.decodeTimes",
        &[number(first)?, format!("\"{encoded}\"")],
        ",",
    ));
    body.push("\tfirstBeat = 0,".to_owned());
    body.push(format!(
        "\tdownbeats = TrackCodec.steps({}, {}, {last}),",
        a.downbeat, kit.bar_beats
    ));
    body.push(format!(
        "\tphrases = TrackCodec.steps({}, {}, {last}),",
        a.phrase, kit.phrase_beats
    ));
    body.push("\tsections = {".to_owned());
    let unknown_reason = field(fields.reason, REASON_UNKNOWN)?;
    for s in &a.sections {
        let mut args = vec![
            s.start.to_string(),
            s.end.to_string(),
            format!("Label.{}", field(fields.label, s.label)?),
            s.energy.map_or(Ok("nil".to_owned()), number)?,
            number(s.confidence)?,
        ];
        if s.energy.is_none() {
            args.push(format!("Reason.{unknown_reason}"));
        }
        body.extend(call(2, "", "section", &args, ","));
    }
    body.push("\t},".to_owned());
    body.push("\tcurves = {".to_owned());
    for (name, (values, gaps)) in &a.curves {
        let spans: Result<Vec<String>> = gaps
            .iter()
            .map(|&(x, y)| Ok(format!("span({}, {})", number(x)?, number(y)?)))
            .collect();
        let gap_lines = items(3, "", &spans?, "");
        let levels = format!("\"{}\"", encode_levels(values, codec)?);
        if let [one] = gap_lines.as_slice() {
            body.extend(call(
                2,
                &format!("{name} = "),
                "curve",
                &[levels, py::strip(one).to_owned()],
                ",",
            ));
        } else {
            body.push(format!("\t\t{name} = curve("));
            body.push(format!("\t\t\t{levels},"));
            body.extend(gap_lines);
            body.push("\t\t),".to_owned());
        }
    }
    body.push("\t},".to_owned());
    let missing: Vec<String> = a
        .missing
        .iter()
        .map(|name| format!("{name} = Reason.{unknown_reason}"))
        .collect();
    body.extend(items(1, "missing = ", &missing, ","));
    body.push(format!("\tconfidence = {},", number(a.confidence)?));
    Ok(body)
}

/// Python's `str.format` of `template` with named fields.
fn format_named(template: &str, fields: &[(&str, &str)]) -> Result<String> {
    let mut out = String::with_capacity(template.len());
    let mut rest = template;
    while let Some(at) = rest.find(['{', '}']) {
        out.push_str(&rest[..at]);
        let tail = &rest[at..];
        if tail.starts_with("{{") || tail.starts_with("}}") {
            out.push_str(&tail[..1]);
            rest = &tail[2..];
            continue;
        }
        let Some(close) = tail.find('}').filter(|_| tail.starts_with('{')) else {
            return err("a single } in the header");
        };
        let name = &tail[1..close];
        let Some((_, value)) = fields.iter().find(|(n, _)| *n == name) else {
            return err(format!("the header has no field {name}"));
        };
        out.push_str(value);
        rest = &tail[close + 1..];
    }
    out.push_str(rest);
    Ok(out)
}

/// The file's text for `analyses`: `source` names the logs in its header and `command` the run that wrote it.
pub fn file_text(
    analyses: &[Analysis],
    codec: &Codec,
    kit: &KitValues,
    fields: &Fields<'_>,
    output: &Output,
    source: &str,
    command: &str,
) -> Result<String> {
    let mut bodies = Vec::new();
    for a in analyses {
        let body = track_lines(a, codec, kit, fields)?;
        let revision = (py::crc32(body.join("\n").as_bytes()) & TRACK_REVISION_BITS).to_string();
        bodies.push(
            body.iter()
                .map(|line| line.replace(REVISION, &revision))
                .collect::<Vec<_>>(),
        );
    }
    let uses_reason = bodies.iter().flatten().any(|line| line.contains(REASON_USE));
    let parent = |p: &str| Path::new(p).parent().map(Path::to_path_buf);
    let in_show = parent(output.path) == parent(TRACK_DATA.path);
    let file = Path::new(output.path)
        .file_name()
        .and_then(|f| f.to_str())
        .unwrap_or(output.path);
    let module = file.strip_suffix(LUAU_EXT).unwrap_or(file);
    let hop = number(output.hop)?;
    let mut text = format_named(
        HEADER,
        &[
            ("generator", HEADER_GENERATOR),
            ("source", source),
            ("command", command),
            ("place", if in_show { SHOW_PLACE } else { "" }),
            ("place_path", if in_show { SHOW_PLACE_PATH } else { "" }),
            ("requires", if in_show { SHOW_REQUIRES } else { BESIDE_REQUIRES }),
            ("module", module),
            ("hop", &hop),
            ("units", UNITS),
            ("reason_local", if uses_reason { REASON_LOCAL } else { "" }),
        ],
    )?;
    for body in bodies {
        text.push_str("\nadd({\n");
        text.push_str(&body.join("\n"));
        text.push_str("\n})\n");
    }
    text.push_str("\nreturn table.freeze(TrackData)\n");
    Ok(text)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn numbers_are_written_as_python_writes_them() {
        let cases = [
            (0.25, "0.25"),
            (2.0, "2"),
            (0.0625, "0.062"),
            (123.4567, "123.457"),
            (-0.0001, "-0"),
        ];
        for (x, text) in cases {
            assert_eq!(number(x).ok().as_deref(), Some(text), "{x}");
        }
        assert!(number(f64::NAN).is_err());
    }

    #[test]
    fn digits_and_layout() {
        let alphabet: Vec<char> = "AB".chars().collect();
        assert_eq!(digits(2, 2, &alphabet).ok().as_deref(), Some("BA"));
        assert!(digits(4, 2, &alphabet).is_err());
        let args = ["a".repeat(70), "b".repeat(70)];
        assert_eq!(
            call(1, "", "f", &args, ","),
            vec![
                "\tf(".to_owned(),
                format!("\t\t{},", args[0]),
                format!("\t\t{}", args[1]),
                "\t),".to_owned()
            ]
        );
        assert_eq!(items(1, "missing = ", &[], ","), vec!["\tmissing = {},".to_owned()]);
        assert_eq!(format_named("{{a}} {b}", &[("b", "x")]).ok().as_deref(), Some("{a} x"));
    }
}
