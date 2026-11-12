//! docs/BUILDER.md "Heavy runs" item 3a on a small fixture: a quoted key in a build file that reads Kit's text names a
//! unique Kit key's sections only when its quoted parent chain (`.get("A").get("B")`, `["A"]["B"]`, or a parent
//! wrapped as `(x.get("A") or {})`) matches the tail of that key's Kit path; a key with no quoted parent, or a parent
//! the chain can't read (a variable key, another fallback value), keeps the link by the key alone. Each test is named
//! for the failure it catches.
//! Run: tools/rs/check.sh (cargo test -p whichsuites --test quoted_chain_test)
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::{BTreeMap, BTreeSet};

use whichsuites::buildread::BuildReads;
use whichsuites::patterns::Patterns;
use whichsuites::py::path::normpath;
use whichsuites::tree::{Source, Tree};

/// Kit with one `Columns`, under Food.Menu.Card, and no `Rig`.
const KIT_CARD: &str = "local Kit = {}
Kit.Food = {
\tMenu = {
\t\tCard = {
\t\t\tColumns = 2,
\t\t},
\t\tTargetSpacing = 4,
\t},
}
return Kit
";
/// Kit with one `Columns`, under a `Rig` in Food.Menu, and a second `Rig` elsewhere so `Rig` alone names no key.
const KIT_RIG: &str = "local Kit = {}
Kit.Food = {
\tMenu = {
\t\tRig = {
\t\t\tColumns = 2,
\t\t},
\t\tTargetSpacing = 4,
\t},
}
Kit.Stage = {
\tShow = {
\t\tRig = {
\t\t\tWidth = 1,
\t\t},
\t},
}
return Kit
";
/// The build file's path: a Seoul generator.
const GENERATOR: &str = "studio/context/seoul_below.py";
/// The section the unique `Columns` sits in, in both Kits.
const SECTION: &str = "Food.Menu";
/// The generator's opening: it reads Kit's text, so a unique quoted key links.
const READS_KIT: &str = "KIT = kit_text()\nprod = load()\n";
/// Reads of `Columns` under a quoted `Rig`, one per shape.
const UNDER_RIG: [&str; 3] = [
    "cols = (prod.get(\"Rig\") or {}).get(\"Columns\") or []\n",
    "cols = prod.get(\"Rig\").get(\"Columns\")\n",
    "cols = prod[\"Rig\"][\"Columns\"]\n",
];

/// The fixture's files in memory, paths unchanged.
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

/// What in a build of one generator with `body` (after READS_KIT) reads SECTION of `kit`.
fn reader(kit: &str, body: &str) -> Option<String> {
    let p = Patterns::new().unwrap();
    let memory = Memory(BTreeMap::from([(GENERATOR.to_owned(), format!("{READS_KIT}{body}"))]));
    let paths = vec![GENERATOR.to_owned()];
    let tree = Tree::new(&memory, &paths);
    let files: BTreeSet<String> = paths.into_iter().collect();
    BuildReads::scan(&tree, &p, &files, kit).unwrap().reader_of(SECTION)
}

#[test]
fn a_key_under_a_quoted_parent_the_kit_path_lacks_is_not_linked() {
    for body in UNDER_RIG {
        assert_eq!(
            reader(KIT_CARD, body),
            None,
            "Rig's Columns linked to Kit's only Columns, under Food.Menu.Card: {body}"
        );
    }
}

#[test]
fn a_key_under_a_quoted_parent_the_kit_path_ends_with_is_linked() {
    for body in UNDER_RIG {
        assert!(
            reader(KIT_RIG, body).is_some_and(|by| by.ends_with(&format!("Kit.{SECTION} in {GENERATOR}"))),
            "Kit's Food.Menu.Rig.Columns not linked from {body}"
        );
    }
}

#[test]
fn a_key_with_no_quoted_parent_or_an_unread_one_keeps_the_link_by_key() {
    for body in [
        "cols = \"Columns\"\n",
        "cols = rows.get(\"Columns\")\n",
        "cols = prod[\"Rig\"][k][\"Columns\"]\n",
        "cols = (prod.get(\"Rig\") or DEFAULT).get(\"Columns\")\n",
        "cols = (other or prod.get(\"Rig\") or {}).get(\"Columns\")\n",
        "cols = prod.get(\"Rig\", {}).get(\"Columns\")\n",
        "cols = pick(\"Rig\")[\"Columns\"]\n",
    ] {
        assert!(
            reader(KIT_CARD, body).is_some_and(|by| by.ends_with(&format!("Kit.{SECTION} in {GENERATOR}"))),
            "a Columns with no readable quoted parent lost its link by key: {body}"
        );
    }
}
