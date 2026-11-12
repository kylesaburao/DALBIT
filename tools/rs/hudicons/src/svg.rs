//! A glyph's SVG markup as its top-level elements, read the way the generator reads `<g>{svg}</g>`: each element's
//! tag and attributes (entities decoded, and tabs and line breaks in a value read as spaces, as an XML parser
//! normalises them). Text between elements and an element's own children are skipped; markup this reader can't read
//! (an unclosed tag, a stray close tag, a bad attribute or entity) is an error.

use std::fmt;

/// One top-level element.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Element {
    /// Its tag name.
    pub tag: String,
    /// Its attributes, in their order.
    pub attrs: Vec<(String, String)>,
}

impl Element {
    /// The value of attribute `name`, if it has one.
    #[must_use]
    pub fn get(&self, name: &str) -> Option<&str> {
        self.attrs.iter().find(|(n, _)| n == name).map(|(_, v)| v.as_str())
    }
}

/// Why the markup couldn't be read.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SvgError(pub String);

impl fmt::Display for SvgError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}

/// A comment's opening and closing.
const COMMENT_OPEN: &str = "<!--";
const COMMENT_CLOSE: &str = "-->";

/// The top-level elements of `markup`.
pub fn elements(markup: &str) -> Result<Vec<Element>, SvgError> {
    let mut out = Vec::new();
    let mut depth = 0usize;
    let mut rest = markup;
    while let Some(lt) = rest.find('<') {
        rest = &rest[lt..];
        if let Some(after) = rest.strip_prefix(COMMENT_OPEN) {
            let end = after
                .find(COMMENT_CLOSE)
                .ok_or_else(|| SvgError("a comment that never closes".to_owned()))?;
            rest = &after[end + COMMENT_CLOSE.len()..];
            continue;
        }
        if let Some(after) = rest.strip_prefix("</") {
            let gt = after
                .find('>')
                .ok_or_else(|| SvgError(format!("a close tag that never ends: {rest:?}")))?;
            if depth == 0 {
                return Err(SvgError(format!("a close tag with no open one: {:?}", &rest[..gt + 3])));
            }
            depth -= 1;
            rest = &after[gt + 1..];
            continue;
        }
        let (element, closed, next) = open_tag(&rest[1..])?;
        if depth == 0 {
            out.push(element);
        }
        if !closed {
            depth += 1;
        }
        rest = next;
    }
    if depth != 0 {
        return Err(SvgError("an element that never closes".to_owned()));
    }
    Ok(out)
}

/// An open tag after its `<`: the element, whether it closed itself, and the text after it.
fn open_tag(text: &str) -> Result<(Element, bool, &str), SvgError> {
    let name_end = text
        .find(|c: char| c.is_whitespace() || c == '/' || c == '>')
        .unwrap_or(text.len());
    let tag = &text[..name_end];
    if tag.is_empty() {
        return Err(SvgError(format!("a tag with no name: {text:?}")));
    }
    let mut rest = &text[name_end..];
    let mut attrs: Vec<(String, String)> = Vec::new();
    loop {
        rest = rest.trim_start();
        if let Some(after) = rest.strip_prefix("/>") {
            return Ok((
                Element {
                    tag: tag.to_owned(),
                    attrs,
                },
                true,
                after,
            ));
        }
        if let Some(after) = rest.strip_prefix('>') {
            return Ok((
                Element {
                    tag: tag.to_owned(),
                    attrs,
                },
                false,
                after,
            ));
        }
        let eq = rest
            .find('=')
            .ok_or_else(|| SvgError(format!("a bad attribute in <{tag}>: {rest:?}")))?;
        let name = rest[..eq].trim_end();
        if name.is_empty() || name.contains(|c: char| c.is_whitespace() || c == '<' || c == '>') {
            return Err(SvgError(format!("a bad attribute in <{tag}>: {rest:?}")));
        }
        let value_text = rest[eq + 1..].trim_start();
        let quote = value_text.chars().next().filter(|c| *c == '"' || *c == '\'');
        let Some(quote) = quote else {
            return Err(SvgError(format!("an unquoted attribute in <{tag}>: {name}")));
        };
        let body = &value_text[1..];
        let close = body
            .find(quote)
            .ok_or_else(|| SvgError(format!("an attribute that never closes: {name}")))?;
        if attrs.iter().any(|(n, _)| n == name) {
            return Err(SvgError(format!("a repeated attribute in <{tag}>: {name}")));
        }
        attrs.push((name.to_owned(), decode(&body[..close])?));
        rest = &body[close + 1..];
    }
}

/// An attribute value with its entities decoded and its tabs and line breaks read as spaces.
fn decode(raw: &str) -> Result<String, SvgError> {
    let mut out = String::new();
    let mut rest = raw;
    while let Some(amp) = rest.find('&') {
        out.push_str(&rest[..amp]);
        let after = &rest[amp + 1..];
        let semi = after
            .find(';')
            .ok_or_else(|| SvgError(format!("an entity with no ';': {raw:?}")))?;
        let name = &after[..semi];
        let ch = match name {
            "amp" => '&',
            "lt" => '<',
            "gt" => '>',
            "quot" => '"',
            "apos" => '\'',
            _ => {
                let code = if let Some(hex) = name.strip_prefix("#x") {
                    u32::from_str_radix(hex, 16).ok()
                } else if let Some(dec) = name.strip_prefix('#') {
                    dec.parse::<u32>().ok()
                } else {
                    None
                };
                code.and_then(char::from_u32)
                    .ok_or_else(|| SvgError(format!("an entity this reader can't read: &{name};")))?
            }
        };
        out.push(ch);
        rest = &after[semi + 1..];
    }
    out.push_str(rest);
    Ok(out
        .chars()
        .map(|c| if c == '\t' || c == '\n' || c == '\r' { ' ' } else { c })
        .collect())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_top_level_elements_and_their_attributes() {
        let els = elements("<circle cx=\"12\" r='9'/> <path d=\"M1 2&amp;\"></path><g><rect x=\"1\"/></g>").unwrap();
        assert_eq!(els.len(), 3);
        assert_eq!(els[0].tag, "circle");
        assert_eq!(els[0].get("r"), Some("9"));
        assert_eq!(els[1].get("d"), Some("M1 2&"));
        assert_eq!(els[2].tag, "g");
    }

    #[test]
    fn refuses_broken_markup() {
        assert!(elements("<path d=\"M1 2\">").is_err());
        assert!(elements("</path>").is_err());
        assert!(elements("<path d=M1/>").is_err());
        assert!(elements("<path d=\"1\" d=\"2\"/>").is_err());
    }
}
