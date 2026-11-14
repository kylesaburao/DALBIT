//! A page tree resolved into one value: each `require` replaced by its module's resolved value, each local by its
//! value, each paging join by its slices' rows in page order, and each rebasing join's call by its value
//! ([`crate::rejoin`]). [`read_tree`] reads an entry file and the modules it
//! requires from its folder; [`resolve`] takes any loader.

use std::collections::BTreeMap;
use std::path::Path;

use crate::error::{Error, ResolveProblem, Result};
use crate::page::Page;
use crate::parse::parse_page;
use crate::rejoin::{self, PAGES_LOCAL, REBASE_LOCAL, Spec};
use crate::value::{Expr, Row, Slice, Value};

/// A require path's start (`seoul_plan_luau.REQUIRE_PREFIX`): a module beside the requiring one.
pub const REQUIRE_PREFIX: &str = "./";
/// A page file's extension (`seoul_plan_luau.MODULE_EXT`).
pub const MODULE_EXT: &str = "luau";

/// Reads and parses one page file.
pub fn read_page_file(path: &Path) -> Result<Page> {
    let text = std::fs::read_to_string(path).map_err(|source| Error::Io {
        path: path.to_owned(),
        source,
    })?;
    parse_page(&text).map_err(|e| Error::InModule {
        module: path.display().to_string(),
        source: Box::new(e),
    })
}

/// The module name a require path names: `./<Name>` with a bare name.
pub fn require_name(path: &str) -> Option<&str> {
    let name = path.strip_prefix(REQUIRE_PREFIX)?;
    (!name.is_empty() && name.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'_')).then_some(name)
}

/// The entry file's page tree as one value, its requires read from the entry's folder (`./Name` is
/// `<folder>/Name.luau`).
pub fn read_tree(entry: &Path) -> Result<Value> {
    let folder = entry.parent().unwrap_or(Path::new(""));
    let name = entry
        .file_stem()
        .map(|s| s.to_string_lossy().into_owned())
        .unwrap_or_default();
    let page = read_page_file(entry)?;
    let mut load = |path: &str| -> Result<Page> {
        let module = require_name(path).ok_or_else(|| Error::Resolve {
            module: path.to_owned(),
            problem: ResolveProblem::RequirePath(path.to_owned()),
        })?;
        read_page_file(&folder.join(module).with_extension(MODULE_EXT))
    };
    resolve(page, &name, &mut load)
}

/// `page` (the module `name`) resolved, loading each required module through `load` by its require path.
pub fn resolve(page: Page, name: &str, load: &mut dyn FnMut(&str) -> Result<Page>) -> Result<Value> {
    Resolver {
        load,
        stack: vec![name.to_owned()],
    }
    .page(page, name)
}

/// The resolver: the loader and the modules being resolved (to find a cycle).
struct Resolver<'l> {
    /// The loader.
    load: &'l mut dyn FnMut(&str) -> Result<Page>,
    /// The modules being resolved, outermost first.
    stack: Vec<String>,
}

impl Resolver<'_> {
    /// A page's returned value, resolved.
    fn page(&mut self, page: Page, name: &str) -> Result<Value> {
        let mut env: BTreeMap<String, Value> = BTreeMap::new();
        for r in page.requires {
            let value = self.require(&r.path)?;
            env.insert(r.local, value);
        }
        for t in page.typed {
            let mut value = t.value;
            self.value(&mut value, &mut env, name)?;
            env.insert(t.local, value);
        }
        let mut ret = page.ret;
        self.value(&mut ret, &mut env, name)?;
        Ok(ret)
    }

    /// A required module's resolved value.
    fn require(&mut self, path: &str) -> Result<Value> {
        if self.stack.iter().any(|p| p == path) {
            let module = self.stack.last().cloned().unwrap_or_default();
            return Err(Error::Resolve {
                module,
                problem: ResolveProblem::Cycle(path.to_owned()),
            });
        }
        let page = (self.load)(path).map_err(|e| in_module(path, e))?;
        self.stack.push(path.to_owned());
        let value = self.page(page, path).map_err(|e| in_module(path, e));
        self.stack.pop();
        value
    }

    /// Resolves the expressions in `v`, in place.
    fn value(&mut self, v: &mut Value, env: &mut BTreeMap<String, Value>, name: &str) -> Result<()> {
        match v {
            Value::Expr(e) => {
                *v = match e {
                    Expr::Local(local) => env.get(local.as_str()).cloned().ok_or_else(|| Error::Resolve {
                        module: name.to_owned(),
                        problem: ResolveProblem::UnknownLocal(local.clone()),
                    })?,
                    Expr::Require(path) => self.require(&path.clone())?,
                    Expr::Join(slices) => join(slices, env, name)?,
                    Expr::Rejoin(key) => {
                        let (pages, spec) = rejoined(env, name)?;
                        Value::Rows(rejoin::rejoin(pages, &spec, key)?)
                    }
                    Expr::JoinStrings => Value::List(rejoin::join_strings(local(env, PAGES_LOCAL, name)?)?),
                    Expr::Anchor(a) => {
                        let (pages, spec) = rejoined(env, name)?;
                        Value::Number(rejoin::anchor(pages, &spec, a)?)
                    }
                };
            }
            Value::List(items) => {
                for item in items {
                    self.value(item, env, name)?;
                }
            }
            Value::Map(m) => {
                for (_, item) in m.iter_mut() {
                    self.value(item, env, name)?;
                }
            }
            _ => {}
        }
        Ok(())
    }
}

/// A local of the page, resolved.
fn local<'e>(env: &'e BTreeMap<String, Value>, local: &str, name: &str) -> Result<&'e Value> {
    env.get(local).ok_or_else(|| Error::Resolve {
        module: name.to_owned(),
        problem: ResolveProblem::UnknownLocal(local.to_owned()),
    })
}

/// The rebasing join's resolved locals: the pages and the spec.
fn rejoined<'e>(env: &'e BTreeMap<String, Value>, name: &str) -> Result<(&'e Value, Spec)> {
    Ok((
        local(env, PAGES_LOCAL, name)?,
        Spec::from_value(local(env, REBASE_LOCAL, name)?)?,
    ))
}

/// `e` with the module it happened in.
fn in_module(path: &str, e: Error) -> Error {
    match e {
        Error::InModule { .. } => e,
        e => Error::InModule {
            module: path.to_owned(),
            source: Box::new(e),
        },
    }
}

/// The paging join: each slice's list taken from its page (once) and joined in order; rows when every slice is rows.
fn join(slices: &[Slice], env: &mut BTreeMap<String, Value>, name: &str) -> Result<Value> {
    let mut parts: Vec<Value> = Vec::with_capacity(slices.len());
    for s in slices {
        let problem = || ResolveProblem::Slice {
            local: s.local.clone(),
            key: s.key.clone(),
        };
        let err = |problem| Error::Resolve {
            module: name.to_owned(),
            problem,
        };
        let page = match env.get_mut(&s.local) {
            Some(Value::Map(m)) => m,
            Some(_) => return Err(err(problem())),
            None => return Err(err(ResolveProblem::UnknownLocal(s.local.clone()))),
        };
        let slot = page.get_mut(&s.key).ok_or_else(|| err(problem()))?;
        let taken = std::mem::replace(slot, Value::Nil);
        match taken {
            Value::Nil => {
                return Err(err(ResolveProblem::SliceTaken {
                    local: s.local.clone(),
                    key: s.key.clone(),
                }));
            }
            Value::List(_) | Value::Rows(_) => parts.push(taken),
            _ if taken.is_empty_table() => parts.push(taken),
            _ => return Err(err(problem())),
        }
    }
    if parts.iter().all(|p| matches!(p, Value::Rows(_)) || p.is_empty_table()) {
        let rows: Vec<Row> = parts
            .into_iter()
            .flat_map(|p| match p {
                Value::Rows(r) => r,
                _ => Vec::new(),
            })
            .collect();
        return Ok(Value::Rows(rows));
    }
    let mut items = Vec::new();
    for p in parts {
        match p {
            Value::Rows(r) => items.extend(
                r.into_iter()
                    .map(|row| Value::List(row.into_iter().map(Value::Number).collect())),
            ),
            Value::List(v) => items.extend(v),
            _ => {}
        }
    }
    Ok(Value::List(items))
}
