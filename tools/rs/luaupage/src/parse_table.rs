//! The reader's tables ([`crate::parse`]'s grammar: `table` and `field`): a table is all keyed fields (a [`Map`]) or
//! all positional ones; a flat numeric list is kept as numbers, so a list of them becomes [`Value::Rows`] without a
//! copy.

use crate::error::{ReadProblem, Result};
use crate::lex::{Kind, read_error};
use crate::number::Number;
use crate::parse::{Calls, Parser};
use crate::value::{Map, Row, Value};

/// What a table's positional and keyed fields have built so far.
pub(crate) enum Acc {
    /// Nothing yet.
    Empty,
    /// Numbers only.
    Numbers(Vec<Number>),
    /// Non-empty flat numeric lists only.
    Rows(Vec<Row>),
    /// Any positional values.
    Items(Vec<Value>),
    /// Keyed fields only.
    Keyed(Map),
}

/// A table as read: a flat numeric list kept as numbers, so a list of them becomes rows without a copy.
pub(crate) enum Table {
    /// A non-empty flat numeric list.
    Numbers(Vec<Number>),
    /// Anything else.
    Value(Value),
}

impl Table {
    /// The table as a value.
    pub(crate) fn into_value(self) -> Value {
        match self {
            Self::Numbers(n) => Value::List(n.into_iter().map(Value::Number).collect()),
            Self::Value(v) => v,
        }
    }
}

impl Parser<'_> {
    /// A table, from its `{`.
    pub(crate) fn table(&mut self, calls: Calls) -> Result<Table> {
        self.advance()?;
        let mut acc = Acc::Empty;
        while !self.is(b'}') {
            let at = self.tok;
            let key = self.field_key()?;
            acc = match (acc, key) {
                (Acc::Empty, Some(k)) => {
                    let mut m = Map::new();
                    m.insert(k, self.expr(calls)?)?;
                    Acc::Keyed(m)
                }
                (Acc::Keyed(mut m), Some(k)) => {
                    if m.get(&k).is_some() {
                        return Err(read_error(self.src.as_bytes(), at.start, ReadProblem::DuplicateKey(k)));
                    }
                    m.insert(k, self.expr(calls)?)?;
                    Acc::Keyed(m)
                }
                (Acc::Keyed(_), None) | (_, Some(_)) => {
                    return Err(read_error(self.src.as_bytes(), at.start, ReadProblem::MixedTable));
                }
                (acc, None) => self.positional(acc, calls)?,
            };
            if self.is(b',') || self.is(b';') {
                self.advance()?;
            } else if !self.is(b'}') {
                return Err(self.expected("`,` or `}`"));
            }
        }
        self.advance()?;
        Ok(match acc {
            Acc::Empty => Table::Value(Value::List(Vec::new())),
            Acc::Numbers(n) => Table::Numbers(n),
            Acc::Rows(r) => Table::Value(Value::Rows(r)),
            Acc::Items(v) => Table::Value(Value::List(v)),
            Acc::Keyed(m) => Table::Value(Value::Map(m)),
        })
    }

    /// A field's key and its `=`, when the field is keyed.
    pub(crate) fn field_key(&mut self) -> Result<Option<String>> {
        if self.tok.kind == Kind::Name && self.peek()?.kind == Kind::Punct(b'=') {
            let key = self.text(self.tok).to_owned();
            self.advance()?;
            self.advance()?;
            return Ok(Some(key));
        }
        if self.is(b'[') {
            self.advance()?;
            let key = self.string("a string key")?;
            self.expect(b']', "`]`")?;
            self.expect(b'=', "`=`")?;
            return Ok(Some(key));
        }
        Ok(None)
    }

    /// Adds one positional entry to `acc`.
    pub(crate) fn positional(&mut self, acc: Acc, calls: Calls) -> Result<Acc> {
        let at = self.tok.start;
        let src = self.src.as_bytes();
        let mixed = || read_error(src, at, ReadProblem::MixedTable);
        let entry = match self.tok.kind {
            Kind::Punct(b'{') => self.table(calls)?,
            Kind::Number | Kind::Punct(b'-') => {
                let n = self.number()?;
                return Ok(match acc {
                    Acc::Empty => Acc::Numbers(vec![n]),
                    Acc::Numbers(mut v) => {
                        v.push(n);
                        Acc::Numbers(v)
                    }
                    other => push_item(other, Value::Number(n)).ok_or_else(mixed)?,
                });
            }
            _ => Table::Value(self.expr(calls)?),
        };
        Ok(match (acc, entry) {
            (Acc::Empty, Table::Numbers(row)) => Acc::Rows(vec![row]),
            (Acc::Rows(mut rows), Table::Numbers(row)) => {
                rows.push(row);
                Acc::Rows(rows)
            }
            (acc, entry) => push_item(acc, entry.into_value()).ok_or_else(mixed)?,
        })
    }
}

/// `acc` as a general list with `v` added; `None` when `acc` is keyed.
fn push_item(acc: Acc, v: Value) -> Option<Acc> {
    let mut items = match acc {
        Acc::Empty => Vec::new(),
        Acc::Numbers(n) => n.into_iter().map(Value::Number).collect(),
        Acc::Rows(rows) => rows
            .into_iter()
            .map(|r| Value::List(r.into_iter().map(Value::Number).collect()))
            .collect(),
        Acc::Items(items) => items,
        Acc::Keyed(_) => return None,
    };
    items.push(v);
    Some(Acc::Items(items))
}
