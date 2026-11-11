//! The require graph: one node per file path luau-lsp could read for a target (the targets, every file their
//! requires can reach, transitively, and every candidate path a string require could name, present or not), each
//! with its content's fingerprint. A target's closure is every node reachable from it.

use std::collections::{BTreeMap, BTreeSet, VecDeque};
use std::fs;
use std::path::{Path, PathBuf};

use cache::Fingerprint;

use super::requires::{Reach, all_names, requires};
use super::sourcemap::Sourcemap;
use crate::analyze::normalize;
use crate::lex::tokens;

/// The extensions of the files whose requires are read.
const LUAU_EXTENSIONS: [&str; 2] = ["luau", "lua"];
/// The suffixes a string require's path is tried with (Luau's module resolution: the file, then a folder's init).
const REQUIRE_SUFFIXES: [&str; 5] = ["", ".luau", ".lua", "/init.luau", "/init.lua"];
/// The alias that names the requiring module's own folder.
const SELF_ALIAS: &str = "@self";
/// Starts an alias.
const ALIAS: char = '@';
/// The display name of the node that stands for every sourcemap file (an alias the gate can't read reaches it).
pub const ALL_FILES: &str = "<every sourcemap file>";

/// A node's content.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Content {
    /// A readable file's sha256.
    File(Fingerprint),
    /// No file there (a missing path, a folder, an unreadable file).
    Absent,
}

/// A node.
#[derive(Debug, Clone)]
struct Node {
    path: PathBuf,
    display: String,
    content: Content,
    edges: BTreeSet<usize>,
}

/// The graph.
#[derive(Debug, Default)]
pub struct Graph {
    nodes: Vec<Node>,
    index: BTreeMap<PathBuf, usize>,
}

impl Graph {
    /// The graph from `targets` (absolute paths) through `sourcemap`; paths under `repo` display relative to it.
    pub fn build(repo: &Path, sourcemap: &Sourcemap, targets: &[PathBuf]) -> Self {
        let mut graph = Self::default();
        let mut queue: VecDeque<usize> = targets.iter().map(|t| graph.node(repo, t)).collect();
        let mut done = BTreeSet::new();
        let all = graph.node(repo, Path::new(ALL_FILES));
        while let Some(id) = queue.pop_front() {
            if !done.insert(id) {
                continue;
            }
            let reached = if id == all {
                sourcemap.files.clone()
            } else {
                graph.reach(sourcemap, id)
            };
            for path in reached {
                let to = if path.as_os_str() == ALL_FILES {
                    all
                } else {
                    graph.node(repo, &path)
                };
                graph.nodes[id].edges.insert(to);
                queue.push_back(to);
            }
        }
        graph
    }

    /// The node for `path`, made (with its content read) on first use.
    fn node(&mut self, repo: &Path, path: &Path) -> usize {
        if let Some(&id) = self.index.get(path) {
            return id;
        }
        let content = match fs::metadata(path) {
            Ok(meta) if meta.is_file() => {
                fs::read(path).map_or(Content::Absent, |b| Content::File(Fingerprint::of_bytes(&b)))
            }
            _ => Content::Absent,
        };
        let display = path
            .strip_prefix(repo)
            .map_or_else(|_| path.display().to_string(), |p| p.display().to_string());
        self.nodes.push(Node {
            path: path.to_owned(),
            display,
            content,
            edges: BTreeSet::new(),
        });
        self.index.insert(path.to_owned(), self.nodes.len() - 1);
        self.nodes.len() - 1
    }

    /// The paths a node's file can make luau-lsp read: its link's target, and what its requires reach.
    fn reach(&self, sourcemap: &Sourcemap, id: usize) -> BTreeSet<PathBuf> {
        let node = &self.nodes[id];
        let mut out = BTreeSet::new();
        if fs::symlink_metadata(&node.path).is_ok_and(|m| m.file_type().is_symlink())
            && let Ok(real) = fs::canonicalize(&node.path)
        {
            out.insert(real);
        }
        let is_luau = node
            .path
            .extension()
            .is_some_and(|e| LUAU_EXTENSIONS.iter().any(|x| e == *x));
        let Ok(source) = fs::read(&node.path) else { return out };
        if !is_luau {
            return out;
        }
        let toks = tokens(&String::from_utf8_lossy(&source));
        let named = |out: &mut BTreeSet<PathBuf>, name: &str| {
            out.extend(sourcemap.by_name.get(name).into_iter().flatten().cloned());
        };
        for reach in requires(&toks) {
            match reach {
                Reach::Named(name) => named(&mut out, &name),
                Reach::Path(path) => self.string_require(sourcemap, &node.path, &path, &mut out),
                Reach::Ancestors | Reach::Wide => {
                    if reach == Reach::Ancestors {
                        out.extend(sourcemap.lineage.get(&node.path).into_iter().flatten().cloned());
                        out.insert(node.path.clone());
                    }
                    for name in all_names(&toks) {
                        named(&mut out, &name);
                    }
                }
            }
        }
        out
    }

    /// The candidates a string require names: the path from the file's folder and its parent's (an `init` file's
    /// `./` is its folder's sibling), each as a file or a folder's init, and any module named like its last part.
    fn string_require(&self, sourcemap: &Sourcemap, file: &Path, path: &str, out: &mut BTreeSet<PathBuf>) {
        let dir = file.parent().unwrap_or(Path::new("/"));
        let parent = dir.parent().unwrap_or(dir);
        let (rest, bases): (&str, Vec<PathBuf>) = if let Some(rest) = path.strip_prefix(SELF_ALIAS) {
            (
                rest.trim_start_matches('/'),
                vec![dir.to_owned(), parent.to_owned(), file.with_extension("")],
            )
        } else if path.starts_with(ALIAS) {
            out.insert(PathBuf::from(ALL_FILES));
            return;
        } else {
            (path, vec![dir.to_owned(), parent.to_owned()])
        };
        for base in bases {
            let joined = normalize(&base.join(rest));
            for suffix in REQUIRE_SUFFIXES {
                let mut candidate = joined.clone().into_os_string();
                candidate.push(suffix);
                out.insert(PathBuf::from(candidate));
            }
        }
        let last = rest.rsplit('/').next().unwrap_or(rest);
        let stem = last
            .strip_suffix(".luau")
            .or_else(|| last.strip_suffix(".lua"))
            .unwrap_or(last);
        out.extend(sourcemap.by_name.get(stem).into_iter().flatten().cloned());
    }

    /// The node of a path, when the graph has one.
    pub fn id(&self, path: &Path) -> Option<usize> {
        self.index.get(path).copied()
    }

    /// Every node reachable from `id` (itself included), as `(display, content)`, sorted by display.
    pub fn closure(&self, id: usize) -> Vec<(&str, Content)> {
        let mut seen = vec![false; self.nodes.len()];
        let mut stack = vec![id];
        seen[id] = true;
        while let Some(n) = stack.pop() {
            for &to in &self.nodes[n].edges {
                if !seen[to] {
                    seen[to] = true;
                    stack.push(to);
                }
            }
        }
        let mut out: Vec<(&str, Content)> = self
            .nodes
            .iter()
            .zip(seen)
            .filter(|(_, s)| *s)
            .map(|(n, _)| (n.display.as_str(), n.content))
            .collect();
        out.sort_by(|a, b| a.0.cmp(b.0));
        out
    }

    /// Every real path in the graph (the pseudo node for every sourcemap file left out).
    pub fn paths(&self) -> impl Iterator<Item = &Path> {
        self.nodes
            .iter()
            .map(|n| n.path.as_path())
            .filter(|p| p.as_os_str() != ALL_FILES)
    }
}
