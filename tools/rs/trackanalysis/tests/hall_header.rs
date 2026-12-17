//! The headers' sources and run commands (`trackanalysis::run::header_source`, `header_command`): a logs' folder inside
//! the repo is named by its repo-relative path, one outside by a name that says so with a WARN naming the output, and
//! the hall's command names the hall folder it was given.
//! Run: cargo test --manifest-path tools/rs/Cargo.toml -p trackanalysis --test hall_header

use std::path::Path;

use trackanalysis::config::{HALL_TRACK_DATA, HEADER_RUN, TRACK_DATA};
use trackanalysis::run::{header_command, header_source};

const REPO: &str = "/repo";

#[test]
fn a_folder_inside_the_repo_is_named_by_its_relative_path() {
    let (source, warn) = header_source(Path::new("/repo/logs/hall"), Path::new(REPO), &HALL_TRACK_DATA);
    assert_eq!(source, "logs/hall");
    assert_eq!(warn, None);
}

#[test]
fn a_folder_outside_the_repo_is_warned_with_the_outputs_name() {
    let (source, warn) = header_source(Path::new("/elsewhere/hall"), Path::new(REPO), &HALL_TRACK_DATA);
    assert_eq!(source, "a folder outside the repo (hall)");
    let warn = warn.unwrap_or_default();
    assert!(warn.starts_with("WARN "), "{warn}");
    assert!(warn.contains(&format!("{}'s header", HALL_TRACK_DATA.name)), "{warn}");
    let (_, venue_warn) = header_source(Path::new("/elsewhere/bands"), Path::new(REPO), &TRACK_DATA);
    assert!(
        venue_warn
            .unwrap_or_default()
            .contains(&format!("{}'s header", TRACK_DATA.name))
    );
}

#[test]
fn the_hall_command_names_the_hall_folder_given() {
    let root = Path::new(REPO);
    let (source, _) = header_source(Path::new("/repo/logs/venue"), root, &TRACK_DATA);
    let (hall, _) = header_source(Path::new("/repo/other/hall"), root, &HALL_TRACK_DATA);
    assert_eq!(header_command(&source, None), format!("{HEADER_RUN} logs/venue"));
    assert_eq!(
        header_command(&source, Some(&hall)),
        format!("{HEADER_RUN} logs/venue other/hall")
    );
}

#[test]
fn unknown_options_are_rejected_before_run() -> std::io::Result<()> {
    let result = std::process::Command::new(env!("CARGO_BIN_EXE_trackanalysis"))
        .current_dir(env!("CARGO_TARGET_TMPDIR"))
        .args(["--chek", "bands"])
        .output()?;
    assert!(!result.status.success());
    assert!(String::from_utf8_lossy(&result.stderr).contains("--chek"));
    Ok(())
}

#[test]
fn missing_venue_or_hall_root_preserves_both_outputs() -> Result<(), Box<dyn std::error::Error>> {
    use std::fs;
    use trackanalysis::run::{Options, run};
    let repo = Path::new(env!("CARGO_TARGET_TMPDIR")).join("missing-roots");
    for output in [TRACK_DATA, HALL_TRACK_DATA] {
        let path = repo.join(output.path);
        fs::create_dir_all(path.parent().ok_or("no folder")?)?;
        fs::write(path, output.name)?;
    }
    let absent = repo.join("absent");
    for folder in [&absent, &repo] {
        let options = Options {
            folder: folder.clone(),
            hall_folder: Some(absent.clone()),
            check: false,
            gaps: false,
        };
        let error = run(&repo, &options).err().ok_or("accepted missing logs")?;
        assert!(error.to_string().contains("absent"));
        for output in [TRACK_DATA, HALL_TRACK_DATA] {
            assert_eq!(fs::read_to_string(repo.join(output.path))?, output.name);
        }
    }
    Ok(())
}
