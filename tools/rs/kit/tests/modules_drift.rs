//! The Luau files that name Kit's siblings by hand agree with Kit's module list (`kit::KIT_MODULES`, from
//! studio/gates/kit_modules.txt): every sibling with a forwarder (one outside the entry module's folder, which the
//! forwarder finds by name at run time) has its name in PlaceNames (`<Name> = "<Name>"`), and the sky car's assembly
//! test copies every sibling into its mock's shared folder (`PlaceNames.<Name>` in its `SHARED_COPIES` table, or on its
//! inline copy loop's line, `for _, name in { PlaceNames.Kit, ... }`). A runtime module can't read the list, so this
//! test holds them to it.
//! Run: tools/rs/check.sh (cargo test -p kit --test modules_drift)
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

/// The module holding the instance names.
const PLACE_NAMES: &str = "studio/build/PlaceNames.luau";
/// The sky car's assembly test.
const SKY_CAR_ASSEMBLY: &str = "studio/build/tests/sky_car_assembly.luau";
/// How the assembly test's inline copy loop starts.
const COPY_LOOP: &str = "for _, name in { PlaceNames.Kit,";
/// How the assembly test's table of shared copies starts; it ends at the first `}` after.
const SHARED_COPIES: &str = "local SHARED_COPIES = {";
/// What closes that table.
const TABLE_CLOSE: char = '}';
/// The table form, as sky_car_assembly.luau writes it once its copies are a named table.
const SHARED_COPIES_FIXTURE: &str = "local SHARED_COPIES = {
\tPlaceNames.Kit,
\tPlaceNames.Plan,
\tPlaceNames.KitPalette,
}
for _, name in SHARED_COPIES do
";
/// A module's file extension.
const LUAU_EXT: &str = ".luau";

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../..")
        .canonicalize()
        .unwrap()
}

fn read(path: &str) -> String {
    std::fs::read_to_string(repo().join(path)).unwrap_or_else(|e| panic!("{path}: {e}"))
}

/// A sibling's module name: its file name without the extension.
fn name(path: &str) -> &str {
    let file = path.rsplit('/').next().unwrap_or(path);
    file.strip_suffix(LUAU_EXT).unwrap_or(file)
}

#[test]
fn place_names_names_every_forwarded_sibling() {
    let text = read(PLACE_NAMES);
    let missing: Vec<&str> = kit::KIT_FORWARDERS
        .iter()
        .map(|path| name(path))
        .filter(|n| !text.contains(&format!("\t{n} = \"{n}\",")))
        .collect();
    assert!(
        missing.is_empty(),
        "{PLACE_NAMES} lacks {missing:?} from {}",
        kit::KIT_MODULES_FILE
    );
}

/// The text naming the assembly test's shared copies: its `SHARED_COPIES` table, else its inline copy loop's line.
fn copy_list(text: &str) -> Option<&str> {
    if let Some(start) = text.find(SHARED_COPIES) {
        let rest = &text[start..];
        return rest.find(TABLE_CLOSE).map(|end| &rest[..=end]);
    }
    text.lines().find(|l| l.starts_with(COPY_LOOP))
}

/// The siblings `text`'s copy list doesn't name.
fn uncopied(text: &str) -> Vec<&'static str> {
    let list = copy_list(text).unwrap_or_else(|| panic!("no {SHARED_COPIES:?} table or line starting {COPY_LOOP:?}"));
    kit::KIT_MODULES[1..]
        .iter()
        .map(|path| name(path))
        .filter(|n| !list.contains(&format!("PlaceNames.{n}")))
        .collect()
}

#[test]
fn the_sky_car_assembly_copies_every_sibling() {
    let missing = uncopied(&read(SKY_CAR_ASSEMBLY));
    assert!(
        missing.is_empty(),
        "{SKY_CAR_ASSEMBLY}'s shared copies lack {missing:?} from {}",
        kit::KIT_MODULES_FILE
    );
}

#[test]
fn the_shared_copies_table_is_read() {
    let names: Vec<&str> = kit::KIT_MODULES[1..].iter().map(|path| name(path)).collect();
    let fixture = SHARED_COPIES_FIXTURE.replace(
        "\tPlaceNames.KitPalette,\n",
        &names.iter().map(|n| format!("\tPlaceNames.{n},\n")).collect::<String>(),
    );
    assert!(uncopied(&fixture).is_empty(), "{fixture}");
    let short = SHARED_COPIES_FIXTURE.replace("\tPlaceNames.KitPalette,\n", "");
    assert_eq!(uncopied(&short), names, "a sibling missing from the table");
}
