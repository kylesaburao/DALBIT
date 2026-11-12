//! An SVG path's `d` as polylines, one per subpath: M L H V C S Q T A Z, absolute and relative, with implicit
//! repeats (a repeated M is an L) and arc flags read as single digits; curves and arcs flattened by [`crate::geometry`].

use std::sync::LazyLock;

use regex::Regex;

use crate::geometry::{ArcFlags, Point, flatten_arc, flatten_cubic};

/// A number in SVG text.
pub const NUMBER_PATTERN: &str = r"[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?";
/// A path command letter or a number.
const TOKEN_PATTERN: &str = r"[MmLlHhVvCcSsQqTtAaZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?";
/// An arc flag, anchored where the reading stands.
const FLAG_PATTERN: &str = r"^\s*,?\s*([01])";
/// The arc's flag arguments (large-arc, sweep) by index.
const ARC_FLAG_ARGS: [usize; 2] = [3, 4];

/// The compiled patterns. Each is a fixed, valid pattern, so compiling never fails at run time; a failure would be a
/// typo here, which the crate's tests catch.
pub struct Patterns {
    /// [`NUMBER_PATTERN`].
    pub number: Regex,
    token: Regex,
    flag: Regex,
}

/// The patterns, compiled once.
pub static PATTERNS: LazyLock<Result<Patterns, regex::Error>> = LazyLock::new(|| {
    Ok(Patterns {
        number: Regex::new(NUMBER_PATTERN)?,
        token: Regex::new(TOKEN_PATTERN)?,
        flag: Regex::new(FLAG_PATTERN)?,
    })
});

/// The patterns, or the error that stopped them compiling.
pub fn patterns() -> Result<&'static Patterns, String> {
    PATTERNS.as_ref().map_err(|e| format!("a pattern doesn't compile: {e}"))
}

/// How many numbers each command takes.
fn arity(upper: char) -> usize {
    match upper {
        'M' | 'L' | 'T' => 2,
        'H' | 'V' => 1,
        'C' => 6,
        'S' | 'Q' => 4,
        'A' => 7,
        _ => 0,
    }
}

/// The path's commands with their numbers: implicit repeats split out, arc flags read as single digits.
/// An error is the reason, which the caller prefixes with the generator's name.
pub fn tokenize(d: &str) -> Result<Vec<(char, Vec<f64>)>, String> {
    let pats = patterns()?;
    let mut out = Vec::new();
    let mut pos = 0;
    let mut cmd: Option<char> = None;
    while let Some(m) = pats.token.find_at(d, pos) {
        let tok = m.as_str();
        if let Some(letter) = tok.chars().next().filter(|c| c.is_alphabetic()) {
            pos = m.end();
            if letter == 'Z' || letter == 'z' {
                out.push((letter, Vec::new()));
                cmd = None;
            } else {
                cmd = Some(letter);
            }
            continue;
        }
        let Some(c) = cmd else {
            return Err(format!("a number with no command in path {}", py_repr(d)));
        };
        let mut args = Vec::new();
        for i in 0..arity(c.to_ascii_uppercase()) {
            if (c == 'A' || c == 'a') && ARC_FLAG_ARGS.contains(&i) {
                let cap = pats.flag.captures(&d[pos..]);
                let Some((whole, digit)) = cap.as_ref().and_then(|c| c.get(0).zip(c.get(1))) else {
                    return Err(format!("a bad arc flag in path {}", py_repr(d)));
                };
                args.push(parse_number(digit.as_str())?);
                pos += whole.end();
                continue;
            }
            let Some(n) = pats.number.find_at(d, pos) else {
                return Err(format!("path {} ends inside a {c}", py_repr(d)));
            };
            args.push(parse_number(n.as_str())?);
            pos = n.end();
        }
        out.push((c, args));
        cmd = match c {
            'M' => Some('L'),
            'm' => Some('l'),
            other => Some(other),
        };
    }
    Ok(out)
}

/// A number the NUMBER pattern matched, as Python's `float` reads it.
pub fn parse_number(text: &str) -> Result<f64, String> {
    text.parse::<f64>().map_err(|e| format!("the number {text:?}: {e}"))
}

/// Python's `repr` of a path string: single-quoted unless it holds a single quote and no double quote.
#[must_use]
pub fn py_repr(s: &str) -> String {
    let quote = if s.contains('\'') && !s.contains('"') {
        '"'
    } else {
        '\''
    };
    let mut out = String::new();
    out.push(quote);
    for ch in s.chars() {
        match ch {
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\t' => out.push_str("\\t"),
            '\r' => out.push_str("\\r"),
            c if c == quote => {
                out.push('\\');
                out.push(c);
            }
            c => out.push(c),
        }
    }
    out.push(quote);
    out
}

/// The path as polylines, one per subpath.
pub fn subpaths(d: &str) -> Result<Vec<Vec<Point>>, String> {
    let mut subs = Vec::new();
    let mut current: Vec<Point> = Vec::new();
    let mut cur: Point = (0.0, 0.0);
    let mut start: Point = (0.0, 0.0);
    let mut last_ctrl: Point = (0.0, 0.0);
    let mut last_cmd: Option<char> = None;
    for (cmd, a) in tokenize(d)? {
        let up = cmd.to_ascii_uppercase();
        let rel = cmd.is_ascii_lowercase();
        let (ox, oy) = if rel { cur } else { (0.0, 0.0) };
        let reflect = |kinds: [char; 2]| match last_cmd {
            Some(k) if kinds.contains(&k) => (2.0 * cur.0 - last_ctrl.0, 2.0 * cur.1 - last_ctrl.1),
            _ => cur,
        };
        match up {
            'M' => {
                if current.len() > 1 {
                    subs.push(std::mem::take(&mut current));
                }
                cur = (ox + a[0], oy + a[1]);
                start = cur;
                current = vec![cur];
            }
            'Z' => {
                current.push(start);
                subs.push(std::mem::take(&mut current));
                cur = start;
                current = vec![start];
            }
            'L' => {
                cur = (ox + a[0], oy + a[1]);
                current.push(cur);
            }
            'H' => {
                cur = ((if rel { cur.0 } else { 0.0 }) + a[0], cur.1);
                current.push(cur);
            }
            'V' => {
                cur = (cur.0, (if rel { cur.1 } else { 0.0 }) + a[0]);
                current.push(cur);
            }
            'C' | 'S' => {
                let (c1, c2, end) = if up == 'C' {
                    ((ox + a[0], oy + a[1]), (ox + a[2], oy + a[3]), (ox + a[4], oy + a[5]))
                } else {
                    (reflect(['C', 'S']), (ox + a[0], oy + a[1]), (ox + a[2], oy + a[3]))
                };
                flatten_cubic(cur, c1, c2, end, &mut current);
                last_ctrl = c2;
                cur = end;
            }
            'Q' | 'T' => {
                let (q, end) = if up == 'Q' {
                    ((ox + a[0], oy + a[1]), (ox + a[2], oy + a[3]))
                } else {
                    (reflect(['Q', 'T']), (ox + a[0], oy + a[1]))
                };
                let c1 = (cur.0 + 2.0 / 3.0 * (q.0 - cur.0), cur.1 + 2.0 / 3.0 * (q.1 - cur.1));
                let c2 = (end.0 + 2.0 / 3.0 * (q.0 - end.0), end.1 + 2.0 / 3.0 * (q.1 - end.1));
                flatten_cubic(cur, c1, c2, end, &mut current);
                last_ctrl = q;
                cur = end;
            }
            'A' => {
                let end = (ox + a[5], oy + a[6]);
                let flags = ArcFlags {
                    large: a[3] != 0.0,
                    sweep: a[4] != 0.0,
                };
                current.extend(flatten_arc(cur, (a[0], a[1]), a[2], flags, end));
                cur = end;
            }
            _ => {}
        }
        last_cmd = Some(up);
    }
    if current.len() > 1 {
        subs.push(current);
    }
    Ok(subs)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn splits_implicit_repeats_and_reads_compact_arc_flags() {
        let t = tokenize("M1 2 3 4a1.25 1.25 0 0112 3z").unwrap();
        assert_eq!(t[0], ('M', vec![1.0, 2.0]));
        assert_eq!(t[1], ('L', vec![3.0, 4.0]));
        assert_eq!(t[2], ('a', vec![1.25, 1.25, 0.0, 0.0, 1.0, 12.0, 3.0]));
        assert_eq!(t[3], ('z', vec![]));
        // "2.6.7" is 2.6 then .7, as the number pattern reads it
        assert_eq!(tokenize("l2.6.7").unwrap()[0], ('l', vec![2.6, 0.7]));
    }

    #[test]
    fn refuses_a_number_with_no_command_and_a_short_command() {
        assert_eq!(tokenize("1 2").unwrap_err(), "a number with no command in path '1 2'");
        assert_eq!(tokenize("M1").unwrap_err(), "path 'M1' ends inside a M");
    }

    #[test]
    fn closes_subpaths_and_drops_a_lone_move() {
        let s = subpaths("M0 0h2v2zM5 5").unwrap();
        assert_eq!(s, vec![vec![(0.0, 0.0), (2.0, 0.0), (2.0, 2.0), (0.0, 0.0)]]);
    }
}
