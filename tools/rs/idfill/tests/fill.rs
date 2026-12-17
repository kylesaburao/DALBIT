//! The fill, its files and its command, on small fixtures from the brief 72 export (real names, fake ids, a placeholder
//! creator): `fixtures/export.csv` (five columns), `fixtures/list.tsv` and `fixtures/list.md`.
//!
//! - `exact_matches_take_the_row_of_the_same_type`: a Mesh upload takes the Mesh row, never the Model row beside it.
//! - `a_filtered_name_matches_by_type_and_length`: the one 23-character Mesh row is the one 23-character upload's.
//! - `a_row_two_uploads_could_own_fills_neither`: two 13-character uploads and one 13-mark row fill neither, and the
//!   ones waiting for Studio count as rivals.
//! - `foreign_filtered_rows_stop_the_fill_by_length`: more filtered rows of a type than open uploads of it, so some are
//!   another list's, and none is taken.
//! - `an_upload_with_two_candidate_rows_is_ambiguous`, `rows_of_one_name_are_ambiguous`, `an_id_two_uploads_want_is_taken`:
//!   the ambiguous cases, each reported with its candidates and never filled.
//! - `an_unmatched_upload_is_reported`, `the_studio_snippet_and_read_back_finish_the_fill` (the snippet lists the Models,
//!   the read-back fills them) and `two_read_back_ids_for_one_name_are_ambiguous`.
//! - `the_markdown_list_keeps_its_other_lines_and_ids`, `the_tsv_list_is_written_with_its_id_column` and
//!   `the_csv_is_read_by_header_name`.
//! - `the_command_reports_and_exits` and `bad_input_exits_with_its_code`: the binary's lines, files and exit codes.
//!
//! Run: cargo test -p idfill
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use idfill::csv::{self, Asset};
use idfill::fill::{Problem, fill};
use idfill::list::{self, Format, List};
use idfill::studio::{self, Studio};

fn fixture(name: &str) -> String {
    fs::read_to_string(Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures").join(name)).unwrap()
}

fn export() -> Vec<Asset> {
    csv::parse(&fixture("export.csv"), "export.csv").unwrap()
}

fn tsv() -> List {
    list::parse(&fixture("list.tsv"), Format::Tsv, "list.tsv").unwrap()
}

fn asset(name: &str, id: &str, kind: &str) -> Asset {
    Asset {
        name: name.to_owned(),
        id: id.to_owned(),
        kind: kind.to_owned(),
    }
}

fn upload(name: &str, kind: &str) -> list::Entry {
    let text = format!("upload name\ttype\tid\n{name}\t{kind}\t\n");
    list::parse(&text, Format::Tsv, "one.tsv").unwrap().entries.remove(0)
}

/// The filled ids by upload name.
fn by_name(entries: &[list::Entry], ids: &BTreeMap<usize, String>) -> BTreeMap<String, String> {
    ids.iter()
        .map(|(i, id)| (entries[*i].name.clone(), id.clone()))
        .collect()
}

fn problem_names(entries: &[list::Entry], problems: &[Problem]) -> Vec<String> {
    problems.iter().map(|p| entries[p.entry()].name.clone()).collect()
}

#[test]
fn exact_matches_take_the_row_of_the_same_type() {
    let list = tsv();
    let outcome = fill(&list.entries, &export(), &Studio::new());
    let ids = by_name(&list.entries, &outcome.ids);
    assert_eq!(ids["BanchanBowl"], "1001", "the Mesh row, not the Model row 1002");
    assert_eq!(ids["BanchanBowlColor"], "1003");
    assert_eq!(ids["SwatchRoughness022"], "1004");
    assert_eq!(outcome.counts[0], 3);
}

#[test]
fn a_filtered_name_matches_by_type_and_length() {
    let list = tsv();
    let outcome = fill(&list.entries, &export(), &Studio::new());
    let ids = by_name(&list.entries, &outcome.ids);
    assert_eq!(
        ids["MeatThickBeefBottomLean"], "3002",
        "the Mesh row, not the same-length Model row 3003"
    );
    assert_eq!(outcome.counts[1], 1);
}

#[test]
fn a_row_two_uploads_could_own_fills_neither() {
    let list = tsv();
    let outcome = fill(&list.entries, &export(), &Studio::new());
    let ids = by_name(&list.entries, &outcome.ids);
    assert!(!ids.contains_key("BrassBowlBody") && !ids.contains_key("ShotGlassBody"));
    // Two uploads with no exact row of their own, one filtered row of their length.
    let entries = [upload("AbcdEfgh", "Mesh"), upload("WxyzWxyz", "Mesh")];
    let rows = [asset("########", "7001", "Mesh")];
    let outcome = fill(&entries, &rows, &Studio::new());
    assert!(outcome.ids.is_empty());
    assert_eq!(
        outcome.problems,
        vec![
            Problem::Ambiguous {
                entry: 0,
                ids: vec!["7001".into()]
            },
            Problem::Ambiguous {
                entry: 1,
                ids: vec!["7001".into()]
            },
        ]
    );
    // A matching non-mark character separates them: "Ab######" can only be the first.
    let rows = [asset("Ab######", "7002", "Mesh")];
    let outcome = fill(&entries, &rows, &Studio::new());
    assert_eq!(by_name(&entries, &outcome.ids)["AbcdEfgh"], "7002");
    assert_eq!(problem_names(&entries, &outcome.problems), ["WxyzWxyz"]);
}

#[test]
fn foreign_filtered_rows_stop_the_fill_by_length() {
    // The export also covers another list: three Mesh rows the filter hid, one open Mesh upload here.
    let entries = [upload("AbcdEfgh", "Mesh")];
    let rows = [
        asset("########", "7001", "Mesh"),
        asset("##########", "7002", "Mesh"),
        asset("############", "7003", "Mesh"),
    ];
    let outcome = fill(&entries, &rows, &Studio::new());
    assert!(outcome.ids.is_empty());
    assert_eq!(
        outcome.problems,
        vec![Problem::Ambiguous {
            entry: 0,
            ids: vec!["7001".into()]
        }]
    );
    // The same row, with no other filtered row, is the upload's.
    let outcome = fill(&entries, &rows[..1], &Studio::new());
    assert_eq!(by_name(&entries, &outcome.ids)["AbcdEfgh"], "7001");
    // The rows of another type don't count.
    let rows = [asset("########", "7001", "Mesh"), asset("##########", "7002", "Image")];
    assert_eq!(fill(&entries, &rows, &Studio::new()).ids.len(), 1);
}

#[test]
fn an_upload_with_two_candidate_rows_is_ambiguous() {
    let entries = [upload("AbcdEfgh", "Mesh")];
    let rows = [
        asset("########", "7001", "Mesh"),
        asset("Abcd####", "7002", "Mesh"),
        asset("########", "7003", "Image"),
    ];
    let outcome = fill(&entries, &rows, &Studio::new());
    assert!(outcome.ids.is_empty());
    assert_eq!(
        outcome.problems,
        vec![Problem::Ambiguous {
            entry: 0,
            ids: vec!["7001".into(), "7002".into()]
        }]
    );
}

#[test]
fn rows_of_one_name_are_ambiguous() {
    let entries = [upload("BanchanBowl", "Mesh")];
    let rows = [
        asset("BanchanBowl", "1", "Mesh"),
        asset("BanchanBowl", "2", "Mesh"),
        asset("BanchanBowl", "1", "Mesh"),
    ];
    let outcome = fill(&entries, &rows, &Studio::new());
    assert_eq!(
        outcome.problems,
        vec![Problem::Ambiguous {
            entry: 0,
            ids: vec!["1".into(), "2".into()]
        }]
    );
}

#[test]
fn an_id_two_uploads_want_is_taken() {
    let text = "upload name\ttype\tid\nAlpha\tMesh\t\nBeta\tMesh\t55\nGamma\tMesh\t\n";
    let list = list::parse(text, Format::Tsv, "t.tsv").unwrap();
    let rows = [asset("Alpha", "55", "Mesh"), asset("Gamma", "66", "Mesh")];
    let outcome = fill(&list.entries, &rows, &Studio::new());
    assert_eq!(
        outcome.problems,
        vec![Problem::Taken {
            entry: 0,
            id: "55".into()
        }]
    );
    assert_eq!(
        by_name(&list.entries, &outcome.ids),
        BTreeMap::from([("Gamma".to_owned(), "66".to_owned())])
    );
}

#[test]
fn an_unmatched_upload_is_reported() {
    let list = tsv();
    let outcome = fill(&list.entries, &export(), &Studio::new());
    assert!(outcome.problems.contains(&Problem::Unmatched { entry: 6 }));
    assert_eq!(list.entries[6].name, "SteelScrapBowlRoughness");
}

#[test]
fn the_studio_snippet_and_read_back_finish_the_fill() {
    let list = tsv();
    let first = fill(&list.entries, &export(), &Studio::new());
    let models = first.needs_studio(&list.entries);
    assert_eq!(models, [("BrassBowlBody", "2001"), ("ShotGlassBody", "2002")]);
    let snippet = studio::snippet(&models);
    assert!(snippet.contains("{ \"BrassBowlBody\", 2001 },") && snippet.contains("{ \"ShotGlassBody\", 2002 },"));
    assert!(snippet.contains("InsertService:LoadAsset") || snippet.contains("InsertService.LoadAsset"));
    assert!(snippet.contains("MeshId"));

    let printed = "-- note\nBrassBowlBody\trbxassetid://5001\nShotGlassBody\t2003\nNoSuchName\t9\nbad\tabc\nShotGlassBody\t2003\n";
    let readback = studio::parse_readback(printed);
    assert_eq!(readback["BrassBowlBody"], ["5001"]);
    assert_eq!(
        readback["ShotGlassBody"],
        ["2003"],
        "one id however often it is printed"
    );
    let second = fill(&list.entries, &export(), &readback);
    let ids = by_name(&list.entries, &second.ids);
    assert_eq!(ids["BrassBowlBody"], "5001");
    assert_eq!(ids["ShotGlassBody"], "2003");
    assert_eq!(second.counts[2], 2);
    assert_eq!(
        second.unused_studio,
        ["NoSuchName", "bad"]
            .map(String::from)
            .to_vec()
            .into_iter()
            .filter(|n| n == "NoSuchName")
            .collect::<Vec<_>>()
    );
    assert_eq!(
        problem_names(&list.entries, &second.problems),
        ["SteelScrapBowlRoughness"]
    );
}

#[test]
fn two_read_back_ids_for_one_name_are_ambiguous() {
    let list = tsv();
    let readback = studio::parse_readback("BrassBowlBody\t5001\nBrassBowlBody\t5002\n");
    let outcome = fill(&list.entries, &export(), &readback);
    assert!(outcome.problems.contains(&Problem::Ambiguous {
        entry: 3,
        ids: vec!["5001".into(), "5002".into()]
    }));
}

#[test]
fn the_markdown_list_keeps_its_other_lines_and_ids() {
    let list = list::parse(&fixture("list.md"), Format::Markdown, "list.md").unwrap();
    assert_eq!(list.entries.len(), 3);
    assert_eq!(list.entries[1].id.as_deref(), Some("9999"));
    let outcome = fill(&list.entries, &export(), &Studio::new());
    assert_eq!(
        outcome.ids.len(),
        1,
        "BanchanBowl; the kept id stays, and BrassBowlBody waits for Studio"
    );
    let text = list.render(&outcome.ids);
    let expected = fixture("list.md").replace(
        "| BanchanBowl | Mesh | BanchanBowl.fbx | banchan_cube |  |",
        "| BanchanBowl | Mesh | BanchanBowl.fbx | banchan_cube | 1001 |",
    );
    assert_eq!(text, expected);
}

#[test]
fn reused_swatches_are_not_another_upload_table() {
    let earlier = "\nAlready uploaded (use the id you already have):\n\n| upload name | type | item | uploaded with |\n|---|---|---|---|\n| BanchanBowlColor | Image | shared | cosmetics-vip |\n";
    let input = format!(
        "| upload name | type | file | item | id |\n|---|---|---|---|---|\n| BanchanBowl | Mesh | BanchanBowl.fbx | banchan_cube |  |\n{earlier}"
    );
    let list = list::parse(&input, Format::Markdown, "upload_list.md").unwrap();
    assert_eq!(list.entries.len(), 1);
    let outcome = fill(&list.entries, &export(), &Studio::new());
    assert!(outcome.problems.is_empty());
    assert_eq!(
        list.render(&outcome.ids),
        input.replace("banchan_cube |  |", "banchan_cube | 1001 |")
    );
}

#[test]
fn the_tsv_list_is_written_with_its_id_column() {
    let list = tsv();
    let outcome = fill(&list.entries, &export(), &Studio::new());
    let text = list.render(&outcome.ids);
    assert!(text.contains("BanchanBowl\tMesh\tBanchanBowl.fbx\tbanchan_cube\t1001\n"));
    assert!(
        text.contains("BrassBowlBody\tMesh\tBrassBowlBody.fbx\tbrass_bowl\t\n"),
        "an unfilled row is as it was"
    );
}

#[test]
fn the_csv_is_read_by_header_name() {
    let three = "Name,Asset ID,Asset Type\nPearlStrand,111,Mesh\n";
    assert_eq!(csv::parse(three, "x").unwrap(), [asset("PearlStrand", "111", "Mesh")]);
    let moved = "\u{feff}Asset Type,Creator,Name,Asset ID\r\nImage,placeholder,SilkColor,222\r\n";
    assert_eq!(csv::parse(moved, "x").unwrap(), [asset("SilkColor", "222", "Image")]);
    assert!(
        csv::parse("Name,Asset Type\nA,Mesh\n", "x")
            .unwrap_err()
            .to_string()
            .contains("Asset ID")
    );
    assert!(
        csv::parse("Name,Asset ID,Asset Type\n\"A,B\",1,Mesh\n", "x")
            .unwrap_err()
            .to_string()
            .contains("quoted")
    );
    assert!(
        csv::parse("Name,Asset ID,Asset Type\nA,rbx1,Mesh\n", "x")
            .unwrap_err()
            .to_string()
            .contains("digits")
    );
}

fn scratch(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("idfill-tests").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn idfill(args: &[&Path]) -> (i32, String, String) {
    let output = Command::new(env!("CARGO_BIN_EXE_idfill")).args(args).output().unwrap();
    (
        output.status.code().unwrap(),
        String::from_utf8(output.stdout).unwrap(),
        String::from_utf8(output.stderr).unwrap(),
    )
}

#[test]
fn the_command_reports_and_exits() {
    let dir = scratch("command");
    let fixtures = Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures");
    fs::copy(fixtures.join("list.tsv"), dir.join("upload_list.tsv")).unwrap();
    let csv_file = fixtures.join("export.csv");
    let list_file = dir.join("upload_list.tsv");

    let (code, out, _) = idfill(&[&csv_file, &list_file]);
    assert_eq!(code, 1);
    let lines: Vec<&str> = out.lines().collect();
    assert_eq!(lines.iter().filter(|l| l.starts_with("UNMATCHED")).count(), 3, "{out}");
    assert!(
        lines
            .iter()
            .any(|l| l.starts_with("UNMATCHED BrassBowlBody (Mesh): ") && l.contains("Model 2001"))
    );
    assert!(
        lines
            .iter()
            .any(|l| l.starts_with("UNMATCHED SteelScrapBowlRoughness (Image)"))
    );
    assert_eq!(lines.last(), Some(&"FAIL 3 unmatched"));
    let filled = fs::read_to_string(dir.join("upload_ids.tsv")).unwrap();
    assert!(filled.contains("BanchanBowl\tMesh\tBanchanBowl.fbx\tbanchan_cube\t1001\n"));
    let snippet = fs::read_to_string(dir.join("upload_ids_studio.luau")).unwrap();
    assert!(snippet.contains("2001") && snippet.contains("2002"));

    // The Studio read-back finishes the Models; the one with no row at all still fails.
    let readback = dir.join("studio.txt");
    fs::write(&readback, "BrassBowlBody\t5001\nShotGlassBody\t2003\n").unwrap();
    let studio_flag = Path::new("--studio");
    let force_flag = Path::new("--force");
    let (code, out, _) = idfill(&[&csv_file, &list_file, studio_flag, &readback, force_flag]);
    assert_eq!(code, 1);
    assert_eq!(out.lines().last(), Some("FAIL 1 unmatched"));

    // With that upload's row added, everything fills and the verdict is PASS.
    let full = dir.join("full.csv");
    fs::write(
        &full,
        fixture("export.csv") + "SteelScrapBowlRoughness,8001,Image,1795155684942,placeholder\n",
    )
    .unwrap();
    let (code, out, _) = idfill(&[&full, &list_file, studio_flag, &readback, force_flag]);
    assert_eq!(code, 0, "{out}");
    assert_eq!(out.lines().last(), Some("PASS 7 filled"));
    let filled = fs::read_to_string(dir.join("upload_ids.tsv")).unwrap();
    assert!(filled.contains("SteelScrapBowlRoughness\tImage\tSteelScrapBowlRoughness.png\tscrap_dish\t8001\n"));
    assert!(filled.contains("ShotGlassBody\tMesh\tShotGlassBody.fbx\tshot_glass\t2003\n"));
}

#[test]
fn bad_input_exits_with_its_code() {
    let dir = scratch("errors");
    let missing = dir.join("none.csv");
    let list_file = dir.join("upload_list.txt");
    fs::write(&list_file, "x").unwrap();
    assert_eq!(idfill(&[&missing, &list_file]).0, 3);
    assert_eq!(idfill(&[&missing]).0, 2);
    let help = idfill(&[Path::new("--help")]);
    assert_eq!(help.0, 0);
    assert!(help.1.contains("usage:"));
}

#[test]
fn an_existing_out_file_is_kept_unless_forced() {
    let dir = scratch("force");
    let fixtures = Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures");
    let list_file = dir.join("upload_list.tsv");
    fs::copy(fixtures.join("list.tsv"), &list_file).unwrap();
    let csv_file = fixtures.join("export.csv");
    let out_file = dir.join("mine.tsv");
    fs::write(&out_file, "keep me").unwrap();
    let out_flag = Path::new("--out");
    let force_flag = Path::new("--force");

    let (code, out, _) = idfill(&[&csv_file, &list_file, out_flag, &out_file]);
    assert_eq!(code, 1);
    assert_eq!(out.lines().count(), 1, "{out}");
    assert!(
        out.starts_with("FAIL ") && out.contains(&out_file.display().to_string()),
        "{out}"
    );
    assert_eq!(fs::read_to_string(&out_file).unwrap(), "keep me");
    assert!(!dir.join("upload_ids_studio.luau").exists());

    let (_, out, _) = idfill(&[&csv_file, &list_file, out_flag, &out_file, force_flag]);
    assert!(out.contains("wrote "), "{out}");
    assert!(
        fs::read_to_string(&out_file)
            .unwrap()
            .contains("BanchanBowl\tMesh\tBanchanBowl.fbx\tbanchan_cube\t1001\n")
    );

    // The default path refuses too once it exists.
    let default_out = dir.join("upload_ids.tsv");
    fs::write(&default_out, "keep me").unwrap();
    let (code, out, _) = idfill(&[&csv_file, &list_file]);
    assert_eq!(code, 1);
    assert!(out.starts_with("FAIL ") && out.lines().count() == 1, "{out}");
    assert_eq!(fs::read_to_string(&default_out).unwrap(), "keep me");

    let fresh = dir.join("fresh.tsv");
    idfill(&[&csv_file, &list_file, out_flag, &fresh]);
    assert!(fresh.is_file());
}
