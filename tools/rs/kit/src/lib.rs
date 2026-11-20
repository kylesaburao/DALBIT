//! Kit's values for the Rust tools: `studio/build/Kit.luau` and the modules it requires (Kit's siblings from
//! [`KIT_MODULES`], as `studio/gates/kit_modules.txt` lists them, and the plan module [`PLAN_MODULE`]) read as typed
//! values, each with a fingerprint of the source text that decides it, so a graph node reading `Kit.Detail.JOINT_TOL`
//! rebuilds only when that entry's text (or an entry it reads) changes.
//!
//! [`Kit::load`] reads the files, parses them whole (Luau's full grammar: a text Luau wouldn't parse is a
//! [`KitError::Parse`] naming the line) and evaluates them statically. Lookups take a path of keys (`["Detail",
//! "JOINT_TOL"]`; a segment that is an integer names a list index first, else the string key): [`Kit::value`],
//! [`Kit::number`], [`Kit::str`], [`Kit::table`], [`Kit::list`], [`Kit::keys`] (the empty path lists Kit's own) and
//! [`Kit::fingerprint`]. [`Kit::load_module`] reads another module the same way (a context module's finish table), its
//! requires of modules outside Kit unknown.
//!
//! # The static subset
//!
//! Top-level statements and the statements of top-level `do` blocks run in order, as Luau runs them:
//! - `local` (type annotations dropped), `local function`, `function a.b.c` and `function a.b:c`, assignments to
//!   locals and to table fields (`Kit.A.B = ...`, `d.X = ...` through a local holding a table), compound assignments
//!   (`x /= y`), call statements, `return`;
//! - tables are shared by reference as in Luau, so `Kit.Finish.X = Kit.Palette.Y` is the same table;
//! - a call to a Luau function the modules define (`(function() ... end)()`, `Kit.twice(3)`, `t:get()`) runs its body
//!   the same way, its parameters bound to the arguments, up to [`MAX_CALL_DEPTH`] calls deep.
//!
//! Expressions computed exactly:
//! - `nil`, booleans, numbers (decimal, hex, binary, `_`), strings (every escape), table constructors (positional,
//!   `name =` and `[key] =` fields);
//! - locals, globals, field and index reads (string and integral keys), `Enum.<Type>.<Item>`;
//! - `+ - * / // % ^` and unary `-` on numbers (Luau's `//` and `%`), `..` on two strings, `not`, `and`, `or`,
//!   if-expressions with static conditions, `#` of a string or a list without holes;
//! - the calls `Color3.fromRGB`, `Color3.new`, `Vector3.new`, `table.freeze`, `table.clone`, `math.max`, `math.min`,
//!   `math.abs`, `math.floor`, `math.ceil`, `math.sqrt`, `math.rad`, `math.round`, `math.clamp`, the constants
//!   `math.pi`, `math.huge`, `Vector3.zero` and `Vector3.one`, the fields `R G B` of a Color3 and `X Y Z` of a Vector3;
//! - `require(script.Parent.<Name>)` of a module Kit reads.
//!
//! Anything else is a value known only when Kit runs: a lookup that reaches it is [`KitError::NotStatic`], naming the
//! file and line that decide it. That covers another builtin's call (`string.format`), an engine call
//! (`game:GetService`), a comparison, `..` with a number, Vector3 arithmetic, an interpolated string and `...`.
//!
//! A `for`, `while`, `repeat` or `if` statement, a call kit doesn't compute, and the rest of a function after a loop
//! or branch that may return are not run but traced: whatever they may change becomes unknown, so a value is never
//! one Kit's run would change. A table `table.freeze` froze before them is never changed by them, as Luau refuses
//! every write to it (freezing is shallow: the tables it holds are changed as any other, and a `table.clone` of it
//! isn't frozen). A table they iterate, or read by a key known only when Kit runs, keeps its own keys: a call, write
//! or escape through one of its entries reaches what it holds (the tables throughout, the functions as called), except
//! in a function literal or a function reached through a value, which may run after later entries are stored and so
//! marks the table throughout. A table they pass to a function that may keep it, store where the trace can't follow,
//! alias in a stored place or return is unknown throughout (with the tables it holds). A Luau function they call is traced too, each parameter standing for
//! its argument when that is a value the trace can follow (a table, an entry of one, a function), so the call marks
//! only what its body does through them; an argument it can't follow is passed as kept, as is every argument of a
//! second call in the same reading, of a call passing more arguments than the function names or of one whose last
//! argument spreads. A field or local they assign is unknown, and a table written with a key known only when Kit runs
//! has every key unknown (the tables it holds unchanged), except a write keyed by a generic `for`'s key variable over
//! a table whose keys are all known (`for name, v in SIGNATURE do F[name] = v[1] end`, the variable assigned nowhere in
//! the loop), which marks only those keys' fields. A value such writes store in a table's field (a name or field read)
//! is kept there, not escaped: the tables it may be are recorded, so a later call or write through one of those
//! fields marks them. A static assignment after the trace makes that key known again. The traced code is read
//! again until a reading marks nothing new, so code that may run more than once (a loop body) writes through what its
//! later statements stored. A call or write through a value known only when Kit runs repeats the marks of the trace
//! that made it and reaches what a field or local that trace overwrote held; a write through a table's entries also
//! reaches what its unknown entries and its own taint may hold. A call or write the trace can't follow at all (a
//! callable table, code in an interpolated string) makes everything unknown ([`Kit::untraceable`] lists them; today's
//! Kit has none).
//!
//! # Values and fingerprints
//!
//! A [`Value`] is a boolean, number, string, [`Color3`], [`Vector3`], [`EnumItem`], a [`Table`] tree, or a function
//! (by where it is defined). A table with any unknown value in it can't be read whole; its static fields still can.
//! [`Kit::fingerprint`] hashes the text of every span the value comes from, the entries it reads included, through
//! `cache`'s [`cache::FingerprintBuilder`]; a block's fingerprint covers every statement that fills it, and a path
//! through a value that isn't static has none ([`KitError::NotStatic`]).

mod assigns;
mod ast;
mod builtins;
mod call;
mod env;
mod error;
mod eval_expr;
mod exec;
mod heap;
mod index;
mod kit;
mod lex;
mod lex_text;
mod machine;
mod parse;
mod parse_expr;
mod parse_stmt;
mod parse_type;
mod source;
mod taint;
mod token;
mod value;
mod values;
mod walk;
mod walk_keys;
mod walk_res;

pub use call::MAX_CALL_DEPTH;
pub use error::{KitError, Place};
pub use kit::{FINGERPRINT_DOMAIN, KIT_NAME, Kit};
pub use source::{
    KIT_ENTRY, KIT_FORWARD_HELPER, KIT_FORWARDERS, KIT_MODULES, KIT_MODULES_FILE, PALETTE_MODULE, PLAN_MODULE,
    REQUIRE_FORM,
};
pub use value::{Color3, EnumItem, Key, RGB_MAX, Table, Value, Vector3};
