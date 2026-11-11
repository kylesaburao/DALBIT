//! The disk side: a fixture checkout (a symlinked script, a folder script, a `.model.json`, CRLF and a byte order
//! mark, meta files) with a hand-written sourcemap, and one real `rojo sourcemap` of this worktree.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::os::unix::fs::symlink;
use std::path::{Path, PathBuf};

use msizes::compare::{compare, render};
use msizes::disk::{disk, rows};
use msizes::error::Error;
use msizes::tsv::{DiskRow, PlaceRow, parse_disk, write_disk};

fn test_dir(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("msizes-tests").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn write(root: &Path, path: &str, bytes: &[u8]) {
    let file = root.join(path);
    fs::create_dir_all(file.parent().unwrap()).unwrap();
    fs::write(file, bytes).unwrap();
}

const PROJECT: &str = r#"{"name": "P", "tree": {"$className": "DataModel",
    "ServerStorage": {"$className": "ServerStorage", "DalbitBuild": {"$path": "studio/build"}},
    "ReplicatedFirst": {"$path": "studio/first"},
    "ReplicatedStorage": {"$path": "studio/services/ReplicatedStorage"},
    "Workspace": {"$className": "Workspace", "README": {"$path": "studio/readme/README.server.lua"}}}}"#;

/// The sourcemap Rojo writes for the fixture: canonical paths, so the links show their targets.
const SOURCEMAP: &str = r#"{"name": "P", "className": "DataModel", "children": [
  {"name": "ServerStorage", "className": "ServerStorage", "children": [
    {"name": "DalbitBuild", "className": "Folder", "children": [
      {"name": "Build", "className": "ModuleScript",
       "filePaths": ["studio/build/Build/init.luau", "studio/build/Build/init.meta.json"], "children": [
        {"name": "Ambient", "className": "Script", "filePaths": ["studio/build/Build/Ambient.client.luau"]}]},
      {"name": "Kit", "className": "ModuleScript", "filePaths": ["studio/build/Kit.luau"]}]}]},
  {"name": "ReplicatedFirst", "className": "ReplicatedFirst", "children": [
    {"name": "Loading", "className": "LocalScript", "filePaths": ["studio/first/Loading.model.json"]}]},
  {"name": "ReplicatedStorage", "className": "ReplicatedStorage", "children": [
    {"name": "DalbitShared", "className": "Folder", "children": [
      {"name": "Kit", "className": "ModuleScript", "filePaths": ["studio/build/Kit.luau"]}]}]},
  {"name": "Workspace", "className": "Workspace", "children": [
    {"name": "README", "className": "Script", "filePaths": ["studio/Workspace.README.lua"]}]}]}"#;

fn fixture(name: &str) -> PathBuf {
    let root = test_dir(name);
    write(&root, "default.project.json", PROJECT.as_bytes());
    write(&root, "studio/build/Build/init.luau", b"return {}\r\n");
    write(
        &root,
        "studio/build/Build/init.meta.json",
        b"{\"ignoreUnknownInstances\": true}\n",
    );
    write(
        &root,
        "studio/build/Build/Ambient.client.luau",
        b"\xef\xbb\xbfprint(1)\n",
    );
    write(&root, "studio/build/Kit.luau", b"return { A = 1 }\n");
    write(
        &root,
        "studio/first/Loading.model.json",
        br#"{"className": "LocalScript", "properties": {"Source": "x()\n"}}"#,
    );
    write(&root, "studio/Workspace.README.lua", b"--[==[ readme ]==]\n");
    fs::create_dir_all(root.join("studio/services/ReplicatedStorage/DalbitShared")).unwrap();
    fs::create_dir_all(root.join("studio/readme")).unwrap();
    symlink(
        "../../../build/Kit.luau",
        root.join("studio/services/ReplicatedStorage/DalbitShared/Kit.luau"),
    )
    .unwrap();
    symlink("../Workspace.README.lua", root.join("studio/readme/README.server.lua")).unwrap();
    root
}

fn row(path: &str, class: &str, size: u64, file: &str) -> DiskRow {
    DiskRow {
        path: path.to_owned(),
        class: class.to_owned(),
        size,
        file: file.to_owned(),
    }
}

#[test]
fn fixture_rows() {
    let root = fixture("fixture-rows");
    let found = rows(&root, PROJECT, "default.project.json", SOURCEMAP, "sm.json").unwrap();
    assert!(found.warnings.is_empty(), "{:?}", found.warnings);
    assert_eq!(
        found.table.roots,
        [
            "ReplicatedFirst",
            "ReplicatedStorage",
            "ServerStorage.DalbitBuild",
            "Workspace.README"
        ]
    );
    assert_eq!(
        found.table.rows,
        [
            row(
                "ReplicatedFirst.Loading",
                "LocalScript",
                4,
                "studio/first/Loading.model.json"
            ),
            row(
                "ReplicatedStorage.DalbitShared.Kit",
                "ModuleScript",
                17,
                "studio/services/ReplicatedStorage/DalbitShared/Kit.luau"
            ),
            row(
                "ServerStorage.DalbitBuild.Build",
                "ModuleScript",
                10,
                "studio/build/Build/init.luau"
            ),
            row(
                "ServerStorage.DalbitBuild.Build.Ambient",
                "Script",
                12,
                "studio/build/Build/Ambient.client.luau"
            ),
            row(
                "ServerStorage.DalbitBuild.Kit",
                "ModuleScript",
                17,
                "studio/build/Kit.luau"
            ),
            row("Workspace.README", "Script", 19, "studio/readme/README.server.lua"),
        ]
    );
    let text = write_disk(&found.table);
    assert_eq!(parse_disk(&text, "d.tsv").unwrap(), found.table);
}

#[test]
fn unresolved_files_warn_and_unsized_kinds_fail() {
    let root = fixture("fixture-unresolved");
    write(&root, "elsewhere/Kit.luau", b"return 1\n");
    let moved = SOURCEMAP.replacen(
        r#""filePaths": ["studio/build/Kit.luau"]}]}]},"#,
        r#""filePaths": ["elsewhere/Kit.luau"]}]}]},"#,
        1,
    );
    let found = rows(&root, PROJECT, "p", &moved, "sm").unwrap();
    assert_eq!(found.warnings.len(), 1);
    assert!(found.warnings[0].starts_with("ServerStorage.DalbitBuild.Kit: no entry of its mapped folder"));
    assert!(found.table.rows.contains(&row(
        "ServerStorage.DalbitBuild.Kit",
        "ModuleScript",
        9,
        "elsewhere/Kit.luau"
    )));

    write(&root, "studio/build/Data.json", b"{}");
    let json = SOURCEMAP.replace("studio/build/Kit.luau", "studio/build/Data.json");
    let json = json.replace(r#""name": "Kit""#, r#""name": "Data""#);
    assert!(matches!(
        rows(&root, PROJECT, "p", &json, "sm"),
        Err(Error::UnsupportedSource { .. })
    ));

    let bare = SOURCEMAP.replace(r#", "filePaths": ["studio/first/Loading.model.json"]"#, "");
    assert!(matches!(
        rows(&root, PROJECT, "p", &bare, "sm"),
        Err(Error::NoSourceFile(_))
    ));
}

#[test]
fn real_rojo_sourcemap_of_this_worktree() {
    let worktree = Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../..")
        .canonicalize()
        .unwrap();
    let temp = test_dir("real-rojo");
    let found = disk(&worktree, "default.project.json", &temp).expect("rojo sourcemap on this worktree (rojo on PATH)");
    assert!(found.warnings.is_empty(), "{:?}", found.warnings);
    assert!(
        fs::read_dir(&temp).unwrap().next().is_none(),
        "the temp sourcemap is removed"
    );
    let get = |path: &str| {
        found
            .table
            .rows
            .iter()
            .find(|row| row.path == path)
            .unwrap_or_else(|| panic!("{path}"))
    };
    let kit_bytes = fs::metadata(worktree.join("studio/build/Kit.luau")).unwrap().len();
    let shared = get("ReplicatedStorage.DalbitShared.Kit");
    assert_eq!(
        (shared.size, shared.file.as_str()),
        (kit_bytes, "studio/services/ReplicatedStorage/DalbitShared/Kit.luau")
    );
    assert_eq!(get("ServerStorage.DalbitBuild.Kit").size, kit_bytes);
    let readme = get("Workspace.README");
    assert_eq!(
        (readme.class.as_str(), readme.file.as_str()),
        ("Script", "studio/readme/README.server.lua")
    );
    assert_eq!(
        readme.size,
        fs::metadata(worktree.join("studio/Workspace.README.lua"))
            .unwrap()
            .len()
    );
    let loading = get("ReplicatedFirst.Loading");
    assert_eq!(
        (loading.class.as_str(), loading.file.as_str()),
        ("LocalScript", "studio/first/Loading.model.json")
    );
    assert_eq!(
        get("ServerStorage.DalbitBuild.Build").file,
        "studio/build/Build/init.luau"
    );
    assert!(found.table.roots.contains(&"Workspace.README".to_owned()));
    assert!(
        !found
            .table
            .roots
            .iter()
            .any(|root| root == "Workspace" || root == "ServerStorage.DalbitBuild")
    );

    let place: Vec<PlaceRow> = found
        .table
        .rows
        .iter()
        .map(|row| PlaceRow {
            path: row.path.clone(),
            class: row.class.clone(),
            size: row.size,
        })
        .collect();
    let report = compare(&found.table, &place).unwrap();
    assert_eq!(
        render(&report),
        format!("sizes: all {} match\n", found.table.rows.len())
    );
}
