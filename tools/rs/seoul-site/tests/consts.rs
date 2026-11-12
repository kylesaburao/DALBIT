//! The drift test of the Site's ported constants (`seoul_site::consts`): each Python statement or `D` entry still
//! assigns what the Rust constant holds (a statement moved off its cited line is printed, not failed). The Python is
//! read here only, through `pysource`.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

use std::path::{Path, PathBuf};

use pysource::{Binding, PySource};
use seoul_site::consts::{PyNumber, base, checks, district, geom, site};

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn check_numbers(file: &str, numbers: &[PyNumber]) {
    let src = PySource::load(&repo(), file).unwrap();
    for n in numbers {
        assert_eq!(src.number(n.name, &[]).unwrap(), n.value, "{file}: {}", n.name);
        let line = src.statement(n.name).unwrap().line;
        if line != n.line {
            println!("site consts: {} moved to {file}:{line} (cited {})", n.name, n.line);
        }
    }
}

#[test]
fn the_module_values_match_their_python() {
    check_numbers(site::SITE_PY, &site::NUMBERS);
    check_numbers(district::DISTRICT_PY, &district::NUMBERS);
    check_numbers(geom::GEOM_PY, &geom::NUMBERS);
    let src = PySource::load(&repo(), site::SITE_PY).unwrap();
    for (name, value) in [
        ("BAMBOO_PRISM", site::BAMBOO_PRISM),
        ("RAMP_OPENING", site::RAMP_OPENING),
        ("STADIUM_RADIUS", site::STADIUM_RADIUS),
        ("FOOTING_ROLE", site::FOOTING_ROLE),
        ("DISTRICT_KEY", site::DISTRICT_KEY),
        ("YARD_STAIR", site::YARD_STAIR),
        ("DOOR_KEY", site::DOOR_KEY),
    ] {
        assert_eq!(src.string(name).unwrap(), value, "{name}");
    }
}

#[test]
fn the_checks_values_match_their_python() {
    check_numbers(base::BASE_PY, &checks::NUMBERS);
    for l in checks::LITERALS {
        let src = PySource::load(&repo(), l.file).unwrap();
        let at = src.text().lines().nth(l.line - 1).unwrap_or_default();
        assert!(at.contains(l.text), "{}:{} lacks {:?}: {at}", l.file, l.line, l.text);
    }
}

#[test]
fn every_d_entry_matches_its_python() {
    let src = PySource::load(&repo(), base::BASE_PY).unwrap();
    // GRID and MIN_PIECE are names `D` writes; any value binds them, since the scalars compared don't use them.
    let bind = [
        Binding {
            name: "GRID",
            value: 1.0,
        },
        Binding {
            name: "MIN_PIECE",
            value: 1.0,
        },
    ];
    let d = src.value("D", &bind).unwrap();
    let text = src.text().lines().collect::<Vec<_>>();
    for n in &base::D_NUMBERS {
        let got = d.entry(n.name).and_then(pysource::PyValue::as_number);
        assert_eq!(got, Some(n.value), "D[{:?}]", n.name);
        let cited = text.get(n.line - 1).copied().unwrap_or_default();
        assert!(
            cited.contains(&format!("{}=", n.name)),
            "D[{:?}] not on line {}: {cited}",
            n.name,
            n.line
        );
    }
    for (name, line, multiple) in base::GRID_MULTIPLES {
        let at = text.get(line - 1).copied().unwrap_or_default();
        let written = if multiple == 1.0 {
            format!("{name}=GRID")
        } else {
            format!("{name}={multiple} * GRID")
        };
        assert!(at.contains(&written), "D[{name:?}] on line {line}: {at}");
    }
}
