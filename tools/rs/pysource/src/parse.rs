//! A Python expression read statically: numbers, plain string literals, tuples, `dict(key=value, ...)`, unary `-`,
//! `+ - * /` on numbers (in Python's order, each step a double operation as Python's float arithmetic), `max(...)` and
//! `min(...)` of numbers (the first of equals, as Python's), and names (dotted ones too, `RF.DEEP`) the caller binds.
//! Anything else is an error saying what isn't read.

use super::scan::split_commas;

/// A statically read Python value.
#[derive(Clone, Debug, PartialEq)]
pub enum PyValue {
    /// An int or float (Python's ints here are small, so exact as doubles).
    Number(f64),
    /// A string.
    Str(String),
    /// A tuple.
    Tuple(Vec<PyValue>),
    /// `dict(key=value, ...)`, its entries in written order.
    Dict(Vec<(String, PyValue)>),
}

/// A name the caller gives a value for, as the expression's text writes it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Binding<'a> {
    /// The name (`SEAM_W`, `RF.DEEP`).
    pub name: &'a str,
    /// Its value.
    pub value: f64,
}

/// The string escapes read, as (the character after the backslash, the character it stands for).
const ESCAPES: [(char, char); 5] = [('\\', '\\'), ('\'', '\''), ('"', '"'), ('n', '\n'), ('t', '\t')];
/// The call read as a dict display.
const DICT_CALL: &str = "dict";
/// The calls read as the greatest and least of their numbers.
const MAX_CALL: &str = "max";
/// The least.
const MIN_CALL: &str = "min";

/// Reads `expr` whole (a bare comma list is a tuple).
pub fn parse(expr: &str, bindings: &[Binding<'_>]) -> Result<PyValue, String> {
    let parts = split_commas(expr);
    if parts.len() > 1 || expr.trim_end().ends_with(',') {
        return parts
            .iter()
            .map(|p| parse(p, bindings))
            .collect::<Result<_, _>>()
            .map(PyValue::Tuple);
    }
    let mut p = Parser {
        text: expr.as_bytes(),
        at: 0,
        bindings,
    };
    let v = p.sum()?;
    p.skip_space();
    if p.at != p.text.len() {
        return Err(format!("{:?} isn't read past {:?}", expr, &expr[..p.at]));
    }
    Ok(v)
}

/// A recursive-descent reader of one expression.
struct Parser<'a> {
    text: &'a [u8],
    at: usize,
    bindings: &'a [Binding<'a>],
}

impl Parser<'_> {
    fn skip_space(&mut self) {
        while self.text.get(self.at).is_some_and(u8::is_ascii_whitespace) {
            self.at += 1;
        }
    }

    fn peek(&mut self) -> Option<u8> {
        self.skip_space();
        self.text.get(self.at).copied()
    }

    fn number_of(v: PyValue) -> Result<f64, String> {
        match v {
            PyValue::Number(n) => Ok(n),
            other => Err(format!("arithmetic on {other:?}, not a number")),
        }
    }

    /// sum := product (('+' | '-') product)*
    fn sum(&mut self) -> Result<PyValue, String> {
        let mut v = self.product()?;
        while let Some(op @ (b'+' | b'-')) = self.peek() {
            self.at += 1;
            let (a, b) = (Self::number_of(v)?, Self::number_of(self.product()?)?);
            v = PyValue::Number(if op == b'+' { a + b } else { a - b });
        }
        Ok(v)
    }

    /// product := unary (('*' | '/') unary)*
    fn product(&mut self) -> Result<PyValue, String> {
        let mut v = self.unary()?;
        while let Some(op @ (b'*' | b'/')) = self.peek() {
            if self.text.get(self.at + 1) == Some(&op) {
                return Err("`**` and `//` aren't read".to_owned());
            }
            self.at += 1;
            let (a, b) = (Self::number_of(v)?, Self::number_of(self.unary()?)?);
            v = PyValue::Number(if op == b'*' { a * b } else { a / b });
        }
        Ok(v)
    }

    /// unary := '-' unary | atom
    fn unary(&mut self) -> Result<PyValue, String> {
        if self.peek() == Some(b'-') {
            self.at += 1;
            return Ok(PyValue::Number(-Self::number_of(self.unary()?)?));
        }
        self.atom()
    }

    /// atom := number | string | '(' [list] ')' | name | dict(...)
    fn atom(&mut self) -> Result<PyValue, String> {
        match self.peek() {
            Some(b'(') => self.parenthesised(),
            Some(q @ (b'"' | b'\'')) => self.string(q),
            Some(b) if b.is_ascii_digit() || b == b'.' => self.number(),
            Some(b) if b.is_ascii_alphabetic() || b == b'_' => self.name(),
            _ => Err("an operand is missing".to_owned()),
        }
    }

    /// The text up to the bracket closing the one at `self.at`, and moves past it.
    fn bracketed(&mut self) -> Result<&str, String> {
        let open = self.at;
        let mut depth = 0usize;
        let mut quote = None;
        let mut escaped = false;
        for (i, &b) in self.text.iter().enumerate().skip(open) {
            match (quote, b) {
                (Some(_), _) if escaped => escaped = false,
                (Some(_), b'\\') => escaped = true,
                (Some(q), _) if b == q => quote = None,
                (Some(_), _) => {}
                (None, b'"' | b'\'') => quote = Some(b),
                (None, b'(' | b'[' | b'{') => depth += 1,
                (None, b')' | b']' | b'}') => {
                    depth = depth.saturating_sub(1);
                    if depth == 0 {
                        self.at = i + 1;
                        return std::str::from_utf8(&self.text[open + 1..i]).map_err(|e| e.to_string());
                    }
                }
                (None, _) => {}
            }
        }
        Err("an unclosed bracket".to_owned())
    }

    fn parenthesised(&mut self) -> Result<PyValue, String> {
        let inner = self.bracketed()?.to_owned();
        if inner.trim().is_empty() {
            return Ok(PyValue::Tuple(Vec::new()));
        }
        parse(&inner, self.bindings)
    }

    fn string(&mut self, quote: u8) -> Result<PyValue, String> {
        let mut out = String::new();
        let rest = std::str::from_utf8(&self.text[self.at + 1..]).map_err(|e| e.to_string())?;
        let mut it = rest.char_indices();
        while let Some((i, c)) = it.next() {
            if c == char::from(quote) {
                self.at += 1 + i + 1;
                return Ok(PyValue::Str(out));
            }
            if c == '\\' {
                let next = it.next().map(|(_, n)| n);
                let Some(&(_, real)) = ESCAPES.iter().find(|(e, _)| Some(*e) == next) else {
                    return Err(format!("the escape \\{next:?} isn't read"));
                };
                out.push(real);
            } else {
                out.push(c);
            }
        }
        Err("an unclosed string".to_owned())
    }

    fn number(&mut self) -> Result<PyValue, String> {
        let start = self.at;
        while let Some(&b) = self.text.get(self.at) {
            let exp_sign = (b == b'+' || b == b'-') && matches!(self.text.get(self.at - 1), Some(b'e' | b'E'));
            if !(b.is_ascii_digit() || b == b'.' || b == b'_' || b == b'e' || b == b'E' || exp_sign) {
                break;
            }
            self.at += 1;
        }
        let lit = String::from_utf8_lossy(&self.text[start..self.at]).replace('_', "");
        lit.parse()
            .map(PyValue::Number)
            .map_err(|_| format!("{lit:?} isn't a number"))
    }

    fn name(&mut self) -> Result<PyValue, String> {
        let start = self.at;
        while self
            .text
            .get(self.at)
            .is_some_and(|b| b.is_ascii_alphanumeric() || *b == b'_' || *b == b'.')
        {
            self.at += 1;
        }
        let name = String::from_utf8_lossy(&self.text[start..self.at]).into_owned();
        if name == DICT_CALL && self.peek() == Some(b'(') {
            return self.dict();
        }
        if (name == MAX_CALL || name == MIN_CALL) && self.peek() == Some(b'(') {
            return self.extreme(name == MAX_CALL);
        }
        if self.peek().is_some_and(|b| b == b'(' || b == b'[') {
            return Err(format!("{name}'s call or subscript isn't read"));
        }
        let Some(b) = self.bindings.iter().find(|b| b.name == name) else {
            return Err(format!("{name} isn't a name the reader is given"));
        };
        Ok(PyValue::Number(b.value))
    }

    /// `max(a, b, ...)` or `min(...)` of numbers, from the `(`: the first of equals, as Python's.
    fn extreme(&mut self, greatest: bool) -> Result<PyValue, String> {
        let inner = self.bracketed()?.to_owned();
        let mut best: Option<f64> = None;
        for arg in split_commas(&inner) {
            let x = Self::number_of(parse(arg, self.bindings)?)?;
            let better = best.is_none_or(|b| if greatest { x > b } else { x < b });
            if better {
                best = Some(x);
            }
        }
        best.map(PyValue::Number)
            .ok_or_else(|| "max() or min() of nothing".to_owned())
    }

    /// `dict(key=value, ...)`, from the `(`.
    fn dict(&mut self) -> Result<PyValue, String> {
        let inner = self.bracketed()?.to_owned();
        let mut out = Vec::new();
        for entry in split_commas(&inner).into_iter().filter(|e| !e.is_empty()) {
            let (key, value) = entry
                .split_once('=')
                .ok_or_else(|| format!("dict entry {entry:?} isn't key=value"))?;
            out.push((key.trim().to_owned(), parse(value, self.bindings)?));
        }
        Ok(PyValue::Dict(out))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn read(expr: &str, bindings: &[Binding<'_>]) -> Result<PyValue, String> {
        parse(expr, bindings)
    }

    #[test]
    fn reads_literals_tuples_and_dicts() {
        assert_eq!(read("-1_000.5e-1", &[]), Ok(PyValue::Number(-100.05)));
        assert_eq!(
            read("(\"A\", 270.0, 'x\\'y')", &[]),
            Ok(PyValue::Tuple(vec![
                PyValue::Str("A".into()),
                PyValue::Number(270.0),
                PyValue::Str("x'y".into())
            ]))
        );
        assert_eq!(
            read("74.81, 75.6", &[]),
            Ok(PyValue::Tuple(vec![PyValue::Number(74.81), PyValue::Number(75.6)]))
        );
        assert_eq!(
            read("dict(a=3, b=(1,), c='s')", &[]),
            Ok(PyValue::Dict(vec![
                ("a".into(), PyValue::Number(3.0)),
                ("b".into(), PyValue::Tuple(vec![PyValue::Number(1.0)])),
                ("c".into(), PyValue::Str("s".into())),
            ]))
        );
    }

    #[test]
    fn evaluates_in_pythons_order_over_bound_names() {
        let seam = Binding {
            name: "SEAM_W",
            value: 0.1,
        };
        assert_eq!(read("2 * SEAM_W / 10", &[seam]), Ok(PyValue::Number(2.0 * 0.1 / 10.0)));
        let deep = Binding {
            name: "RF.DEEP",
            value: 3.3,
        };
        assert_eq!(read("RF.DEEP", &[deep]), Ok(PyValue::Number(3.3)));
        assert_eq!(
            read("max(SEAM_W + 1, 0.5 / 2, 1.1)", &[seam]),
            Ok(PyValue::Number(0.1 + 1.0))
        );
        assert_eq!(read("min(3, SEAM_W)", &[seam]), Ok(PyValue::Number(0.1)));
    }

    #[test]
    fn what_isnt_static_is_an_error() {
        assert!(read("SEAM_W", &[]).is_err());
        assert!(read("kit_scalar(\"X\")", &[]).is_err());
        assert!(read("CP[\"TIER\"]", &[]).is_err());
        assert!(read("2 ** 3", &[]).is_err());
        assert!(read("'a' + 1", &[]).is_err());
        assert!(read("max()", &[]).is_err());
    }
}
