//! The compare on fixture TSVs: every kind of difference, the probe folders, the verdict, the order, and the
//! binary's exit codes.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use msizes::compare::{Kind, compare, render};
use msizes::error::Error;
use msizes::tsv::{parse_disk, parse_place};

const DISK: &str = "\
#root\tReplicatedStorage
#root\tServerStorage
#root\tWorkspace.README
ReplicatedStorage.DalbitClub.Show\tModuleScript\t500\tstudio/club/client/Show.luau
ReplicatedStorage.DalbitClub.Numerics.N1\tModuleScript\t40\tstudio/club/client/Numerics/N1.luau
ReplicatedStorage.DalbitShared.Kit\tModuleScript\t900\tstudio/services/ReplicatedStorage/DalbitShared/Kit.luau
ServerStorage.DalbitContext.StreetKit\tModuleScript\t300\tstudio/context/StreetKit.luau
ServerStorage.DalbitBuild.Twin\tModuleScript\t10\tstudio/build/Twin.luau
ServerStorage.DalbitBuild.Twin\tScript\t20\tstudio/build/Twin.server.luau
Workspace.README\tScript\t7000\tstudio/readme/README.server.lua
";

/// The place: Show stale, N1 missing, Kit matching, StreetKit with a stale twin, the legal twins in another order,
/// a copy disk doesn't map, and the README with its class changed.
const PLACE: &str = "\
# page 1
ReplicatedStorage.DalbitClub.Show\tModuleScript\t480
ReplicatedStorage.DalbitShared.Kit\tModuleScript\t900
ServerStorage.DalbitContext.StreetKit\tModuleScript\t300
ServerStorage.DalbitContext.StreetKit\tModuleScript\t120
# page 2
ServerStorage.DalbitBuild.Twin\tScript\t20
ServerStorage.DalbitBuild.Twin\tModuleScript\t10
ServerStorage.DalbitContext.OldKit\tModuleScript\t55
Workspace.README\tModuleScript\t7000
";

const REPORT: &str = "\
differ ReplicatedStorage.DalbitClub.Show: disk ModuleScript 500 (studio/club/client/Show.luau); place ModuleScript 480
differ Workspace.README: disk Script 7000 (studio/readme/README.server.lua); place ModuleScript 7000
missing ReplicatedStorage.DalbitClub.Numerics.N1: disk ModuleScript 40 (studio/club/client/Numerics/N1.luau); place none
duplicate ServerStorage.DalbitContext.StreetKit: disk ModuleScript 300 (studio/context/StreetKit.luau); place ModuleScript 120, ModuleScript 300
unmapped ServerStorage.DalbitContext.OldKit: disk none; place ModuleScript 55
probe folder studio/club/client
probe folder studio/club/client/Numerics
probe folder studio/readme
sizes: 5 differ of 7 (2 differ, 1 missing, 1 duplicate, 1 unmapped)
";

#[test]
fn reports_every_kind_in_order() {
    let disk = parse_disk(DISK, "d.tsv").unwrap();
    let place = parse_place(PLACE, "p.tsv").unwrap();
    let report = compare(&disk, &place).unwrap();
    assert!(!report.passed());
    let kinds: Vec<Kind> = report.problems.iter().map(|problem| problem.kind).collect();
    assert_eq!(
        kinds,
        [
            Kind::Differ,
            Kind::Differ,
            Kind::Missing,
            Kind::Duplicate,
            Kind::Unmapped
        ]
    );
    assert_eq!(render(&report), REPORT);
}

#[test]
fn all_match_and_partial_copies() {
    let disk = parse_disk(DISK, "d.tsv").unwrap();
    let same: String = DISK
        .lines()
        .filter(|line| !line.starts_with('#'))
        .map(|line| line.rsplit_once('\t').unwrap().0.to_owned() + "\n")
        .rev()
        .collect();
    let report = compare(&disk, &parse_place(&same, "p.tsv").unwrap()).unwrap();
    assert_eq!(render(&report), "sizes: all 7 match\n");

    let one_twin = same.replace("ServerStorage.DalbitBuild.Twin\tScript\t20\n", "");
    let report = compare(&disk, &parse_place(&one_twin, "p.tsv").unwrap()).unwrap();
    assert_eq!(report.problems.len(), 1);
    assert_eq!(report.problems[0].kind, Kind::Missing);
    assert_eq!(report.probe_folders, ["studio/build"]);
}

#[test]
fn rows_outside_the_roots_are_an_input_error() {
    let disk = parse_disk(DISK, "d.tsv").unwrap();
    let place = parse_place(
        "Workspace.Part.Script\tScript\t3\nWorkspace.READMEX\tScript\t1\n",
        "p.tsv",
    )
    .unwrap();
    assert!(matches!(compare(&disk, &place), Err(Error::OutsideRoots(path)) if path == "Workspace.Part.Script"));
    let place = parse_place("Workspace.READMEX\tScript\t1\n", "p.tsv").unwrap();
    assert!(matches!(compare(&disk, &place), Err(Error::OutsideRoots(_))));
}

fn files(name: &str, disk: &str, place: &str) -> (PathBuf, PathBuf) {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("msizes-tests").join(name);
    fs::create_dir_all(&dir).unwrap();
    let (disk_path, place_path) = (dir.join("d.tsv"), dir.join("d.place.tsv"));
    fs::write(&disk_path, disk).unwrap();
    fs::write(&place_path, place).unwrap();
    (disk_path, place_path)
}

fn run(args: &[&Path]) -> (Option<i32>, String, String) {
    let output = Command::new(env!("CARGO_BIN_EXE_msizes")).args(args).output().unwrap();
    let text = |bytes: Vec<u8>| String::from_utf8(bytes).unwrap();
    (output.status.code(), text(output.stdout), text(output.stderr))
}

#[test]
fn binary_exit_codes() {
    let compare = Path::new("compare");
    let (disk, place) = files("bin-differ", DISK, PLACE);
    let (code, out, _) = run(&[compare, &disk, &place]);
    assert_eq!((code, out.as_str()), (Some(1), REPORT));

    let (disk, place) = files("bin-match", "A.B\tScript\t1\tb.server.luau\n", "A.B\tScript\t1\n");
    assert_eq!(run(&[compare, &disk, &place]).0, Some(0));

    let (disk, place) = files("bin-bad", "A.B\tScript\t1\tb.server.luau\n", "A.B\tScript\n");
    let (code, _, err) = run(&[compare, &disk, &place]);
    assert_eq!(code, Some(3));
    assert!(err.ends_with("d.place.tsv:1: 2 fields, not 3\n"), "{err}");

    assert_eq!(run(&[compare]).0, Some(2));
}
