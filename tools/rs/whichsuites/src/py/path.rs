//! CPython 3.9's `posixpath` on strings: `normpath`, `join`, `dirname`, `basename`, `splitext`, `relpath` and the
//! non-strict `realpath`, whose file-system questions (is it a link, where does it point) are passed in, so the logic
//! stays pure. Each function returns what its Python namesake returns for the same string.

/// The path separator (`posixpath.sep`).
pub const SEP: char = '/';
/// `posixpath.curdir`.
pub const CURDIR: &str = ".";
/// `posixpath.pardir`.
pub const PARDIR: &str = "..";
/// The extension separator (`posixpath.extsep`).
const EXTSEP: char = '.';
/// Leading slashes POSIX keeps as they are: exactly two (`//x`), where three or more fold to one.
const KEPT_DOUBLE_SLASH: &str = "//";
/// Leading slashes that fold to one.
const TRIPLE_SLASH: &str = "///";
/// Symlinks followed per `realpath` before it gives the joined path back unresolved, as 3.9 does on a loop.
const LINK_HOPS_MAX: usize = 40;

/// `os.path.normpath`.
pub fn normpath(path: &str) -> String {
    if path.is_empty() {
        return CURDIR.to_owned();
    }
    let initial = if path.starts_with(KEPT_DOUBLE_SLASH) && !path.starts_with(TRIPLE_SLASH) {
        2
    } else {
        usize::from(path.starts_with(SEP))
    };
    let mut comps: Vec<&str> = Vec::new();
    for comp in path.split(SEP) {
        if comp.is_empty() || comp == CURDIR {
            continue;
        }
        if comp != PARDIR || (initial == 0 && comps.is_empty()) || comps.last() == Some(&PARDIR) {
            comps.push(comp);
        } else if !comps.is_empty() {
            comps.pop();
        }
    }
    let out = SEP.to_string().repeat(initial) + &comps.join("/");
    if out.is_empty() { CURDIR.to_owned() } else { out }
}

/// `os.path.join(a, b)`.
pub fn join(a: &str, b: &str) -> String {
    if b.starts_with(SEP) {
        b.to_owned()
    } else if a.is_empty() || a.ends_with(SEP) {
        format!("{a}{b}")
    } else {
        format!("{a}{SEP}{b}")
    }
}

/// `os.path.split(path)`: (head, tail).
pub fn split(path: &str) -> (String, String) {
    let at = path.rfind(SEP).map_or(0, |i| i + 1);
    let (head, tail) = path.split_at(at);
    let head = if !head.is_empty() && head.chars().any(|c| c != SEP) {
        head.trim_end_matches(SEP)
    } else {
        head
    };
    (head.to_owned(), tail.to_owned())
}

/// `os.path.dirname`.
pub fn dirname(path: &str) -> String {
    split(path).0
}

/// `os.path.basename`.
pub fn basename(path: &str) -> &str {
    path.rfind(SEP).map_or(path, |i| &path[i + 1..])
}

/// `os.path.splitext`: (root, extension), the extension empty or starting with its dot.
pub fn splitext(path: &str) -> (&str, &str) {
    let sep = path.rfind(SEP);
    let Some(dot) = path.rfind(EXTSEP) else {
        return (path, "");
    };
    let name_start = sep.map_or(0, |i| i + 1);
    if sep.is_some_and(|s| dot < s) {
        return (path, "");
    }
    if path[name_start..dot].chars().any(|c| c != EXTSEP) {
        (&path[..dot], &path[dot..])
    } else {
        (path, "")
    }
}

/// `os.path.relpath(path, start)` for two absolute paths.
pub fn relpath(path: &str, start: &str) -> String {
    let start_list: Vec<&str> = start.split(SEP).filter(|s| !s.is_empty()).collect();
    let path_list: Vec<&str> = path.split(SEP).filter(|s| !s.is_empty()).collect();
    let common = start_list.iter().zip(&path_list).take_while(|(a, b)| a == b).count();
    let mut rel: Vec<&str> = vec![PARDIR; start_list.len() - common];
    rel.extend(&path_list[common..]);
    if rel.is_empty() {
        CURDIR.to_owned()
    } else {
        rel.join("/")
    }
}

/// The file-system questions `realpath` asks.
pub trait Links {
    /// Whether `path` is a symlink (`os.path.islink`: false when it doesn't exist).
    fn is_link(&self, path: &str) -> bool;
    /// The link's target text (`os.readlink`), or None when it can't be read.
    fn read_link(&self, path: &str) -> Option<String>;
}

/// `os.path.realpath` (3.9, non-strict) of an absolute path: links resolved as far as they exist, the rest joined.
pub fn realpath(path: &str, links: &dyn Links) -> String {
    let mut seen: Vec<(String, Option<String>)> = Vec::new();
    let (resolved, _) = join_real(String::new(), path, links, &mut seen, 0);
    normpath(&resolved)
}

/// `posixpath._joinrealpath`: (path, ok).
fn join_real(
    mut path: String,
    rest: &str,
    links: &dyn Links,
    seen: &mut Vec<(String, Option<String>)>,
    hops: usize,
) -> (String, bool) {
    let mut rest = rest;
    if rest.starts_with(SEP) {
        rest = &rest[1..];
        path = SEP.to_string();
    }
    while !rest.is_empty() {
        let (name, tail) = rest.split_once(SEP).unwrap_or((rest, ""));
        rest = tail;
        if name.is_empty() || name == CURDIR {
            continue;
        }
        if name == PARDIR {
            if path.is_empty() {
                path = PARDIR.to_owned();
            } else {
                let (head, last) = split(&path);
                path = if last == PARDIR {
                    join(&join(&head, PARDIR), PARDIR)
                } else {
                    head
                };
            }
            continue;
        }
        let newpath = join(&path, name);
        if !links.is_link(&newpath) {
            path = newpath;
            continue;
        }
        if let Some((_, known)) = seen.iter().find(|(p, _)| *p == newpath) {
            match known {
                Some(done) => {
                    path = done.clone();
                    continue;
                }
                None => return (join(&newpath, rest), false),
            }
        }
        let Some(target) = links.read_link(&newpath).filter(|_| hops < LINK_HOPS_MAX) else {
            return (join(&newpath, rest), false);
        };
        seen.push((newpath.clone(), None));
        let (inner, ok) = join_real(path, &target, links, seen, hops + 1);
        if !ok {
            return (join(&inner, rest), false);
        }
        if let Some(entry) = seen.iter_mut().find(|(p, _)| *p == newpath) {
            entry.1 = Some(inner.clone());
        }
        path = inner;
    }
    (path, true)
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Values from CPython 3.9's posixpath.
    #[test]
    fn matches_python() {
        assert_eq!(normpath(""), ".");
        assert_eq!(normpath("a/./b/../c//"), "a/c");
        assert_eq!(normpath("../a/.."), "..");
        assert_eq!(normpath("//a"), "//a");
        assert_eq!(normpath("///a/../.."), "/");
        assert_eq!(join("", "x"), "x");
        assert_eq!(join("a/", "x"), "a/x");
        assert_eq!(join("a", "/x"), "/x");
        assert_eq!(dirname("a/b//c"), "a/b");
        assert_eq!(dirname("/a"), "/");
        assert_eq!(dirname("x"), "");
        assert_eq!(splitext("a/.hidden"), ("a/.hidden", ""));
        assert_eq!(splitext("a/b.c.d"), ("a/b.c", ".d"));
        assert_eq!(splitext(".json"), (".json", ""));
        assert_eq!(splitext("a.b/c"), ("a.b/c", ""));
        assert_eq!(splitext("..x"), ("..x", ""));
        assert_eq!(relpath("/r/a/b", "/r"), "a/b");
        assert_eq!(relpath("/x/y", "/r/s"), "../../x/y");
        assert_eq!(relpath("/r", "/r"), ".");
    }

    struct OneLink;
    impl Links for OneLink {
        fn is_link(&self, path: &str) -> bool {
            path == "/r/link"
        }
        fn read_link(&self, _path: &str) -> Option<String> {
            Some("real/dir".to_owned())
        }
    }

    #[test]
    fn realpath_follows_relative_links_and_joins_missing_parts() {
        assert_eq!(realpath("/r/link/missing/../f", &OneLink), "/r/real/dir/f");
        assert_eq!(realpath("/r/plain/f", &OneLink), "/r/plain/f");
    }
}
