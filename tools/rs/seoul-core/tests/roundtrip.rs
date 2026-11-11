//! The parity anchor for the page writer (brief 62 item 3): the committed Python pages decoded, split by Meta
//! sourceId, assembled and written again, then read back and split again: every element's rows are the same. Also the
//! archive's load and the frames' constants on the repo. Prints its numbers (`cargo test -- --nocapture`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};
use std::time::Instant;

use luaupage::{Value, parse_page, resolve};
use seoul_core::assemble::{Assembly, SectionExtras};
use seoul_core::decode::{Grouping, decode_section, read_section, section_segment, split};
use seoul_core::{Archive, Frames};

/// The sections in build order (`seoul_plan.SECTIONS`).
const SECTIONS: [&str; 6] = ["Site", "Stadium", "Production", "Towers", "Below", "Roof"];
/// The pages' folder under the repo.
const PAGES: &str = "studio/context";

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

#[test]
fn the_archive_loads_with_scene_indexs_counts() {
    let t = Instant::now();
    let a = Archive::load(&repo()).unwrap();
    println!("archive: {} objects in {:?}", a.objects().len(), t.elapsed());
    assert_eq!(a.objects().len(), a.index().object_count);
    for g in &a.index().groups {
        assert_eq!(a.group(&g.id).len(), g.object_count, "group {}", g.id);
    }
    let f = Frames::load(&repo()).unwrap();
    assert!(f.root.z < 0.0 && f.fall_z < f.root.z && f.m_per_stud > 0.0);
    let datum = datum::Datum::load(&repo()).unwrap();
    assert_eq!(f.fall_z, datum.derived().fall_z);
    assert_eq!(f, Frames::from_datum(&datum).unwrap());
    let fall = &seoul_core::sources::frames_sources(&datum).unwrap()[2];
    assert_eq!(fall.1, datum.source(datum::Item::FallZ).unwrap().fingerprint);
}

#[test]
fn every_section_round_trips_element_by_element() {
    let folder = repo().join(PAGES);
    for section in SECTIONS {
        let t = Instant::now();
        let decoded = read_section(&folder, section).unwrap();
        let Value::Map(committed) = luaupage::read_tree(&folder.join(format!("SeoulPlan{section}.luau"))).unwrap()
        else {
            panic!("{section}: not a map");
        };
        let seg = section_segment(section);
        let elements = split(&seg, &decoded.rows, Grouping::Source).unwrap();
        let assembly = Assembly::new(section, elements.clone()).unwrap();
        let extras = SectionExtras {
            before: decoded.before.clone(),
            after: decoded.after.clone(),
            typed: decoded.typed.clone(),
        };
        // The Elements table makes Production's section module pass MODULE_CAP (its extras alone are about 640 KB),
        // so the round trip writes without it; the table's own test is on the smaller sections.
        let pages = assembly.write(&extras, false).unwrap();
        if ["Site", "Stadium", "Roof"].contains(&section) {
            let with = assembly.write(&extras, true).unwrap();
            assert_eq!(with.elements.len(), elements.len());
            assert_eq!(with.elements.last().map(|e| e.last), Some(decoded.rows.parts.len()));
        }
        let modules = &pages.pages.modules;
        let page = parse_page(&modules[0].text).unwrap();
        let mut load = |path: &str| {
            let name = path.trim_start_matches("./");
            let m = modules.iter().find(|m| m.name == name).expect("a page module");
            parse_page(&m.text)
        };
        let Value::Map(table) = resolve(page, &modules[0].name, &mut load).unwrap() else {
            panic!("{section}: not a map");
        };
        let back = decode_section(section, &table).unwrap();
        let again = split(&seg, &back.rows, Grouping::Source).unwrap();
        assert_eq!(again.len(), elements.len(), "{section}: element count");
        for (a, b) in elements.iter().zip(&again) {
            assert_eq!(a, b, "{section}: element {}", a.id);
        }
        assert_eq!(back.rows.parts.len(), decoded.rows.parts.len());
        let same_keys: Vec<&str> = table
            .iter()
            .filter(|(k, v)| committed.get(k).is_some_and(|c| c == *v))
            .map(|(k, _)| k)
            .collect();
        println!(
            "{section}: parts {}, elements {}, modules {} (committed {}), keys equal to the committed: {:?}, {:?}",
            decoded.rows.parts.len(),
            elements.len(),
            modules.len(),
            committed_modules(&folder, section),
            same_keys,
            t.elapsed()
        );
    }
}

/// The committed module count of a section.
fn committed_modules(folder: &Path, section: &str) -> usize {
    (1..)
        .take_while(|n| folder.join(format!("SeoulPlan{section}{n}.luau")).exists())
        .count()
        + 1
}
