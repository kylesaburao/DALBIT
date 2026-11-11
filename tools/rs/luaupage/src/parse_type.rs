//! The reader's types ([`crate::parse`]'s grammar: `type`, `simple`, `tbody`, `tfield`).

use crate::error::Result;
use crate::lex::Kind;
use crate::parse::Parser;
use crate::types::{TypeExpr, TypeField, TypeKey};

impl Parser<'_> {
    /// A type.
    pub(crate) fn ty(&mut self) -> Result<TypeExpr> {
        let first = self.simple_type()?;
        if !self.is(b'|') {
            return Ok(first);
        }
        let mut members = vec![first];
        while self.is(b'|') {
            self.advance()?;
            members.push(self.simple_type()?);
        }
        Ok(TypeExpr::Union(members))
    }

    /// A type without a union: a name or a table type, then any `?`.
    pub(crate) fn simple_type(&mut self) -> Result<TypeExpr> {
        let mut t = if self.is(b'{') {
            self.table_type()?
        } else {
            TypeExpr::name(self.name("a type")?)
        };
        while self.is(b'?') {
            self.advance()?;
            t = TypeExpr::optional(t);
        }
        Ok(t)
    }

    /// A table type, from its `{`: `{}`, an array `{ T }` or fields.
    pub(crate) fn table_type(&mut self) -> Result<TypeExpr> {
        self.advance()?;
        if self.is(b'}') {
            self.advance()?;
            return Ok(TypeExpr::Table(Vec::new()));
        }
        let named = self.tok.kind == Kind::Name && self.peek()?.kind == Kind::Punct(b':');
        if !named && !self.is(b'[') {
            let elem = self.ty()?;
            self.expect(b'}', "`}` closing an array type")?;
            return Ok(TypeExpr::array(elem));
        }
        let mut fields = Vec::new();
        while !self.is(b'}') {
            let key = if self.is(b'[') {
                self.advance()?;
                let key = if self.tok.kind == Kind::Str {
                    TypeKey::Name(self.string("a string key")?)
                } else {
                    TypeKey::Indexer(self.ty()?)
                };
                self.expect(b']', "`]`")?;
                key
            } else {
                TypeKey::Name(self.name("a field's name")?.to_owned())
            };
            self.expect(b':', "`:`")?;
            fields.push(TypeField { key, ty: self.ty()? });
            if self.is(b',') || self.is(b';') {
                self.advance()?;
            } else if !self.is(b'}') {
                return Err(self.expected("`,` or `}`"));
            }
        }
        self.advance()?;
        Ok(TypeExpr::Table(fields))
    }
}
