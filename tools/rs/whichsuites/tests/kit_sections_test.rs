//! docs/BUILDER.md "Heavy runs" item 3a on a small fixture tree: a Kit value change in a section nothing in the build
//! reads runs its readers and prepared_freshness without the wide set or the Seoul suites; a build-read section (read
//! directly, or computed into one the build reads) and an unattributable hunk keep everything. A deleted key keeps the
//! readers of its section's block or its own name and every reader Kit's names can't clear, Seoul ones too, and leaves
//! out the rest, while a value change in the same lines keeps the value rule's picks. A block the Seoul rows index by a
//! row's value (ROW_KEYED_READS) is build-read only at the keys it names and the names a row can hold; a block iterated
//! stays whole; a quoted block name on another object in a generator names no block. Each test is named for the
//! failure it catches.
//! Run: tools/rs/check.sh (cargo test -p whichsuites --test kit_sections_test)
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::{BTreeMap, BTreeSet};

use whichsuites::analyze::{Analysis, Tier, analyze};
use whichsuites::consts::{KIT_ENTRY, NUMERICS_MANIFEST, SEOUL_SUITES_PREFIX, SHOW_KIT_READER};
use whichsuites::kitmap::{self, KitChange};
use whichsuites::kitrule::KitRule;
use whichsuites::patterns::Patterns;
use whichsuites::py::path::normpath;
use whichsuites::report::report_lines;
use whichsuites::tree::{Source, Tree};

const KIT: &str = "-- the fixture's Kit
local Kit = {}
local BASE = 5

Kit.Sky = {}
Kit.Sky.Keys = {
\tBlue = {
\t\tClockTime = 18.45,
\t\tHaze = {
\t\t\tDensity = 0.3,
\t\t},
\t},
\tNoon = {
\t\tClockTime = 12,
\t},
}
do
\tlocal K = Kit.Sky.Keys
\tK.Dawn = {
\t\tClockTime = 6,
\t\tHaze = {
\t\t\tDensity = 0.4,
\t\t},
\t}
end
do
\tlocal A = Kit.Sky
\tlocal street = A.Keys.Blue.ClockTime
\tA.Lamps = {
\t\ton = street,
\t}
end
Kit.Shape = {
\tWidth = BASE,
}
Kit.Display = {
\tLabelFont = \"Gotham\",
\tLabelFontWeight = \"Bold\",
}

function Kit.helper(x)
\treturn x
end

return Kit
";
const BUNDLE: &str = "python3 studio/gates/luau_bundle.py ";
const READS_SKY: &str = "studio/sky/tests/reads_sky.luau";
const SEOUL_SKY: &str = "studio/context/tests/seoul_sky.luau";
const NAMES_NOTHING: &str = "studio/a/tests/names_nothing.luau";
const READS_SHAPE: &str = "studio/shape/tests/reads_shape.luau";
const FRESHNESS: &str = "studio/club/tests/prepared_freshness.sh";
/// The numerics manifest: the show compiler reads Kit.Sky, not Kit.Shape.
const SHOW_MANIFEST: &str = "{\"dependencies\": {}, \"kitReads\": {\"Kit\": \"d\", \"Kit.Sky.Keys\": \"d\"}}\n";
/// A constructor that reads the lamps, which Kit computes from Blue's ClockTime.
const LAMP: &str = "studio/build/Build/Lamp.luau";
/// The row-keyed reads' files (ROW_KEYED_READS), a page of row data (ROW_DATA_PREFIX) and a generator.
const ROWS: &str = "studio/context/SeoulRows.luau";
const ROWS_READ: &str = "studio/context/SeoulRowsRead.luau";
const PAGE: &str = "studio/context/SeoulPlanSite.luau";
const GENERATOR: &str = "studio/context/seoul_signs.py";
/// SeoulRows' setFont: Kit.Display through a local, at LabelFontWeight and by the row's font.
const SET_FONT: &str = "local function setFont(kit, label, font)
\tlocal Disp = kit.Kit.Display
\tlocal family = ((Disp :: unknown) :: { [string]: unknown })[font]
\tif type(family) == \"string\" then
\t\tlabel.FontFace = Font.new(family, Enum.FontWeight:FromName(Disp.LabelFontWeight))
\telse
\t\tfail(`font {font}: not a Kit.Display family at {Disp.LabelFontWeight}`)
\tend
end
";
/// The same file iterating the block.
const ITERATES: &str = "local function fonts(kit)
\tlocal Disp = kit.Kit.Display
\tfor name, value in Disp do
\t\tprint(name, value)
\tend
end
";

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

fn seoul_name() -> String {
    format!("{SEOUL_SUITES_PREFIX}sky.luau")
}

fn files(extra: &[(&str, &str)]) -> Memory {
    let mut f: BTreeMap<String, String> = [
        (KIT_ENTRY, KIT),
        ("studio/build/Plan.luau", "return {}\n"),
        ("studio/gates/luau_bundle.py", "# the fixture's runner\n"),
        (READS_SKY, "local Kit = ...\nprint(Kit.Sky.Keys.Blue)\n"),
        (SEOUL_SKY, "local Kit = ...\nprint(Kit.Sky.Keys)\n"),
        (NAMES_NOTHING, "local Kit = ...\nprint(Kit)\n"),
        (READS_SHAPE, "local Kit = ...\nprint(Kit.Shape.Width)\n"),
        (FRESHNESS, "print('checks the numerics')\n"),
        (LAMP, "local Kit = ...\nprint(Kit.Sky.Lamps.on)\n"),
        (NUMERICS_MANIFEST, SHOW_MANIFEST),
    ]
    .into_iter()
    .chain(extra.iter().copied())
    .map(|(k, v)| (k.to_owned(), v.to_owned()))
    .collect();
    f.retain(|_, v| !v.is_empty());
    Memory(f)
}

fn suites() -> Vec<(String, String)> {
    let mut out: Vec<(String, String)> = [
        ("sky/tests/reads_sky.luau", READS_SKY),
        (seoul_name().as_str(), SEOUL_SKY),
        ("a/tests/names_nothing.luau", NAMES_NOTHING),
        ("shape/tests/reads_shape.luau", READS_SHAPE),
    ]
    .into_iter()
    .map(|(name, path)| (name.to_owned(), format!("{BUNDLE}{path} kit")))
    .collect();
    out.push((SHOW_KIT_READER.to_owned(), format!("python3 {FRESHNESS} kit")));
    out
}

/// The fixture Kit's 1-based line holding `needle`.
fn line_of(text: &str, needle: &str) -> usize {
    text.split('\n').position(|l| l.contains(needle)).unwrap() + 1
}

/// The change of the lines holding `needles`, the same on both sides (a value edited in place).
fn edit(p: &Patterns, needles: &[&str]) -> KitChange {
    let ranges: Vec<(usize, usize)> = needles.iter().map(|n| (line_of(KIT, n), 1)).collect();
    kitmap::file_change(p, KIT, KIT, &ranges, &ranges)
}

fn run(memory: &Memory, change: &KitChange) -> Analysis {
    run_with(memory, change, &[])
}

/// [`run`] with `extra` suites, each (name, test file).
fn run_with(memory: &Memory, change: &KitChange, extra: &[(&str, &str)]) -> Analysis {
    let p = Patterns::new().unwrap();
    let paths: Vec<String> = memory.0.keys().cloned().collect();
    let tree = Tree::new(memory, &paths);
    let mut list = suites();
    list.extend(
        extra
            .iter()
            .map(|(name, path)| ((*name).to_owned(), format!("{BUNDLE}{path} kit"))),
    );
    analyze(&tree, &p, &list, &[KIT_ENTRY.to_owned()], Some(change))
}

/// The row-keyed reads, a page whose rows name the font RowFont, and a generator whose docstring mentions Kit.Display.
fn rows(set_font: &str) -> Vec<(&str, &str)> {
    vec![
        (ROWS, set_font),
        (
            ROWS_READ,
            "if type(lookup(kit.Kit.Display, row.font)) ~= \"string\" then\n\tfail(`{row.font}: no Kit.Display font`)\nend\n",
        ),
        (
            PAGE,
            "return {\n\tStrings = { \"Sign\", \"RowFont\" },\n\tSigns = { { 1, 1, 2 } },\n}\n",
        ),
        (
            GENERATOR,
            "def sign():\n    \"\"\"BlackStone lettering (Kit.Display's spacing).\"\"\"\n    return \"RowFont\"\n",
        ),
    ]
}

/// Kit with `key` added to Kit.Display, and that change.
fn add_display_key(p: &Patterns, key: &str) -> (String, KitChange) {
    let at = line_of(KIT, "LabelFontWeight = ");
    let new_text = KIT.replacen(
        "\tLabelFontWeight = ",
        &format!("\t{key} = \"x\",\n\tLabelFontWeight = "),
        1,
    );
    let change = kitmap::file_change(p, KIT, &new_text, &[(at - 1, 0)], &[(at, 1)]);
    assert_eq!(
        change.sections,
        BTreeSet::from([format!("Display.{key}")]),
        "{change:?}"
    );
    (new_text, change)
}

/// The rule for `key` added to Kit.Display, the build being `extra`.
fn rule_for_new_key(key: &str, extra: &[(&str, &str)]) -> Option<KitRule> {
    let p = Patterns::new().unwrap();
    let (kit, change) = add_display_key(&p, key);
    let mut with_kit = extra.to_vec();
    with_kit.push((KIT_ENTRY, kit.as_str()));
    run(&files(&with_kit), &change).kit_rule
}

fn names(picks: &[whichsuites::analyze::Pick]) -> BTreeSet<String> {
    picks.iter().map(|p| p.name.clone()).collect()
}

#[test]
fn a_value_in_a_block_the_show_compiler_never_reads_leaves_out_prepared_freshness() {
    let p = Patterns::new().unwrap();
    let change = edit(&p, &["Width = BASE"]);
    let picked = names(&run(&files(&[]), &change).picks);
    assert!(
        picked.contains("shape/tests/reads_shape.luau") && !picked.contains(SHOW_KIT_READER),
        "the show's freshness check follows a block the manifest's Kit reads don't name: {picked:?}"
    );
}

#[test]
fn a_value_in_a_section_the_build_never_reads_leaves_out_the_wide_set_and_seoul() {
    let p = Patterns::new().unwrap();
    let change = edit(&p, &["Density = 0.4"]);
    assert_eq!(change.sections, BTreeSet::from(["Sky.Keys".to_owned()]), "{change:?}");
    let result = run(&files(&[]), &change);
    let picked = names(&result.picks);
    let expected = BTreeSet::from(["sky/tests/reads_sky.luau".to_owned(), SHOW_KIT_READER.to_owned()]);
    assert_eq!(picked, expected, "the readers and prepared_freshness, nothing else");
    assert!(result.picks.iter().all(|p| p.tier == Tier::Kit));
    let wider = names(&result.wider);
    assert!(
        wider.contains(&seoul_name()) && wider.contains("a/tests/names_nothing.luau"),
        "the wider line lost what it left out: {wider:?}"
    );
    assert_eq!(result.kit_rule, Some(KitRule::Narrow(vec!["Sky.Keys".to_owned()])));
    let lines = report_lines(&result);
    assert!(
        lines
            .iter()
            .any(|l| l == "kit: sections Sky.Keys; not build-read: wide set and Seoul suites left out (BUILDER.md 3a)"),
        "{lines:?}"
    );
    assert!(
        lines[1].starts_with("wider, if the field is read generically: "),
        "{lines:?}"
    );
}

#[test]
fn a_build_read_section_keeps_the_wide_set_and_seoul() {
    let p = Patterns::new().unwrap();
    let change = edit(&p, &["Density = 0.4"]);
    let memory = files(&[(LAMP, "local Kit = ...\nprint(Kit.Sky.Keys.Dawn)\n")]);
    let result = run(&memory, &change);
    let picked = names(&result.picks);
    assert!(
        picked.contains(&seoul_name()) && picked.contains("a/tests/names_nothing.luau"),
        "a build-read section dropped the Seoul or wide suites: {picked:?}"
    );
    assert!(
        matches!(&result.kit_rule, Some(KitRule::BuildRead(_, by)) if by.contains(LAMP)),
        "{:?}",
        result.kit_rule
    );
}

#[test]
fn a_value_the_build_reads_through_kit_is_build_read() {
    let p = Patterns::new().unwrap();
    let blue = edit(&p, &["ClockTime = 18.45"]);
    assert!(
        blue.derived_sections.contains("Sky.Lamps"),
        "Lamps, computed from Blue's ClockTime: {blue:?}"
    );
    let result = run(&files(&[]), &blue);
    assert!(
        matches!(&result.kit_rule, Some(KitRule::BuildRead(_, by)) if by.starts_with("Sky.Lamps, computed")),
        "{:?}",
        result.kit_rule
    );
    let haze = edit(&p, &["Density = 0.3"]);
    assert!(
        haze.derived_sections.is_empty(),
        "a key the lamps don't read reached them: {haze:?}"
    );
}

#[test]
fn an_unattributable_hunk_keeps_every_reader() {
    let p = Patterns::new().unwrap();
    for (needle, why) in [
        ("return x", "a function's code"),
        ("Kit.Shape = {", "opens Kit.Shape whole"),
        ("return Kit", "a statement that writes no Kit value"),
    ] {
        let change = edit(&p, &[needle]);
        let result = run(&files(&[]), &change);
        let Some(KitRule::Full(reason)) = &result.kit_rule else {
            panic!("{needle}: the rule narrowed: {:?}", result.kit_rule);
        };
        assert!(reason.contains(why), "{needle}: {reason}");
        let picked = names(&result.picks);
        assert!(
            picked.contains("a/tests/names_nothing.luau"),
            "{needle}: the wide set was left out: {picked:?}"
        );
    }
}

/// A suite naming another block and the deleted key's own name, one iterating Kit, and their files.
const NAMES_CLOCK: &str = "studio/c/tests/names_clock.luau";
const ITERATES_KIT: &str = "studio/d/tests/iterates_kit.luau";
const DELETION_SUITES: [(&str, &str); 2] = [
    ("c/tests/names_clock.luau", NAMES_CLOCK),
    ("d/tests/iterates_kit.luau", ITERATES_KIT),
];
const DELETION_FILES: [(&str, &str); 2] = [
    (
        NAMES_CLOCK,
        "local Kit = ...\nlocal cfg = Kit.Shape\nprint(cfg.Width, cfg.ClockTime)\n",
    ),
    (
        ITERATES_KIT,
        "local Kit = ...\nfor name in pairs(Kit) do print(name) end\nprint(Kit.Shape.Width)\n",
    ),
];
/// Kit with a `do` that reads Kit.Shape on a line that writes nothing, as Kit.Updraft's `do` reads Kit.Building.
const SPAN_DO: &str = "do\n\tlocal S = Kit.Sky\n\tlocal wide = Kit.Shape.Width\n\tS.Span = 2\n\tS.Old = wide\nend\n";

/// The change deleting the lines holding `needles` from `old`, each its own hunk, and the new text.
fn delete(p: &Patterns, old: &str, needles: &[&str]) -> (String, KitChange) {
    let ats: Vec<usize> = needles.iter().map(|n| line_of(old, n)).collect();
    let kept: Vec<&str> = old
        .split('\n')
        .enumerate()
        .filter(|(i, _)| !ats.contains(&(i + 1)))
        .map(|(_, l)| l)
        .collect();
    let new_text = kept.join("\n");
    let old_ranges: Vec<(usize, usize)> = ats.iter().map(|&at| (at, 1)).collect();
    let new_ranges: Vec<(usize, usize)> = ats.iter().enumerate().map(|(n, &at)| (at - 1 - n, 0)).collect();
    let change = kitmap::file_change(p, old, &new_text, &old_ranges, &new_ranges);
    (new_text, change)
}

fn kit_with_span() -> String {
    KIT.replacen("Kit.Shape = {", &format!("{SPAN_DO}Kit.Shape = {{"), 1)
}

#[test]
fn a_deleted_key_keeps_its_readers_by_section_and_by_name_and_leaves_out_the_rest() {
    let p = Patterns::new().unwrap();
    let (new_text, change) = delete(&p, KIT, &["ClockTime = 12"]);
    assert_eq!(
        change.deleted_paths,
        BTreeSet::from(["Sky.Keys.Noon.ClockTime".to_owned()])
    );
    let mut extra = DELETION_FILES.to_vec();
    extra.push((KIT_ENTRY, new_text.as_str()));
    let result = run_with(&files(&extra), &change, &DELETION_SUITES);
    let picked = names(&result.picks);
    for (suite, why) in [
        (
            "sky/tests/reads_sky.luau",
            "a reader of the deleted key's block was dropped",
        ),
        (
            seoul_name().as_str(),
            "a Seoul reader of the deleted key's block was dropped",
        ),
        (
            "c/tests/names_clock.luau",
            "a reader naming the deleted key was dropped",
        ),
        (SHOW_KIT_READER, "prepared_freshness was dropped"),
    ] {
        assert!(picked.contains(suite), "{why}: {picked:?}");
    }
    assert!(
        !picked.contains("shape/tests/reads_shape.luau"),
        "a reader of an unrelated block was kept: {picked:?}"
    );
    let edited = edit(&p, &["ClockTime = 12"]);
    assert!(
        edited.deleted.is_empty() && edited.deleted_paths.is_empty(),
        "a value edited in place reads as a deletion: {edited:?}"
    );
}

#[test]
fn a_deletion_keeps_every_reader_kit_names_cant_clear() {
    let p = Patterns::new().unwrap();
    let (new_text, change) = delete(&p, KIT, &["ClockTime = 12"]);
    let mut extra = DELETION_FILES.to_vec();
    extra.push((KIT_ENTRY, new_text.as_str()));
    let result = run_with(&files(&extra), &change, &DELETION_SUITES);
    let reason = |name: &str| result.picks.iter().find(|p| p.name == name).map(|p| p.reason.clone());
    assert!(
        reason("d/tests/iterates_kit.luau").is_some_and(|r| r.starts_with("indexes or iterates Kit")),
        "a suite iterating Kit was cleared by name: {:?}",
        result.picks
    );
    assert_eq!(
        reason("a/tests/names_nothing.luau").as_deref(),
        Some("takes Kit and names no block"),
        "a suite naming no block was cleared by name"
    );
}

#[test]
fn a_deletion_picks_by_the_sections_blocks_not_the_blocks_its_do_reads() {
    let p = Patterns::new().unwrap();
    let kit = kit_with_span();
    let (new_text, change) = delete(&p, &kit, &["local wide", "S.Old = wide"]);
    assert!(
        change.blocks.contains("Shape"),
        "the fixture's do no longer reads Kit.Shape: {change:?}"
    );
    assert_eq!(change.deleted_paths, BTreeSet::from(["Sky.Old".to_owned()]));
    let memory = files(&[(KIT_ENTRY, new_text.as_str())]);
    let result = run_with(&memory, &change, &[]);
    let picked = names(&result.picks);
    assert!(
        picked.contains("sky/tests/reads_sky.luau") && !picked.contains("shape/tests/reads_shape.luau"),
        "a block the deleted lines only read kept its readers: {picked:?} {:?} {change:?}",
        result.kit_rule
    );
    assert!(
        names(&result.wider).contains("shape/tests/reads_shape.luau"),
        "the wider line lost the readers of a block the deleted lines read: {:?}",
        result.wider
    );
    let lines = report_lines(&result);
    assert!(
        lines[1].starts_with("wider, every reader of a block the deletion's lines reach: "),
        "a deletion's wider line reads as the field rule's: {lines:?}"
    );
}

#[test]
fn a_value_change_in_the_same_lines_keeps_the_value_rules_picks() {
    let p = Patterns::new().unwrap();
    let kit = kit_with_span();
    let at = line_of(&kit, "local wide");
    let new_text = kit.replacen("Kit.Shape.Width\n", "Kit.Shape.Width + 0\n", 1);
    let change = kitmap::file_change(&p, &kit, &new_text, &[(at, 1)], &[(at, 1)]);
    assert!(
        change.deleted.is_empty(),
        "an edit in place reads as a deletion: {change:?}"
    );
    let result = run(&files(&[(KIT_ENTRY, new_text.as_str())]), &change);
    assert!(
        matches!(result.kit_rule, Some(KitRule::Narrow(_))),
        "{:?}",
        result.kit_rule
    );
    let expected = BTreeSet::from([
        "sky/tests/reads_sky.luau".to_owned(),
        "shape/tests/reads_shape.luau".to_owned(),
        SHOW_KIT_READER.to_owned(),
    ]);
    assert_eq!(
        names(&result.picks),
        expected,
        "a value change's picks moved: they follow the blocks its lines reach, Seoul and the wide set left out"
    );
}

#[test]
fn a_write_whose_line_never_names_its_key_edited_in_place_is_no_deletion() {
    let p = Patterns::new().unwrap();
    let writes = "function Kit.grow(n)\n\tKit.Shape.Tall = n\nend\nKit.grow(4)\nKit.Names = { \"Alpha\", \"Beta\" }\n\
                  for _, v in Kit.Names do\n\tKit.Display[v] = 1\nend\n";
    let kit = KIT.replacen("return Kit", &format!("{writes}return Kit"), 1);
    for (old_line, new_line) in [
        ("Kit.grow(4)", "Kit.grow(5)"),
        ("\tKit.Display[v] = 1", "\tKit.Display[v] = 2"),
    ] {
        let at = line_of(&kit, old_line);
        let new_text = kit.replacen(old_line, new_line, 1);
        let change = kitmap::file_change(&p, &kit, &new_text, &[(at, 1)], &[(at, 1)]);
        assert!(
            change.deleted_paths.is_empty() && !change.deletes(),
            "{old_line}: an edit in place reads as a deletion, so a value change leaves the value rule: {change:?}"
        );
    }
}

#[test]
fn the_kit_line_names_the_deletion_rule() {
    let p = Patterns::new().unwrap();
    let (new_text, change) = delete(&p, KIT, &["ClockTime = 12"]);
    let result = run(&files(&[(KIT_ENTRY, new_text.as_str())]), &change);
    assert!(
        matches!(&result.kit_rule, Some(KitRule::Deletes(d)) if d.blocks == BTreeSet::from(["Sky".to_owned()])),
        "{:?}",
        result.kit_rule
    );
    let lines = report_lines(&result);
    let expected = "kit: a Kit hunk deletes Sky.Keys.Noon.ClockTime; sections Sky.Keys; not build-read: only readers \
                    of Kit.Sky or a deleted name, and every generic Kit reader, kept (BUILDER.md 3a deletions)";
    assert!(lines.iter().any(|l| l == expected), "{lines:?}");
}

#[test]
fn a_display_key_no_row_can_name_is_not_build_read() {
    assert_eq!(
        rule_for_new_key("EdgeJump", &rows(SET_FONT)),
        Some(KitRule::Narrow(vec!["Display.EdgeJump".to_owned()])),
        "the row-keyed reads, a string's Kit.Display or a docstring's read all of Kit.Display"
    );
}

#[test]
fn a_display_key_a_row_names_is_build_read() {
    let rule = rule_for_new_key("RowFont", &rows(SET_FONT));
    assert!(
        matches!(&rule, Some(KitRule::BuildRead(_, by)) if by.contains("Kit.Display[RowFont]") && by.contains(ROWS)),
        "a key a row's font names starts resolving: {rule:?}"
    );
}

#[test]
fn the_label_font_weight_the_rows_read_is_build_read() {
    let p = Patterns::new().unwrap();
    let change = edit(&p, &["LabelFontWeight = "]);
    assert_eq!(change.sections, BTreeSet::from(["Display.LabelFontWeight".to_owned()]));
    let result = run(&files(&rows(SET_FONT)), &change);
    assert!(
        matches!(&result.kit_rule, Some(KitRule::BuildRead(_, by)) if by.contains(&format!("Kit.Display.LabelFontWeight in {ROWS}"))),
        "{:?}",
        result.kit_rule
    );
}

#[test]
fn a_display_the_build_iterates_stays_whole() {
    let rule = rule_for_new_key("EdgeJump", &rows(ITERATES));
    assert!(
        matches!(&rule, Some(KitRule::BuildRead(_, by)) if by == &format!("Display.EdgeJump: Kit.Display in {ROWS}")),
        "a row-keyed file iterating the block: {rule:?}"
    );
    let mut constructor = rows(SET_FONT);
    constructor.push((
        LAMP,
        "local Kit = ...\nlocal D = Kit.Display\nfor _, v in pairs(D) do print(v) end\n",
    ));
    let rule = rule_for_new_key("EdgeJump", &constructor);
    assert!(
        matches!(&rule, Some(KitRule::BuildRead(_, by)) if by.ends_with(&format!("Kit.Display in {LAMP}"))),
        "a constructor iterating the block: {rule:?}"
    );
}

#[test]
fn a_block_name_on_another_object_is_not_a_kit_read() {
    let other = "NAMES = os.path.join(REPO, \"LiftNames.luau\")\n\ndef _names():\n    part = KIT.fields(KIT.read_text(NAMES))\n    return part[\"Display\"]\n\nPART = dict(BASE=\"Base\", DISPLAY=\"Display\")\n";
    let mut build = rows(SET_FONT);
    build.push(("studio/context/seoul_lifts.py", other));
    assert_eq!(
        rule_for_new_key("EdgeJump", &build),
        Some(KitRule::Narrow(vec!["Display.EdgeJump".to_owned()])),
        "a LiftNames part or a name table's value read as Kit.Display"
    );
    let loaded = "def _kit():\n    return parse(kit_text())\n\nkit = _kit()\nfont = kit[\"Display\"]\n";
    let mut build = rows(SET_FONT);
    build.push(("studio/context/seoul_lifts.py", loaded));
    let rule = rule_for_new_key("EdgeJump", &build);
    assert!(
        matches!(&rule, Some(KitRule::BuildRead(_, by)) if by.ends_with("Kit.Display in studio/context/seoul_lifts.py")),
        "a table the file loads from Kit's text, subscripted by a block name: {rule:?}"
    );
}
