//! The spec's icons: `ICONS` and the grid from `docs/ui-spec/moonlight-hud/source/generator/kit.py`, read from its
//! text, never run (it makes a directory when it loads). `ICONS` is the last top-level `ICONS = {...}` statement (a
//! line starting `ICONS =`), read by [`crate::pyexpr`]; the grid is the first `viewBox="0 0 W H"` in the text, which
//! must be square.

use std::sync::LazyLock;

use regex::Regex;

use crate::pyexpr::read_str_dict;

/// The assignment's target.
const ICONS_NAME: &str = "ICONS";
/// The spec's viewBox, whose size is the grid.
const VIEWBOX_PATTERN: &str = r#"viewBox="0 0 (\d+(?:\.\d+)?) (\d+(?:\.\d+)?)""#;

static VIEWBOX: LazyLock<Result<Regex, regex::Error>> = LazyLock::new(|| Regex::new(VIEWBOX_PATTERN));

/// The spec's glyphs in its order, and the grid.
#[derive(Debug, Clone, PartialEq)]
pub struct Icons {
    /// Each glyph's name and SVG markup.
    pub glyphs: Vec<(String, String)>,
    /// Grid units across (the viewBox's side).
    pub grid: f64,
}

/// Why the spec couldn't be read.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum SpecError {
    /// No top-level `ICONS =` statement.
    NoIcons,
    /// No square viewBox.
    NoSquareViewBox,
    /// The ICONS statement isn't the expression this tool reads.
    Expression(String),
}

/// The icons and grid of the spec's text.
pub fn read(source: &str) -> Result<Icons, SpecError> {
    let mut statement = None;
    let mut offset = 0;
    for line in source.split_inclusive('\n') {
        if let Some(rest) = line.strip_prefix(ICONS_NAME) {
            let rest = rest.trim_start_matches([' ', '\t']);
            if let Some(value) = rest.strip_prefix('=').filter(|v| !v.starts_with('=')) {
                statement = Some(offset + (line.len() - value.len()));
            }
        }
        offset += line.len();
    }
    let start = statement.ok_or(SpecError::NoIcons)?;
    let glyphs = read_str_dict(&source[start..]).map_err(|e| SpecError::Expression(e.0))?;
    let viewbox = VIEWBOX.as_ref().map_err(|e| SpecError::Expression(e.to_string()))?;
    let caps = viewbox.captures(source).ok_or(SpecError::NoSquareViewBox)?;
    let (Some(w), Some(h)) = (caps.get(1), caps.get(2)) else {
        return Err(SpecError::NoSquareViewBox);
    };
    if w.as_str() != h.as_str() {
        return Err(SpecError::NoSquareViewBox);
    }
    let grid = w
        .as_str()
        .parse::<f64>()
        .map_err(|e| SpecError::Expression(e.to_string()))?;
    Ok(Icons { glyphs, grid })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_the_last_icons_statement_and_the_grid() {
        let src = "ICONS = {'a': 'x'}\nICONS == 1\nICONS = {\n 'b': 'y',\n}\nS = '<svg viewBox=\"0 0 24 24\">'\n";
        let icons = read(src).unwrap();
        assert_eq!(icons.glyphs, vec![("b".to_owned(), "y".to_owned())]);
        assert_eq!(icons.grid, 24.0);
    }

    #[test]
    fn needs_icons_and_a_square_grid() {
        assert_eq!(read("X = 1\n"), Err(SpecError::NoIcons));
        assert_eq!(
            read("ICONS = {}\nviewBox=\"0 0 24 20\"\n"),
            Err(SpecError::NoSquareViewBox)
        );
    }
}
