//! Fills Python `str.format`-style templates (`{name}` fields), so message templates can stay byte-identical to the
//! Python constants they port.

const FIELD_OPEN: char = '{';
const FIELD_CLOSE: char = '}';

/// The template with each `{name}` field replaced by its value in `fields`, in one pass (a value that contains a
/// field name is not expanded again). A field missing from `fields` is left as written.
pub(crate) fn fill(template: &str, fields: &[(&str, &str)]) -> String {
    let mut out = String::with_capacity(template.len());
    let mut rest = template;
    while let Some(open) = rest.find(FIELD_OPEN) {
        out.push_str(&rest[..open]);
        let after = &rest[open + FIELD_OPEN.len_utf8()..];
        let Some(close) = after.find(FIELD_CLOSE) else {
            out.push_str(&rest[open..]);
            return out;
        };
        let name = &after[..close];
        match fields.iter().find(|(key, _)| *key == name) {
            Some((_, value)) => out.push_str(value),
            None => out.push_str(&rest[open..open + FIELD_OPEN.len_utf8() + close + FIELD_CLOSE.len_utf8()]),
        }
        rest = &after[close + FIELD_CLOSE.len_utf8()..];
    }
    out.push_str(rest);
    out
}

/// The template's text before its first `{name}` field (the whole template when it has none).
pub(crate) fn literal_prefix(template: &str) -> &str {
    template.split(FIELD_OPEN).next().unwrap_or(template)
}

#[cfg(test)]
mod tests {
    use super::{fill, literal_prefix};

    #[test]
    fn literal_prefix_stops_at_the_first_field() {
        assert_eq!(literal_prefix("waiting for {path} ({free})"), "waiting for ");
        assert_eq!(literal_prefix("no fields"), "no fields");
    }

    #[test]
    fn fills_named_fields() {
        assert_eq!(
            fill("pid {pid} in {cwd}", &[("pid", "7"), ("cwd", "/a")]),
            "pid 7 in /a"
        );
    }

    #[test]
    fn does_not_expand_a_value_twice() {
        assert_eq!(fill("{a} {b}", &[("a", "{b}"), ("b", "x")]), "{b} x");
    }

    #[test]
    fn leaves_unknown_and_unclosed_fields() {
        assert_eq!(fill("{x} {y", &[("a", "1")]), "{x} {y");
    }
}
