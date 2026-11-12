//! The interface band's copied landing rows (brief 64 item 27, "Copy landing pieces"; `ground::interface::copied`):
//! the extractor that cuts them from the committed pages, and the test that holds them.
//!
//! **The extractor** (`write_interface_rows`, ignored; run by hand from `tools/rs`):
//! `CARGO_BUILD_JOBS=2 cargo test -p seoul-facades --test interface_copied -- --ignored write_interface_rows`.
//! It reads the committed Towers, Roof and Stadium pages through `seoul_core::decode::read_section` and writes
//! `data/interface_rows.json` with each section's page sha256. A Towers row is copied in the first class that takes
//! it, in this order:
//! - by its Meta component: the neck's roof (of the towers in [`NECK_ROOF_TOWERS`]), SKY GATE's shoes, bearer and
//!   bearer beam;
//! - the fin stub: every row of a `tower_fin` source a tie plate lands on;
//! - the seat patch: a row of NEEDLE's that NEEDLE's roof spine end plate lands on, the plate b3's post-trim build
//!   places ([`SEAT_PLATE_AT`], [`SEAT_PLATE_Z`]);
//! - the tie shoes' stone: a row a Stadium tie plate ([`TIE_LANDERS`]) lands on;
//! - the roof seats: a row a Roof landing piece ([`ROOF_LANDERS`]) lands on.
//!
//! "Lands on" is a solid within `Kit.Detail.COPLANAR_SET + Kit.Detail.JOINT_TOL` of the lander's (each lander stands
//! `COPLANAR_SET` off the face it seats on). Rows the band builds from the laws (the pilasters, their caps and the
//! neck's glass) are never copied.
//!
//! **The test** (`the_copied_rows_are_the_landing_pieces`): every copied row is of a copied class and lies in its
//! tower's drum sector (its centre inside the angle the tower's collar spans from the drum's root, and nearer the root
//! than the tower's centre); while the committed pages are the ones recorded, the extractor's selection on them equals
//! the file row for row (so no other row is in it); and the band emits exactly the file's rows, values and flags as the
//! page has them.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod interface_support;

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

use geom::gjk::distance;
use geom::solid::Prism;
use geom::{Solid, Vec2};
use kit::Kit;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_TOL_PATH};
use seoul_core::decode::read_section;
use seoul_core::element::ElementRows;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::Part;
use seoul_core::rows::geometry::solid_of;
use seoul_facades::ground::interface::copied::{CopiedRow, CopiedRows, DATA_FILE, PageSha, copied};
use seoul_facades::ground::interface::{COPIED, Class, Inputs, InterfaceKit, NECK_GLASS, interface};
use seoul_towers::drum_line::{angle_of, wrap};
use seoul_towers::towers::ALL;
use sha2::{Digest, Sha256};

/// The folder of the committed pages.
const PAGES: &str = "studio/context";
/// A page module's prefix and extension (`SeoulPlan<Section>.luau`, `SeoulPlan<Section><n>.luau`).
const PAGE_PREFIX: &str = "SeoulPlan";
/// The pages' extension.
const PAGE_EXT: &str = ".luau";
/// The Towers section.
const TOWERS: &str = "Towers";
/// The Roof section.
const ROOF: &str = "Roof";
/// The Stadium section.
const STADIUM: &str = "Stadium";
/// The neck roofs copied (brief 64 item 27, amended: all three).
const NECK_ROOF_TOWERS: [TowerKey; 3] = [TowerKey::Needle, TowerKey::Gust, TowerKey::SkyGate];
/// The Roof's pieces that land on a tower (its tower edge, the spines' and edges' end plates, the springers, the fin
/// curbs), by Meta component.
const ROOF_LANDERS: [&str; 5] = ["tower_edge", "spine_end_plate", "end_plate", "springer", "fin_curb"];
/// The Stadium's tie end plates, by Meta component.
const TIE_LANDERS: [&str; 1] = ["fork_tie_shoe"];
/// The component of a fin's rows (`seoul_towerkit_fin.COMPONENT`).
const FIN_COMPONENT: &str = "tower_fin";
/// NEEDLE's roof spine end plate on the shaft face (b3, the post-trim build): its plan point; the extractor probes it
/// as a square the landing reach wide about the point, between its heights.
const SEAT_PLATE_AT: (f64, f64) = (1978.487, -200.0);
/// Its foot and top.
const SEAT_PLATE_Z: (f64, f64) = (89.058, 105.425);
/// A Meta placement's separator (`Needle.Lobby`).
const PLACEMENT_SEP: char = '.';
/// The command that rewrites the data file.
const EXTRACT: &str = concat!(
    "cd tools/rs && CARGO_BUILD_JOBS=2 cargo test -p seoul-facades --test interface_copied",
    " -- --ignored write_interface_rows"
);

fn repo() -> PathBuf {
    interface_support::repo()
}

/// Each section's page files' sha256, in page order (the module, then its numbered pages).
fn page_shas(folder: &Path) -> Vec<PageSha> {
    [TOWERS, ROOF, STADIUM]
        .iter()
        .map(|section| {
            let stem = format!("{PAGE_PREFIX}{section}");
            let mut files: Vec<(u32, PathBuf)> = std::fs::read_dir(folder)
                .unwrap()
                .filter_map(|e| {
                    let path = e.unwrap().path();
                    let name = path.file_name()?.to_str()?.to_owned();
                    let n = name.strip_prefix(&stem)?.strip_suffix(PAGE_EXT)?;
                    let n = if n.is_empty() { 0 } else { n.parse().ok()? };
                    Some((n, path))
                })
                .collect();
            files.sort();
            let mut h = Sha256::new();
            for (_, path) in &files {
                h.update(std::fs::read(path).unwrap());
            }
            PageSha {
                section: (*section).to_owned(),
                sha256: h.finalize().iter().map(|b| format!("{b:02x}")).collect(),
            }
        })
        .collect()
}

/// A row's Meta (component, sourceId, placement), empty for none.
fn meta(rows: &ElementRows, p: &Part) -> (String, String, String) {
    (p.meta as usize)
        .checked_sub(1)
        .and_then(|i| rows.meta.get(i))
        .map(|m| (m.component.clone(), m.source_id.clone(), m.placement.clone()))
        .unwrap_or_default()
}

/// A row's solid and its bounding ball (centre, radius) for a quick reject.
struct Shaped {
    solid: Solid,
    centre: [f64; 3],
    radius: f64,
}

fn shaped(p: &Part) -> Shaped {
    let s = p.size_f64();
    Shaped {
        solid: solid_of(p).unwrap(),
        centre: p.centre_f64(),
        radius: s.iter().map(|v| v * v).sum::<f64>().sqrt() / 2.0,
    }
}

fn within(a: &Shaped, b: &Shaped, reach: f64) -> bool {
    let d = (0..3).map(|k| (a.centre[k] - b.centre[k]).powi(2)).sum::<f64>().sqrt();
    d <= a.radius + b.radius + reach && distance(&a.solid, &b.solid).unwrap() <= reach
}

/// The extractor's selection on the committed pages (module doc); `tol` is `Kit.Detail.JOINT_TOL`.
fn select(folder: &Path, reach: f64, tol: f64) -> Vec<CopiedRow> {
    let towers = read_section(folder, TOWERS).unwrap();
    let roof = read_section(folder, ROOF).unwrap();
    let stadium = read_section(folder, STADIUM).unwrap();
    let landers = |rows: &ElementRows, comps: &[&str]| -> Vec<Shaped> {
        rows.parts
            .iter()
            .filter(|p| comps.contains(&meta(rows, p).0.as_str()))
            .map(shaped)
            .collect()
    };
    let roof_landers = landers(&roof.rows, &ROOF_LANDERS);
    let tie_landers = landers(&stadium.rows, &TIE_LANDERS);
    let (x, y) = SEAT_PLATE_AT;
    let half = reach / 2.0;
    let square = [
        Vec2::new(x - half, y - half),
        Vec2::new(x + half, y - half),
        Vec2::new(x + half, y + half),
        Vec2::new(x - half, y + half),
    ];
    let plate = Shaped {
        solid: Solid::Prism(Prism::new(&square, SEAT_PLATE_Z.0, SEAT_PLATE_Z.1).unwrap()),
        centre: [x, y, (SEAT_PLATE_Z.0 + SEAT_PLATE_Z.1) / 2.0],
        radius: (SEAT_PLATE_Z.1 - SEAT_PLATE_Z.0) / 2.0 + reach,
    };
    let rows = &towers.rows;
    let law = law_rows(rows, tol);
    let tied_fins: Vec<String> = rows
        .parts
        .iter()
        .filter(|p| meta(rows, p).0 == FIN_COMPONENT)
        .filter(|p| {
            let s = shaped(p);
            tie_landers.iter().any(|l| within(&s, l, reach))
        })
        .map(|p| meta(rows, p).1)
        .collect();
    let mut out = Vec::new();
    for (i, p) in rows.parts.iter().enumerate() {
        let (component, source, placement) = meta(rows, p);
        let Some(t) = TowerKey::from_key(placement.split(PLACEMENT_SEP).next().unwrap_or_default()) else {
            continue;
        };
        if law.contains(&i) {
            continue;
        }
        let by_component = Class::from_key(&component)
            .filter(|c| COPIED.contains(c))
            .filter(|c| *c != Class::NeckRoof || NECK_ROOF_TOWERS.contains(&t));
        let class = by_component.or_else(|| {
            if component == FIN_COMPONENT && tied_fins.contains(&source) {
                return Some(Class::FinStub);
            }
            let s = shaped(p);
            if t == TowerKey::Needle && within(&s, &plate, reach) {
                Some(Class::SeatPatch)
            } else if tie_landers.iter().any(|l| within(&s, l, reach)) {
                Some(Class::TieShoe)
            } else if roof_landers.iter().any(|l| within(&s, l, reach)) {
                Some(Class::RoofSeat)
            } else {
                None
            }
        });
        if let Some(class) = class {
            out.push(CopiedRow {
                tower: t.key().to_owned(),
                class: class.as_str().to_owned(),
                source,
                component,
                shape: p.shape.name().to_owned(),
                centre: p.centre_f64(),
                size: p.size_f64(),
                angles: p.angles_f64(),
                finish: p.finish.as_str().to_owned(),
                flags: p.flags.as_str().to_owned(),
            });
        }
    }
    out
}

/// The rows the band builds from the laws: the pilasters, the caps standing on them (the same plan, the cap's foot
/// on the pilaster's top within `tol`) and the neck's glass.
fn law_rows(rows: &ElementRows, tol: f64) -> Vec<usize> {
    let comp = |p: &Part| meta(rows, p).0;
    let pilasters: Vec<&Part> = rows
        .parts
        .iter()
        .filter(|p| comp(p) == Class::Pilaster.as_str())
        .collect();
    let on_pilaster = |p: &Part| {
        let (c, s) = (p.centre_f64(), p.size_f64());
        pilasters.iter().any(|q| {
            let (qc, qs) = (q.centre_f64(), q.size_f64());
            p.centre[..2] == q.centre[..2]
                && p.size[..2] == q.size[..2]
                && p.angles == q.angles
                && ((c[2] - s[2] / 2.0) - (qc[2] + qs[2] / 2.0)).abs() <= tol
        })
    };
    rows.parts
        .iter()
        .enumerate()
        .filter(|(_, p)| {
            let c = comp(p);
            c == Class::Pilaster.as_str() || c == NECK_GLASS || (c == Class::PilasterCap.as_str() && on_pilaster(p))
        })
        .map(|(i, _)| i)
        .collect()
}

/// `Kit.Detail.JOINT_TOL`.
fn joint_tol(kit: &Kit) -> f64 {
    kit.number(&JOINT_TOL_PATH).unwrap()
}

/// `Kit.Detail.COPLANAR_SET + Kit.Detail.JOINT_TOL`: how near a lander's solid is to the face it lands on.
fn reach(kit: &Kit) -> f64 {
    kit.number(&COPLANAR_SET_PATH).unwrap() + joint_tol(kit)
}

/// The data file's text: one row a line.
fn file_text(data: &CopiedRows) -> String {
    let pages = serde_json::to_string(&data.pages).unwrap();
    let rows: Vec<String> = data.rows.iter().map(|r| serde_json::to_string(r).unwrap()).collect();
    format!("{{\"pages\":{pages},\"rows\":[\n{}\n]}}\n", rows.join(",\n"))
}

#[test]
#[ignore]
fn write_interface_rows() {
    let repo = repo();
    let kit = Kit::load(&repo).unwrap();
    let folder = repo.join(PAGES);
    let data = CopiedRows {
        pages: page_shas(&folder),
        rows: select(&folder, reach(&kit), joint_tol(&kit)),
    };
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join(DATA_FILE);
    std::fs::write(&path, file_text(&data)).unwrap();
    let mut counts: BTreeMap<(String, String), usize> = BTreeMap::new();
    for r in &data.rows {
        *counts.entry((r.tower.clone(), r.class.clone())).or_default() += 1;
    }
    for ((t, c), n) in counts {
        println!("{t} {c}: {n}");
    }
    println!("{} rows to {}", data.rows.len(), path.display());
}

#[test]
fn the_copied_rows_are_the_landing_pieces() {
    let repo = repo();
    let kit = Kit::load(&repo).unwrap();
    let data = copied().unwrap();
    let built = interface_support::build();
    let frames = &built.cx.frame;
    let root = frames.root.plan();
    for r in &data.rows {
        let class = Class::from_key(&r.class).unwrap_or_else(|| panic!("{r:?}: no class"));
        assert!(COPIED.contains(&class), "{r:?}: not a copied class");
        let t = TowerKey::from_key(&r.tower).unwrap_or_else(|| panic!("{r:?}: no tower"));
        let form = &built.forms[&t];
        let axis = angle_of(frames, form.centre);
        let offsets: Vec<f64> = form
            .collar_outline
            .iter()
            .flatten()
            .map(|p| wrap(angle_of(frames, *p) - axis))
            .collect();
        let (lo, hi) = offsets
            .iter()
            .fold((f64::INFINITY, f64::NEG_INFINITY), |(a, b), o| (a.min(*o), b.max(*o)));
        let at = Vec2::new(r.centre[0], r.centre[1]);
        let off = wrap(angle_of(frames, at) - axis);
        assert!(
            (lo..=hi).contains(&off) && (at - root).length() < (form.centre - root).length(),
            "{r:?}: outside {}'s drum sector ({off:.3} degrees off its axis, {lo:.3} to {hi:.3})",
            t.key()
        );
    }
    let folder = repo.join(PAGES);
    if page_shas(&folder) == data.pages {
        assert_eq!(
            select(&folder, reach(&kit), joint_tol(&kit)),
            data.rows,
            "the selection on the recorded pages differs from {DATA_FILE}"
        );
    } else {
        panic!("the committed pages differ from the ones {DATA_FILE} was cut from: re-extract with `{EXTRACT}`");
    }
    let ik = InterfaceKit::from_kit(&kit).unwrap();
    for t in ALL {
        let inputs = Inputs {
            frames,
            form: &built.forms[&t],
            joint: &built.joints[&t],
            spec: &built.specs[&t],
            values: &built.cx.spec_values[&t].value,
            kit: ik,
        };
        let out = interface(t, &inputs).unwrap();
        for class in COPIED {
            let want: Vec<&CopiedRow> = data
                .rows
                .iter()
                .filter(|r| r.tower == t.key() && r.class == class.as_str())
                .collect();
            let got = out.rows.rows.get(&class.element(t)).map_or(&[][..], Vec::as_slice);
            assert_eq!(got.len(), want.len(), "{t:?} {class}: emitted rows against the file's");
            for (g, w) in got.iter().zip(&want) {
                let part = &g.part;
                assert_eq!(part.shape.name(), w.shape, "{t:?} {class}: shape");
                assert_eq!(part.centre.to_array(), w.centre, "{t:?} {class}: centre");
                assert_eq!(part.size.to_array(), w.size, "{t:?} {class}: size");
                assert_eq!(part.angles, w.angles, "{t:?} {class}: angles");
                assert_eq!(part.finish.to_string(), w.finish, "{t:?} {class}: finish");
                assert_eq!(g.flags, w.row_flags(), "{t:?} {class}: flags");
            }
            println!("{} {class}: {} rows", t.key(), got.len());
        }
    }
}
