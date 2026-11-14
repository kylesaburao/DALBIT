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
