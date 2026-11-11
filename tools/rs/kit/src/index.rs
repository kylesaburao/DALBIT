//! Indexing: `base[key]` and `base.name` on tables (shared by reference), engine globals (`math.pi`, `Enum.Material`),
//! enum types and the components of a Color3 or a Vector3.

use std::sync::Arc;

use crate::ast::Span;
use crate::builtins::{self, ENUM};
use crate::eval_expr::bare;
use crate::heap::{Slot, Sources, Val};
use crate::machine::{Machine, to_key};
use crate::value::EnumItem;

/// A Color3's component fields, in order.
const COLOR3_FIELDS: [&str; 3] = ["R", "G", "B"];
/// A Vector3's component fields, in order.
const VECTOR3_FIELDS: [&str; 3] = ["X", "Y", "Z"];

/// The component named `name`, of `values` in the order of `fields`.
fn component(fields: &[&str; 3], name: Option<&str>, values: [f64; 3]) -> Option<f64> {
    let at = fields.iter().position(|f| Some(*f) == name)?;
    values.get(at).copied()
}

impl Machine<'_> {
    /// `base[key]`. A table's entry keeps only its own sources (not the table's), so a field's fingerprint follows
    /// that field alone; an engine value's field keeps the base's (`M.Slate` depends on `local M = Enum.Material`).
    pub(crate) fn index(&mut self, base: Slot, key: Slot, span: Span) -> Slot {
        let with_key = |slot: Slot, key: &Slot| Slot {
            val: slot.val,
            sources: slot.sources.with(&key.sources),
        };
        let name = if let Val::Str(s) = &key.val {
            Some(s.clone())
        } else {
            None
        };
        let base_sources = base.sources.clone().with(&key.sources);
        let from_base = |val| Slot {
            val,
            sources: base_sources.clone(),
        };
        match base.val {
            Val::Table(t) => match to_key(&key.val).map(|k| self.heap.get(t, &k).map(|s| s.cloned())) {
                Some(Ok(Some(slot))) => with_key(slot, &key),
                Some(Ok(None)) => with_key(bare(Val::Nil), &key),
                Some(Err(taint)) => Slot {
                    val: Val::Unknown(Box::new(taint.clone())),
                    sources: Sources::one(taint.at).with(&key.sources),
                },
                None => {
                    let u = self.may_hold(vec![t], self.key(span), "a key outside the static subset");
                    Slot {
                        val: Val::Unknown(Box::new(u)),
                        sources: Sources::one(self.key(span)).with(&key.sources),
                    }
                }
            },
            Val::Global(path) => match name {
                Some(n) if &*path == ENUM => from_base(Val::EnumType(n)),
                Some(n) => {
                    let full = format!("{path}.{n}");
                    from_base(builtins::constant(&full).unwrap_or_else(|| Val::Global(Arc::from(full.as_str()))))
                }
                None => self.unknown(span, "an engine value indexed by a non-string key"),
            },
            Val::EnumType(t) => match name {
                Some(n) => from_base(Val::Enum(EnumItem {
                    enum_type: t.to_string(),
                    name: n.to_string(),
                })),
                None => self.unknown(span, "an enum indexed by a non-string key"),
            },
            Val::Color3(c) => match component(&COLOR3_FIELDS, name.as_deref(), [c.r, c.g, c.b]) {
                Some(n) => from_base(Val::Num(n)),
                None => self.unknown(span, "a Color3 field other than R, G or B"),
            },
            Val::Vector3(v) => match component(&VECTOR3_FIELDS, name.as_deref(), [v.x, v.y, v.z]) {
                Some(n) => from_base(Val::Num(n)),
                None => self.unknown(span, "a Vector3 field other than X, Y or Z"),
            },
            Val::Unknown(u) => Slot {
                val: Val::Unknown(u),
                sources: base_sources,
            },
            other => self.unknown(span, &format!("indexes a {}", other.type_name())),
        }
    }
}
