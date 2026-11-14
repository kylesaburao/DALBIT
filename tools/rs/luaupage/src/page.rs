//! One page (a generated module) and its text.
//!
//! A page is, in this order, each block after the first separated by a blank line:
//!
//! ```text
//! <header>                                    --!strict (optional) and the comment lines
//! local Page1 = require("./Module1")          the page requires, one a line
//! <JOIN_SOURCE>                               the paging join, when the page joins
//! export type K = <type>                      each typed local: its type, a blank line, then the local
//!
//! local k: K = <value>
//! <REJOIN_SOURCE>                             the rebasing join, when the page rejoins (crate::rejoin)
//! return <value>
//! ```
//!
//! This is `seoul_plan_luau.py`'s module text after StyLua: the writer's text is StyLua-stable, and is StyLua's own
//! layout of the Python's text except where a typed local's value or an exported type doesn't fit its statement's
//! line: StyLua may hang it on the next line, and the writer expands it ([`crate::types`]' doc).

use crate::error::Result;
use crate::header::Header;
use crate::layout::{self, Ctx, REQUIRE_FN};
use crate::rejoin::{REJOIN_COMMENT, REJOIN_SOURCE};
use crate::text::{LIMIT_LOCAL, LIMIT_RETURN, LIMIT_TYPE_EXPORT, push_string};
use crate::types::{self, TypeCtx, TypeExpr};
use crate::value::Value;

/// The paging join's comment line, which the writer puts before it (`seoul_plan_luau.JOIN_SOURCE`).
pub const JOIN_COMMENT: &str =
    "-- The pages' slices of one row list, in page order, as one list (each row keeps its index).\n";
/// The paging join, exactly as a paged module defines it (`seoul_plan_luau.JOIN_SOURCE`); the reader takes no other
/// function.
pub const JOIN_SOURCE: &str = "local function join(slices: { { { number } } }): { { number } }
\tlocal out: { { number } } = {}
\tfor _, slice in slices do
\t\ttable.move(slice, 1, #slice, #out + 1, out)
\tend
\treturn out
end
";

/// A `return` statement's value.
const RETURN_CTX: Ctx = Ctx {
    limit: LIMIT_RETURN,
    suffix: 0,
    extra: 0,
};
/// A local's value.
const LOCAL_CTX: Ctx = Ctx {
    limit: LIMIT_LOCAL,
    suffix: 0,
    extra: 0,
};
/// An exported type.
const EXPORT_CTX: TypeCtx = TypeCtx {
    limit: LIMIT_TYPE_EXPORT,
    suffix: 0,
    extra: 0,
    expand: false,
};

/// `local <local> = require("<path>")`.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Require {
    /// The local.
    pub local: String,
    /// The require path, as written (`./Module`).
    pub path: String,
}

/// `export type <type_name> = <ty>` then `local <local>: <type_name> = <value>`.
#[derive(Clone, Debug, PartialEq)]
pub struct TypedLocal {
    /// The exported type's name.
    pub type_name: String,
    /// The type.
    pub ty: TypeExpr,
    /// The local.
    pub local: String,
    /// Its value.
    pub value: Value,
}

/// One page.
#[derive(Clone, Debug, PartialEq)]
pub struct Page {
    /// The header.
    pub header: Header,
    /// The requires, in order.
    pub requires: Vec<Require>,
    /// Whether the page defines the paging join.
    pub join: bool,
    /// Whether the page defines the rebasing join ([`crate::rejoin`]), after its typed locals.
    pub rejoin: bool,
    /// The typed locals, in order.
    pub typed: Vec<TypedLocal>,
    /// The returned value.
    pub ret: Value,
}

impl Page {
    /// A page that returns `ret`, with no requires, joins or typed locals.
    #[must_use]
    pub fn new(header: Header, ret: Value) -> Self {
        Self {
            header,
            requires: Vec::new(),
            join: false,
            rejoin: false,
            typed: Vec::new(),
            ret,
        }
    }

    /// The page's text, in StyLua's format. The same page always gives the same bytes.
    pub fn render(&self) -> Result<String> {
        let mut out = String::new();
        self.write_head(&mut out)?;
        out.push_str("return ");
        let start = out.len() - "return ".len();
        layout::write_value(&mut out, &self.ret, 0, start, RETURN_CTX)?;
        out.push('\n');
        Ok(out)
    }

    /// Appends everything before the `return`: the header, requires, join, typed locals and rebasing join, each block
    /// followed by a blank line.
    pub(crate) fn write_head(&self, out: &mut String) -> Result<()> {
        self.header.check()?;
        self.header.write(out);
        if !self.requires.is_empty() {
            for r in &self.requires {
                layout::check_local(&r.local)?;
                out.push_str("local ");
                out.push_str(&r.local);
                out.push_str(" = ");
                out.push_str(REQUIRE_FN);
                out.push('(');
                push_string(out, &r.path);
                out.push_str(")\n");
            }
            out.push('\n');
        }
        if self.join {
            out.push_str(JOIN_COMMENT);
            out.push_str(JOIN_SOURCE);
            out.push('\n');
        }
        for t in &self.typed {
            write_typed(out, t)?;
        }
        if self.rejoin {
            out.push_str(REJOIN_COMMENT);
            out.push_str(REJOIN_SOURCE);
            out.push('\n');
        }
        Ok(())
    }
}

/// Appends a typed local and the blank lines after its type and after it.
fn write_typed(out: &mut String, t: &TypedLocal) -> Result<()> {
    layout::check_local(&t.type_name)?;
    layout::check_local(&t.local)?;
    let start = out.len();
    out.push_str("export type ");
    out.push_str(&t.type_name);
    out.push_str(" = ");
    types::write_type(out, &t.ty, 0, start, EXPORT_CTX)?;
    out.push_str("\n\n");
    let start = out.len();
    out.push_str("local ");
    out.push_str(&t.local);
    out.push_str(": ");
    out.push_str(&t.type_name);
    out.push_str(" = ");
    layout::write_value(out, &t.value, 0, start, LOCAL_CTX)?;
    out.push_str("\n\n");
    Ok(())
}
