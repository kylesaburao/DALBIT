//! HudIconShapes.luau's text: the header, the grid, the glyph names and each glyph's shapes, laid out as StyLua lays
//! them out for the repo's `stylua.toml` (a table on one line when it fits, else one item per line with trailing
//! commas), so the file needs no StyLua run.

use crate::shapes::Shapes;

/// Numbers are rounded to this many decimal places.
pub const DECIMALS: usize = 3;
/// stylua.toml's column_width.
const COLUMN_WIDTH: usize = 120;
/// stylua.toml's indent_width.
const TAB_WIDTH: usize = 4;

/// A number rounded to DECIMALS places with its trailing zeros (and point) dropped; a negative zero is `0`.
#[must_use]
pub fn fmt(v: f64) -> String {
    let s = format!("{v:.DECIMALS$}");
    let s = s.trim_end_matches('0').trim_end_matches('.');
    if s == "-0" || s.is_empty() {
        "0".to_owned()
    } else {
        s.to_owned()
    }
}

/// A line's width with each tab at TAB_WIDTH.
fn width(line: &str) -> usize {
    line.chars().map(|c| if c == '\t' { TAB_WIDTH } else { 1 }).sum()
}

/// A table StyLua's way: on one line when it fits, else one item per line with trailing commas.
#[must_use]
pub fn table_lines(indent: usize, head: &str, items: &[String], tail: &str) -> Vec<String> {
    let tabs = "\t".repeat(indent);
    if items.is_empty() {
        return vec![format!("{tabs}{head}{{}}{tail}")];
    }
    let one = format!("{tabs}{head}{{ {} }}{tail}", items.join(", "));
    if width(&one) <= COLUMN_WIDTH && !one.contains('\n') {
        return vec![one];
    }
    let mut out = vec![format!("{tabs}{head}{{")];
    for item in items {
        out.extend(format!("{item},").split('\n').map(|part| format!("{tabs}\t{part}")));
    }
    out.push(format!("{tabs}}}{tail}"));
    out
}

fn tuple_item(values: &[f64]) -> String {
    let parts: Vec<String> = values.iter().map(|v| fmt(*v)).collect();
    format!("{{ {} }}", parts.join(", "))
}

/// The shape kinds in the order a glyph lists them, with their items.
fn kinds(shapes: &Shapes) -> [(&'static str, Vec<String>); 4] {
    [
        ("rings", shapes.rings.iter().map(|t| tuple_item(t)).collect()),
        ("rects", shapes.rects.iter().map(|t| tuple_item(t)).collect()),
        ("lines", shapes.lines.iter().map(|t| tuple_item(t)).collect()),
        ("dots", shapes.dots.iter().map(|t| tuple_item(t)).collect()),
    ]
}

/// One glyph's entry in the GLYPHS table.
#[must_use]
pub fn glyph_lines(name: &str, shapes: &Shapes) -> Vec<String> {
    let kinds = kinds(shapes);
    let fields: Vec<String> = kinds
        .iter()
        .map(|(key, items)| table_lines(0, &format!("{key} = "), items, "").join("\n"))
        .collect();
    let one = format!("\t{name} = {{ {} }},", fields.join(", "));
    if !one.contains('\n') && width(&one) <= COLUMN_WIDTH {
        return vec![one];
    }
    let mut out = vec![format!("\t{name} = {{")];
    for (key, items) in &kinds {
        out.extend(table_lines(2, &format!("{key} = "), items, ","));
    }
    out.push("\t},".to_owned());
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn numbers_drop_trailing_zeros_and_negative_zero() {
        assert_eq!(fmt(12.0), "12");
        assert_eq!(fmt(7.5), "7.5");
        assert_eq!(fmt(-0.0004), "0");
        assert_eq!(fmt(0.0625), "0.062");
        assert_eq!(fmt(0.0), "0");
        assert_eq!(fmt(-1.23456), "-1.235");
    }

    #[test]
    fn a_table_breaks_one_item_per_line_past_the_column_width() {
        let short = table_lines(0, "x = ", &["1".to_owned()], "");
        assert_eq!(short, vec!["x = { 1 }"]);
        let items: Vec<String> = (0..40).map(|i| format!("item{i}")).collect();
        let long = table_lines(1, "x = ", &items, ",");
        assert_eq!(long.first().map(String::as_str), Some("\tx = {"));
        assert_eq!(long.last().map(String::as_str), Some("\t},"));
        assert_eq!(long[1], "\t\titem0,");
    }
}
