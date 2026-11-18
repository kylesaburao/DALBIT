//! The Luau files that name Kit's siblings by hand agree with Kit's module list (`kit::KIT_MODULES`, from
//! studio/gates/kit_modules.txt): every sibling with a forwarder (one outside the entry module's folder, which the
//! forwarder finds by name at run time) has its name in PlaceNames (`<Name> = "<Name>"`), and the sky car's assembly
//! test copies every sibling into its mock's shared folder (`PlaceNames.<Name>` on its copy loop's line). A runtime
//! module can't read the list, so this test holds them to it.
//! Run: tools/rs/check.sh (cargo test -p kit --test modules_drift)
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

/// The module holding the instance names.
const PLACE_NAMES: &str = "studio/build/PlaceNames.luau";
/// The sky car's assembly test.
const SKY_CAR_ASSEMBLY: &str = "studio/build/tests/sky_car_assembly.luau";
/// How the assembly test's copy loop starts.
const COPY_LOOP: &str = "for _, name in { PlaceNames.Kit,";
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

#[test]
fn the_sky_car_assembly_copies_every_sibling() {
    let text = read(SKY_CAR_ASSEMBLY);
    let line = text
        .lines()
        .find(|l| l.starts_with(COPY_LOOP))
        .unwrap_or_else(|| panic!("{SKY_CAR_ASSEMBLY} has no line starting {COPY_LOOP:?}"));
    let missing: Vec<&str> = kit::KIT_MODULES[1..]
        .iter()
        .map(|path| name(path))
        .filter(|n| !line.contains(&format!("PlaceNames.{n}")))
        .collect();
    assert!(
        missing.is_empty(),
        "{SKY_CAR_ASSEMBLY}'s copy loop lacks {missing:?} from {}",
        kit::KIT_MODULES_FILE
    );
}
