//! [`Kit`]: the loaded values, typed lookups by path, and each path's fingerprint.

use std::collections::BTreeSet;
use std::path::Path;

use cache::{Fingerprint, FingerprintBuilder};

use crate::error::{KitError, Place};
use crate::heap::{Heap, Slot, SpanKey, TableId, Unknown, Val};
use crate::machine::Machine;
use crate::source::{KIT_MODULES, Sources as Files};
use crate::value::{Key, Table, Value};

/// The fingerprint domain of a Kit path.
pub const FINGERPRINT_DOMAIN: &str = "kit.path";
/// The name Kit's paths start with in messages.
pub const KIT_NAME: &str = "Kit";
/// Joins a path's segments in messages.
const PATH_SEPARATOR: &str = ".";

/// Kit's values, read from a checkout's sources (or another module's, [`Kit::load_module`]).
#[derive(Debug)]
pub struct Kit {
    name: &'static str,
    files: Files,
    heap: Heap,
    root: Slot,
    global_taints: Vec<Unknown>,
}

/// Kit is shared by the graph's worker threads: it is `Send` and `Sync` (checked when the crate builds).
const _: () = {
    const fn shareable<T: Send + Sync>() {}
    shareable::<Kit>();
};

impl Kit {
    /// Reads and evaluates Kit under `repo_root`: `KIT_MODULES[0]`, the siblings it requires and the plan module.
    pub fn load(repo_root: &Path) -> Result<Self, KitError> {
        Self::load_module(repo_root, KIT_MODULES[0], KIT_NAME)
    }

    /// Reads and evaluates another module the same way, its value the one it returns: `entry` (repo-relative), with
    /// Kit's siblings it requires by [`crate::REQUIRE_FORM`] and the plan module; any other `require` is a call kit
    /// doesn't evaluate, so its value is known only when the module runs. Messages name its paths from `name`
    /// (`Context.Finish.TowerGlass`).
    pub fn load_module(repo_root: &Path, entry: &'static str, name: &'static str) -> Result<Self, KitError> {
        let mut machine = Machine::new(repo_root);
        let root = machine.load_entry(entry)?;
        let Machine {
            files,
            heap,
            global_taints,
            ..
        } = machine;
        Ok(Self {
            name,
            files,
            heap,
            root,
            global_taints,
        })
    }

    /// The repo-relative paths of the files read, in the order first required.
    pub fn files(&self) -> Vec<&str> {
        self.files.files.iter().map(|f| f.path.as_str()).collect()
    }

    /// Where each trace that made every table and local unknown is (a call or write through a value known only when
    /// Kit runs); empty for today's Kit.
    pub fn untraceable(&self) -> Vec<Place> {
        self.global_taints.iter().map(|u| self.place(u.at)).collect()
    }

    /// A path's text for messages: `Kit.A.B`.
    fn path_text(&self, path: &[&str]) -> String {
        std::iter::once(self.name)
            .chain(path.iter().copied())
            .collect::<Vec<_>>()
            .join(PATH_SEPARATOR)
    }

    fn place(&self, at: SpanKey) -> Place {
        self.files.place(at.file, at.span.start)
    }

    fn not_static(&self, path: &[&str], u: &Unknown) -> KitError {
        KitError::NotStatic {
            path: self.path_text(path),
            place: self.place(u.at),
            reason: u.reason.to_string(),
        }
    }

    /// The slot at `path` (the empty path is Kit itself).
    fn slot(&self, path: &[&str]) -> Result<&Slot, KitError> {
        let mut slot = &self.root;
        for (depth, segment) in path.iter().enumerate() {
            let here = &path[..depth];
            let t = match &slot.val {
                Val::Table(t) => *t,
                Val::Unknown(u) => return Err(self.not_static(here, u)),
                other => {
                    return Err(KitError::NotATable {
                        path: self.path_text(here),
                        found: other.type_name(),
                    });
                }
            };
            let found = match segment.parse::<i64>() {
                Ok(i) => match self.heap.get(t, &Key::Index(i)) {
                    Ok(None) => self.heap.get(t, &Key::Name((*segment).to_owned())),
                    other => other,
                },
                Err(_) => self.heap.get(t, &Key::Name((*segment).to_owned())),
            };
            slot = match found {
                Ok(Some(s)) => s,
                Ok(None) => {
                    return Err(KitError::NotFound {
                        path: self.path_text(&path[..=depth]),
                    });
                }
                Err(u) => return Err(self.not_static(&path[..=depth], &u)),
            };
        }
        Ok(slot)
    }

    /// The keys of the table at `path`, in [`Key`] order, whether or not its values are static; the empty path lists
    /// Kit's own (`Kit.<table>`), so a caller can visit every top-level table. Every key the table may hold is listed,
    /// including one a loop, branch or call may have changed (its value, maybe `nil` when Kit runs, is then
    /// [`KitError::NotStatic`]); a table they may have given keys kit can't name is [`KitError::NotStatic`].
    pub fn keys(&self, path: &[&str]) -> Result<Vec<Key>, KitError> {
        let t = match &self.slot(path)?.val {
            Val::Table(t) => *t,
            other => return Err(self.wrong(path, "table", other)),
        };
        let table = &self.heap.tables[t];
        if let Some(u) = &table.taint {
            return Err(self.not_static(path, u));
        }
        Ok(table.entries.keys().cloned().collect())
    }

    /// The static value at `path`, as a [`Value`] tree.
    pub fn value(&self, path: &[&str]) -> Result<Value, KitError> {
        if path.is_empty() {
            return Err(KitError::EmptyPath);
        }
        let slot = self.slot(path)?;
        self.convert(&slot.val, path, &mut Vec::new())
    }

    /// The number at `path`.
    pub fn number(&self, path: &[&str]) -> Result<f64, KitError> {
        match &self.slot(path)?.val {
            Val::Num(n) => Ok(*n),
            other => Err(self.wrong(path, "number", other)),
        }
    }

    /// The boolean at `path`.
    pub fn boolean(&self, path: &[&str]) -> Result<bool, KitError> {
        match &self.slot(path)?.val {
            Val::Bool(b) => Ok(*b),
            other => Err(self.wrong(path, "boolean", other)),
        }
    }

    /// The string at `path`.
    pub fn str(&self, path: &[&str]) -> Result<&str, KitError> {
        match &self.slot(path)?.val {
            Val::Str(s) => Ok(s),
            other => Err(self.wrong(path, "string", other)),
        }
    }

    /// The table at `path`, every value in it static.
    pub fn table(&self, path: &[&str]) -> Result<Table, KitError> {
        match self.value(path)? {
            Value::Table(t) => Ok(t),
            other => Err(KitError::WrongType {
                path: self.path_text(path),
                expected: "table",
                found: other.type_name(),
            }),
        }
    }

    /// The list at `path`: a table whose keys are exactly 1 to n, its values in order.
    pub fn list(&self, path: &[&str]) -> Result<Vec<Value>, KitError> {
        let table = self.table(path)?;
        if !table.is_list() {
            return Err(KitError::WrongType {
                path: self.path_text(path),
                expected: "list",
                found: "table",
            });
        }
        Ok(table.list().into_iter().cloned().collect())
    }

    fn wrong(&self, path: &[&str], expected: &'static str, found: &Val) -> KitError {
        match found {
            Val::Unknown(u) => self.not_static(path, u),
            other => KitError::WrongType {
                path: self.path_text(path),
                expected,
                found: other.type_name(),
            },
        }
    }

    fn convert(&self, val: &Val, path: &[&str], stack: &mut Vec<TableId>) -> Result<Value, KitError> {
        let value = match val {
            Val::Bool(b) => Value::Bool(*b),
            Val::Num(n) => Value::Number(*n),
            Val::Str(s) => Value::Str(s.to_string()),
            Val::Color3(c) => Value::Color3(*c),
            Val::Vector3(v) => Value::Vector3(*v),
            Val::Enum(e) => Value::Enum(e.clone()),
            Val::Func(f) => {
                let at = self.heap.funcs.get(*f).map(|func| SpanKey {
                    file: func.file,
                    span: func.body.span,
                });
                Value::Function(at.map_or_else(
                    || Place {
                        file: String::new(),
                        line: 0,
                    },
                    |at| self.place(at),
                ))
            }
            Val::Table(t) => Value::Table(self.convert_table(*t, path, stack)?),
            Val::Unknown(u) => return Err(self.not_static(path, u)),
            Val::Nil => {
                return Err(KitError::NotFound {
                    path: self.path_text(path),
                });
            }
            other @ (Val::EnumType(_) | Val::Global(_)) => {
                return Err(KitError::WrongType {
                    path: self.path_text(path),
                    expected: "Kit value",
                    found: other.type_name(),
                });
            }
        };
        Ok(value)
    }

    fn convert_table(&self, t: TableId, path: &[&str], stack: &mut Vec<TableId>) -> Result<Table, KitError> {
        if stack.contains(&t) {
            return Err(KitError::Cycle {
                path: self.path_text(path),
            });
        }
        let table = &self.heap.tables[t];
        if let Some(u) = &table.taint {
            return Err(self.not_static(path, u));
        }
        stack.push(t);
        let mut out = Table::default();
        for (key, slot) in &table.entries {
            let segment = match key {
                Key::Index(i) => i.to_string(),
                Key::Name(n) => n.clone(),
            };
            let mut inner: Vec<&str> = path.to_vec();
            inner.push(&segment);
            out.entries.insert(key.clone(), self.convert(&slot.val, &inner, stack)?);
        }
        stack.pop();
        Ok(out)
    }

    /// The fingerprint of the source text that decides the value at `path`: the text of each span its value comes
    /// from (an entry's key and value, an assignment statement, a later compound assignment), of each entry it reads
    /// (`Kit.Finish.X = Kit.Palette.Y` includes `Y`'s), and for a table every entry in it, nested tables included;
    /// a loop or branch that may change it adds its own text. A one-segment path is a top-level block (`["Detail"]`,
    /// every statement that fills it), and the empty path all of Kit. The spans hash in file and offset order, each
    /// as its file's path and its text, so moving text to other lines keeps the fingerprint. A path through a value
    /// that isn't static (a field of a table a loop may change) is [`KitError::NotStatic`].
    pub fn fingerprint(&self, path: &[&str]) -> Result<Fingerprint, KitError> {
        let slot = self.slot(path)?;
        let mut spans: BTreeSet<SpanKey> = slot.sources.spans().iter().copied().collect();
        if let Val::Table(t) = slot.val {
            self.table_spans(t, &mut spans, &mut BTreeSet::new());
        }
        let mut builder = FingerprintBuilder::new(FINGERPRINT_DOMAIN).u64(path.len() as u64);
        for segment in path {
            builder = builder.str(segment);
        }
        builder = builder.u64(spans.len() as u64);
        for key in &spans {
            let file = &self.files.files[key.file];
            builder = builder
                .str(&file.path)
                .str(file.text.get(key.span.start..key.span.end).unwrap_or_default());
        }
        Ok(builder.finish())
    }

    /// Adds the spans of every entry of table `t` and the tables it holds.
    fn table_spans(&self, t: TableId, spans: &mut BTreeSet<SpanKey>, seen: &mut BTreeSet<TableId>) {
        if !seen.insert(t) {
            return;
        }
        let table = &self.heap.tables[t];
        if let Some(u) = &table.taint {
            spans.insert(u.at);
        }
        for slot in table.entries.values() {
            spans.extend(slot.sources.spans().iter().copied());
            if let Val::Table(inner) = slot.val {
                self.table_spans(inner, spans, seen);
            }
        }
    }
}
