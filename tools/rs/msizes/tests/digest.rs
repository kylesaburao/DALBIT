//! The digest flow on fixture TSVs: the hash's known vectors, the Luau snippet against the Rust digest (run with `luau`
//! when it is on PATH), the digest compare's three kinds of difference, and the folder snippet.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use msizes::digest::{from_disk, line};
use msizes::snippet::{fnv1a, render, render_digest, render_folders};
use msizes::tsv::parse_disk;

const DISK: &str = "\
#root\tServerStorage
#root\tWorkspace.README
ServerStorage.Build.Kit\tModuleScript\t900\tk.luau
ServerStorage.Build.Plan\tModuleScript\t40\tp.luau
ServerStorage.Build.Twin\tModuleScript\t10\tt.luau
ServerStorage.Build.Twin\tScript\t20\tt.server.luau
ServerStorage.Food.Eat\tModuleScript\t300\te.luau
ServerStorage.Food.Menu\tModuleScript\t70\tm.luau
Workspace.README\tScript\t7000\tr.luau
";

#[test]
fn hash_known_vectors() {
    assert_eq!(fnv1a(""), 0x811c_9dc5);
    assert_eq!(fnv1a("a"), 0xe40c_292c);
    assert_eq!(fnv1a("foobar"), 0xbf9c_f968);
    assert_eq!(fnv1a("é"), fnv1a("\u{e9}"));
}

#[test]
fn digest_lines_from_a_tsv() {
    let digest = from_disk(&parse_disk(DISK, "d.tsv").unwrap().rows);
    let folders: Vec<&str> = digest.keys().map(String::as_str).collect();
    assert_eq!(folders, ["ServerStorage.Build", "ServerStorage.Food", "Workspace"]);
    assert_eq!(digest["ServerStorage.Build"].count, 4);
    let text = line("ServerStorage.Food", digest["ServerStorage.Food"]);
    let hash = fnv1a("Eat\tModuleScript\t300\nMenu\tModuleScript\t70");
    assert_eq!(text, format!("ServerStorage.Food\t2\t{hash:08x}"));
}

fn scratch(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("msizes-digest").join(name);
    fs::create_dir_all(&dir).unwrap();
    dir
}

/// A Luau stand-in for the place: `game:GetService` over a tree built from the disk TSV's rows (names with non-ASCII
/// bytes included), each script's Source as long as its size.
fn mock_place(table: &msizes::tsv::DiskTable) -> String {
    let mut lua = String::from(
        r#"local function node(name, parent, class)
	local n = { Name = name, Parent = parent, ClassName = class or "Folder", kids = {}, Source = "" }
	if parent then table.insert(parent.kids, n) end
	function n:IsA(c) return c == "LuaSourceContainer" and self.Source ~= nil and self.ClassName ~= "Folder" end
	function n:GetFullName()
		return self.Parent and self.Parent.Parent == nil and self.Parent.Name .. "." .. self.Name
			or self.Parent and self.Parent:GetFullName() .. "." .. self.Name or self.Name
	end
	function n:FindFirstChild(k) for _, c in self.kids do if c.Name == k then return c end end end
	function n:GetDescendants()
		local out = {}
		for _, c in self.kids do table.insert(out, c) for _, d in c:GetDescendants() do table.insert(out, d) end end
		return out
	end
	return n
end
local services = {}
local function child(parent, name, class) return parent:FindFirstChild(name) or node(name, parent, class) end
game = { GetService = function(_, name) services[name] = services[name] or node(name, nil) return services[name] end }
"#,
    );
    for row in &table.rows {
        lua.push_str("do local cur = game:GetService(\"x\")\n");
        let names: Vec<&str> = row.path.split('.').collect();
        lua.push_str(&format!("cur = game:GetService({:?})\n", names[0]));
        for name in &names[1..names.len() - 1] {
            lua.push_str(&format!("cur = child(cur, {name:?})\n"));
        }
        lua.push_str(&format!(
            "local s = node({:?}, cur, {:?}) s.Source = string.rep('x', {})\nend\n",
            names[names.len() - 1],
            row.class,
            row.size
        ));
    }
    lua
}

fn luau_available() -> bool {
    Command::new("luau").arg("--help").output().is_ok()
}

fn run_luau(name: &str, table: &msizes::tsv::DiskTable, snippet: &str) -> String {
    let file = scratch(name).join("run.luau");
    fs::write(
        &file,
        format!(
            "{}\nlocal function main()\n{snippet}\nend\nprint(main())\n",
            mock_place(table)
        ),
    )
    .unwrap();
    let out = Command::new("luau").arg(&file).output().unwrap();
    assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
    String::from_utf8(out.stdout).unwrap()
}

#[test]
fn luau_hash_matches_rust() {
    if !luau_available() {
        return;
    }
    let table = parse_disk(DISK, "d.tsv").unwrap();
    let expected: Vec<String> = from_disk(&table.rows).iter().map(|(f, e)| line(f, *e)).collect();
    let got = run_luau("digest", &table, &render_digest(&table));
    assert_eq!(got.trim_end(), expected.join("\n"));

    // A name with high bytes, to hit the multi-byte path of the hash.
    let wide = parse_disk(
        "#root\tServerStorage\nServerStorage.F.Caf\u{e9}\tModuleScript\t3\tc.luau\n",
        "d.tsv",
    )
    .unwrap();
    let expected: Vec<String> = from_disk(&wide.rows).iter().map(|(f, e)| line(f, *e)).collect();
    assert_eq!(
        run_luau("wide", &wide, &render_digest(&wide)).trim_end(),
        expected.join("\n")
    );
}

#[test]
fn luau_folder_snippet_lists_only_those_folders() {
    if !luau_available() {
        return;
    }
    let table = parse_disk(DISK, "d.tsv").unwrap();
    let snippet = render_folders(&table, &["ServerStorage.Food".to_owned()]).unwrap();
    assert_eq!(
        run_luau("folder", &table, &snippet).trim_end(),
        "# 2 rows\n#folders\tServerStorage.Food\nServerStorage.Food.Eat\tModuleScript\t300\nServerStorage.Food.Menu\tModuleScript\t70"
    );
    assert!(render_folders(&table, &["Nope".to_owned()]).is_err());
    assert!(render_folders(&table, &[]).is_err());
}

/// The PlayKit's scan module, the place side of the same snippets (`PlayKitSizes` calls it with `game`).
const KIT_SCAN: &str = "../../../studio/services/ServerStorage/DalbitPlayKit/PlayKitSizesScan.luau";
/// Its module name, as `require` takes it beside the run file.
const KIT_SCAN_MODULE: &str = "PlayKitSizesScan";

/// Runs the kit's scan on the mock place and prints what `call` (Luau using `Scan` and `ROOTS`) returns.
fn run_kit(name: &str, place: &msizes::tsv::DiskTable, roots: &[String], call: &str) -> String {
    let dir = scratch(name);
    let source = Path::new(env!("CARGO_MANIFEST_DIR")).join(KIT_SCAN);
    fs::copy(&source, dir.join(format!("{KIT_SCAN_MODULE}.luau"))).unwrap();
    let list: Vec<String> = roots.iter().map(|root| format!("{root:?}")).collect();
    let file = dir.join("kit.luau");
    fs::write(
        &file,
        format!(
            "{}\nlocal Scan = require(\"./{KIT_SCAN_MODULE}\")\nlocal ROOTS = {{ {} }}\nprint({call})\n",
            mock_place(place),
            list.join(", ")
        ),
    )
    .unwrap();
    let out = Command::new("luau").arg(&file).output().unwrap();
    assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
    String::from_utf8(out.stdout).unwrap()
}

/// What the place holds (the rows' sizes are Source lengths), and the disk side: the same rows less the place-only
/// ones, plus a folder the place lacks, so the snippets get only the disk's roots and folders, as in a real run.
const PLACE: &str = "\
#root\tServerStorage
#root\tWorkspace.README
ServerStorage.Build.Kit\tModuleScript\t900\tk.luau
ServerStorage.Build.Twin\tModuleScript\t10\tt.luau
ServerStorage.Build.Twin\tScript\t20\tt.server.luau
ServerStorage.Build.Boss\tModuleScript\t5\tb.luau
ServerStorage.Build.Boss.Kid\tModuleScript\t6\tk.luau
ServerStorage.Food.Caf\u{e9}\tModuleScript\t3\tc.luau
ServerStorage.Food.Menu\tModuleScript\t70\tm.luau
ServerStorage.Extra.PlaceOnly\tScript\t1\tp.luau
Workspace.README\tScript\t7000\tr.luau
Workspace.Other\tScript\t2\to.luau
";
const DISK_ONLY: &str = "ServerStorage.Gone.Missing\tModuleScript\t4\tg.luau\n";
/// The place-only rows: the disk doesn't map them.
const PLACE_ONLY: [&str; 2] = ["ServerStorage.Extra.PlaceOnly", "Workspace.Other"];

#[test]
fn kit_scan_matches_the_snippets_byte_for_byte() {
    if !luau_available() {
        return;
    }
    let place = parse_disk(PLACE, "place.tsv").unwrap();
    let mut disk_text = String::new();
    for line in PLACE
        .lines()
        .filter(|line| !PLACE_ONLY.iter().any(|name| line.starts_with(name)))
    {
        disk_text.push_str(line);
        disk_text.push('\n');
    }
    disk_text.push_str(DISK_ONLY);
    let disk = parse_disk(&disk_text, "disk.tsv").unwrap();
    let roots = &disk.roots;

    let snippet = run_luau("parity-digest", &place, &render_digest(&disk));
    let kit = run_kit("kit-digest", &place, roots, "Scan.digest(game, ROOTS)");
    assert_eq!(kit, snippet);
    // The digest covers the twins, the script under a script, the non-ASCII name and the place-only folder.
    for folder in [
        "ServerStorage.Build\t4\t",
        "ServerStorage.Build.Boss\t1\t",
        "ServerStorage.Extra\t1\t",
    ] {
        assert!(kit.contains(folder), "{kit}");
    }
    assert!(!kit.contains("Workspace.Other") && !kit.contains("Gone"), "{kit}");

    let one = vec!["ServerStorage.Food".to_owned()];
    let many = vec![
        "ServerStorage.Build".to_owned(),
        "ServerStorage.Build.Boss".to_owned(),
        "ServerStorage.Gone".to_owned(),
        "Workspace".to_owned(),
    ];
    for (name, folders) in [("one", one), ("many", many)] {
        let list: Vec<String> = folders.iter().map(|folder| format!("{folder:?}")).collect();
        let snippet = run_luau(
            &format!("parity-folders-{name}"),
            &place,
            &render_folders(&disk, &folders).unwrap(),
        );
        let kit = run_kit(
            &format!("kit-folders-{name}"),
            &place,
            roots,
            &format!("Scan.folders(game, ROOTS, {{ {} }})", list.join(", ")),
        );
        assert_eq!(kit, snippet, "{name}");
    }
    // The folder the place lacks: a count line and a line feed, the same on both sides.
    let gone = vec!["ServerStorage.Gone".to_owned()];
    let snippet = run_luau("parity-gone", &place, &render_folders(&disk, &gone).unwrap());
    assert_eq!(snippet, "# 0 rows\n#folders\tServerStorage.Gone\n\n");
    assert_eq!(
        run_kit(
            "kit-gone",
            &place,
            roots,
            "Scan.folders(game, ROOTS, { \"ServerStorage.Gone\" })"
        ),
        snippet
    );
}

#[test]
fn kit_opts_flag_prints_the_roots_argument() {
    let dir = scratch("kit-opts");
    let disk = dir.join("d.tsv");
    fs::write(&disk, DISK).unwrap();
    let disk_s = disk.to_str().unwrap();
    assert_eq!(
        run(&["snippet", disk_s, "--kit-opts"]),
        (
            Some(0),
            "{ roots = { \"ServerStorage\", \"Workspace.README\" } }\n".to_owned()
        )
    );
    assert_eq!(run(&["snippet", disk_s, "--kit-opts", "--digest"]).0, Some(2));
}

fn run(args: &[&str]) -> (Option<i32>, String) {
    let output = Command::new(env!("CARGO_BIN_EXE_msizes")).args(args).output().unwrap();
    (output.status.code(), String::from_utf8(output.stdout).unwrap())
}

#[test]
fn compare_digest_finds_count_size_and_missing_folders() {
    let dir = scratch("compare");
    let disk = dir.join("d.tsv");
    fs::write(&disk, DISK).unwrap();
    let digest_text = |text: &str| from_disk(&parse_disk(text, "p").unwrap().rows);
    let write = |name: &str, tsv: &str| {
        let path = dir.join(name);
        let text: Vec<String> = digest_text(tsv).iter().map(|(f, e)| line(f, *e)).collect();
        fs::write(&path, text.join("\n")).unwrap();
        path
    };
    let (disk_s, same) = (disk.to_str().unwrap(), write("same.txt", DISK));
    assert_eq!(
        run(&["compare", disk_s, "--digest", same.to_str().unwrap()]),
        (Some(0), "digest: all 3 folders match\n".to_owned())
    );

    // Build gains a script (count), Food's Menu changes size (hash), Workspace is absent, Extra is the place's alone.
    let changed = DISK
        .replace(
            "ServerStorage.Build.Plan\tModuleScript\t40\tp.luau\n",
            "ServerStorage.Build.Plan\tModuleScript\t40\tp.luau\nServerStorage.Build.New\tScript\t1\tn.luau\n",
        )
        .replace("Menu\tModuleScript\t70", "Menu\tModuleScript\t71")
        .replace(
            "Workspace.README\tScript\t7000\tr.luau\n",
            "ServerStorage.Extra.X\tScript\t1\tx.luau\n",
        );
    let path = write("changed.txt", &changed);
    let (code, out) = run(&["compare", disk_s, "--digest", path.to_str().unwrap()]);
    assert_eq!(code, Some(1));
    let lines: Vec<&str> = out.lines().collect();
    assert!(
        lines[0].starts_with("differ ServerStorage.Build: disk 4 scripts "),
        "{out}"
    );
    assert!(lines[0].contains("; place 5 scripts "), "{out}");
    assert!(
        lines[1].starts_with("differ ServerStorage.Food: disk 2 scripts "),
        "{out}"
    );
    assert_eq!(lines[2], "missing Workspace: disk only");
    assert_eq!(lines[3], "unmapped ServerStorage.Extra: place only");
    assert_eq!(
        lines[4],
        "digest: 4 differ of 3 folders (2 differ, 1 missing, 1 unmapped)"
    );
    assert_eq!(
        lines[5],
        format!(
            "rows: msizes snippet {disk_s} --folder ServerStorage.Build --folder ServerStorage.Food --folder Workspace"
        )
    );

    let args = lines[5]
        .strip_prefix("rows: msizes ")
        .unwrap()
        .split_whitespace()
        .collect::<Vec<_>>();
    assert_eq!(run(&args).0, Some(0));

    // The folder snippet names its roots and folder, and the row compare with --folders judges only those folders.
    let (code, snippet) = run(&["snippet", disk_s, "--folder", "ServerStorage.Food"]);
    assert_eq!(code, Some(0));
    assert!(snippet.contains("local ROOTS = { \"ServerStorage\", \"Workspace.README\" }"));
    assert!(snippet.contains("{ \"ServerStorage.Food\" }"));
    assert_eq!(run(&["snippet", disk_s, "--folder", "Nope"]).0, Some(3));
    let place = dir.join("rows.tsv");
    fs::write(
        &place,
        "# 2 rows\n#folders\tServerStorage.Food\nServerStorage.Food.Eat\tModuleScript\t300\nServerStorage.Food.Menu\tModuleScript\t71\n",
    )
    .unwrap();
    let (code, out) = run(&["compare", disk_s, "--folders", place.to_str().unwrap()]);
    assert_eq!(code, Some(1));
    assert!(
        out.starts_with("differ ServerStorage.Food.Menu: disk ModuleScript 70"),
        "{out}"
    );
    assert!(
        out.ends_with("sizes: 1 differ of 2 (1 differ, 0 missing, 0 duplicate, 0 unmapped)\n"),
        "{out}"
    );
}

#[test]
fn focused_compare_preserves_empty_and_missing_scope() {
    let dir = scratch("scope");
    let disk = dir.join("disk.tsv");
    let rows = dir.join("rows.tsv");
    fs::write(&disk, DISK).unwrap();
    let check = |text: &str| {
        fs::write(&rows, text).unwrap();
        run(&["compare", disk.to_str().unwrap(), "--folders", rows.to_str().unwrap()])
    };
    assert_eq!(check("").0, Some(3));
    assert_eq!(check("# 0 rows\n").0, Some(3));
    assert_eq!(check("# 0 rows\n#folders\tServerStorage.Empty\n").0, Some(0));
    let (code, out) = check("# 0 rows\n#folders\tWorkspace\n");
    assert_eq!(code, Some(1));
    assert!(out.contains("missing Workspace.README"), "{out}");
    let (code, out) = check("# 1 rows\n#folders\tWorkspace\tServerStorage.Food\nWorkspace.README\tScript\t7000\n");
    assert_eq!(code, Some(1));
    assert!(out.contains("2 missing"), "{out}");
}

#[test]
fn luau_pages_count_the_place_rows_not_the_disk_rows() {
    if !luau_available() {
        return;
    }
    // The place holds 5 scripts under the roots, the disk maps 3: at 2 rows a page the place has 3 pages, the disk 2.
    let place = parse_disk(
        "#root\tA\nA.F.R1\tScript\t1\tf\nA.F.R2\tScript\t2\tf\nA.F.R3\tScript\t3\tf\nA.F.R4\tScript\t4\tf\nA.F.R5\tScript\t5\tf\n",
        "p.tsv",
    )
    .unwrap();
    let disk = parse_disk(
        "#root\tA\nA.F.R1\tScript\t1\tf\nA.F.R2\tScript\t2\tf\nA.F.R3\tScript\t3\tf\n",
        "d.tsv",
    )
    .unwrap();
    let mut joined = Vec::new();
    for page in 1..=3 {
        let out = run_luau(&format!("page{page}"), &place, &render(&disk, page, 2));
        let mut lines = out.lines();
        assert_eq!(lines.next(), Some("# 5 rows"));
        assert_eq!(
            lines.next(),
            Some(format!("# page {page} of 3 (5 place rows)").as_str())
        );
        joined.push(out);
    }
    let place_rows =
        msizes::tsv::parse_place_files(&joined.iter().map(|text| (text.as_str(), "p")).collect::<Vec<_>>()).unwrap();
    assert_eq!(place_rows.len(), 5);
    // Pages 1 and 2 only (the disk's page count) leave the place's total unreached: compare's reader errors.
    let short =
        msizes::tsv::parse_place_files(&joined[..2].iter().map(|text| (text.as_str(), "p")).collect::<Vec<_>>());
    assert!(
        short
            .unwrap_err()
            .to_string()
            .contains("the page says 5 rows, the files hold 4")
    );
}
