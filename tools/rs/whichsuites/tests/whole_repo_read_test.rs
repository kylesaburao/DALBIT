//! A suite that sets `READS=repo` in its own code reads the whole repo: a change to any file, under studio, docs, plans
//! or tools or beside them (`.claude/`, a top-level file), selects it. A suite without the line is picked only by the
//! paths it names, and the line in a comment counts for nothing. On a fixture tree.
//! Run: tools/rs/check.sh (cargo test -p whichsuites --test whole_repo_read_test)
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;

use whichsuites::analyze::{Tier, analyze};
use whichsuites::patterns::Patterns;
use whichsuites::py::path::normpath;
use whichsuites::tree::{Source, Tree};

const WHOLE: &str = "gates/tests/whole.sh";
const NAMED: &str = "gates/tests/named.sh";
const COMMENTED: &str = "gates/tests/commented.sh";
const WHOLE_SCRIPT: &str = "studio/gates/tests/whole.sh";
const NAMED_SCRIPT: &str = "studio/gates/tests/named.sh";
const COMMENTED_SCRIPT: &str = "studio/gates/tests/commented.sh";
/// Files no suite names, in places an sh script's paths never reach.
const OUTSIDE: [&str; 4] = [
    ".claude/agents/builder.md",
    "CLAUDE.md",
    "docs/notes/a.md",
    "studio/other/b.luau",
];

struct Memory(BTreeMap<String, String>);

impl Source for Memory {
    fn text(&self, path: &str) -> String {
        self.0.get(path).cloned().unwrap_or_default()
    }

    fn bytes(&self, path: &str) -> std::io::Result<Vec<u8>> {
        self.0
            .get(path)
            .map(|t| t.as_bytes().to_vec())
            .ok_or_else(|| std::io::Error::from_raw_os_error(2))
    }

    fn real(&self, path: &str) -> String {
        normpath(path)
    }
}

fn picks(changed: &str) -> BTreeMap<String, Tier> {
    let mut files: BTreeMap<String, String> = OUTSIDE.iter().map(|p| ((*p).to_owned(), String::new())).collect();
    files.insert(WHOLE_SCRIPT.to_owned(), "#!/bin/sh\nREADS=repo\ntrue\n".to_owned());
    files.insert(NAMED_SCRIPT.to_owned(), "#!/bin/sh\ncat docs/notes/a.md\n".to_owned());
    files.insert(
        COMMENTED_SCRIPT.to_owned(),
        "#!/bin/sh\n# READS=repo\ntrue\n".to_owned(),
    );
    let paths: Vec<String> = files.keys().cloned().collect();
    let source = Memory(files);
    let tree = Tree::new(&source, &paths);
    let suites: Vec<(String, String)> = [
        (WHOLE, WHOLE_SCRIPT),
        (NAMED, NAMED_SCRIPT),
        (COMMENTED, COMMENTED_SCRIPT),
    ]
    .iter()
    .map(|(name, script)| ((*name).to_owned(), format!("sh {script}")))
    .collect();
    analyze(&tree, &Patterns::new().unwrap(), &suites, &[changed.to_owned()], None)
        .picks
        .iter()
        .map(|p| (p.name.clone(), p.tier))
        .collect()
}

#[test]
fn any_changed_file_selects_a_whole_repo_suite() {
    for changed in OUTSIDE {
        assert!(picks(changed).contains_key(WHOLE), "{changed} should select {WHOLE}");
    }
}

#[test]
fn a_suite_without_the_line_is_picked_only_by_what_it_names() {
    for changed in [".claude/agents/builder.md", "CLAUDE.md", "studio/other/b.luau"] {
        let picked = picks(changed);
        assert!(!picked.contains_key(NAMED), "{changed} selected {NAMED}");
        assert!(!picked.contains_key(COMMENTED), "{changed} selected {COMMENTED}");
    }
    assert!(
        picks("docs/notes/a.md").contains_key(NAMED),
        "a path it names still selects it"
    );
}
