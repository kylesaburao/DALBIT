//! The interface band's copied landing rows (brief 64 item 27, "Copy landing pieces"; `ground::interface::copied`):
//! the extractor that cuts them from the pages committed at its source, and the tests that hold them.
//!
//! **The extractor** (`write_interface_rows`, ignored; run by hand from `tools/rs`):
//! `CARGO_BUILD_JOBS=2 cargo test -p seoul-facades --test interface_copied -- --ignored write_interface_rows`.
//! It reads the Towers, Roof and Stadium pages committed at its source (`RECORDED_SOURCE`, towerfix2, the last Python
//! Towers pages: the Rust pages replaced them at brief 64's turn) through `seoul_core::decode::read_section` and writes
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
//! A landed row reaching more than `LANDING_SLACK` past its landers' band is trimmed to the band (the module doc of
//! `ground::interface::copied`).
//!
//! **The test** (`the_copied_rows_are_the_landing_pieces`): every copied row is of a copied class, a landed row stays
//! within `LANDING_SLACK` of its landing band, and every row lies in its tower's drum sector (its centre inside the
//! angle the tower's collar spans from the drum's root, and nearer the root than the tower's centre); and the band
//! emits exactly the file's rows, values and flags. Beside the extractor, run by hand
//! (`the_rows_equal_the_recorded_pages`, ignored): the extractor's selection on the source's pages equals the file row
//! for row (so no other row is in it), and the file records those pages' sha256.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod interface_support;

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

use geom::gjk::distance;
use geom::solid::Prism;
use geom::{Milli, Vec3};
use geom::{Solid, Vec2};
use kit::Kit;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_TOL_PATH};
use seoul_core::decode::read_section;
use seoul_core::element::ElementRows;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::geometry::{corners, frame, solid_of};
use seoul_core::rows::{Part, Shape};
use seoul_facades::ground::interface::copied::LANDING_SLACK;
use seoul_facades::ground::interface::copied::{CopiedRow, CopiedRows, DATA_FILE, PageSha, copied};
use seoul_facades::ground::interface::{COPIED, Class, Inputs, InterfaceKit, NECK_GLASS, interface};
use seoul_facades::lower::limits::EPS;
use seoul_facades::lower::section::{cut, hull};
use seoul_facades::lower::solid::{Plane, extrude};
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

/// The commit whose committed pages the data file is cut from: towerfix2, the last Python Towers pages (the Rust pages
/// replaced them at brief 64's turn, so the pages committed now are not the copy's source).
const RECORDED_SOURCE: &str = "f88c36a12";

/// A fresh folder holding the Towers, Roof and Stadium page files committed at `git_ref` (each section's module and its
/// numbered pages, [`page_shas`]' files), written from `git show`.
fn pages_at(git_ref: &str) -> PathBuf {
    let repo = repo();
    let git = |args: &[&str]| {
        let out = std::process::Command::new("git")
            .args(args)
            .current_dir(&repo)
            .output()
            .unwrap();
        assert!(
            out.status.success(),
            "git {args:?}: {}",
            String::from_utf8_lossy(&out.stderr)
        );
        out.stdout
    };
    let folder = std::env::temp_dir().join(format!("interface_copied-{git_ref}-{}", std::process::id()));
    std::fs::create_dir_all(&folder).unwrap();
    let listing = String::from_utf8(git(&["ls-tree", "--name-only", &format!("{git_ref}:{PAGES}")])).unwrap();
    for name in listing.lines() {
        let page = [TOWERS, ROOF, STADIUM].iter().any(|section| {
            name.strip_prefix(&format!("{PAGE_PREFIX}{section}"))
                .and_then(|n| n.strip_suffix(PAGE_EXT))
                .is_some_and(|n| n.is_empty() || n.parse::<u32>().is_ok())
        });
        if page {
            std::fs::write(folder.join(name), git(&["show", &format!("{git_ref}:{PAGES}/{name}")])).unwrap();
        }
    }
    folder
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

/// A row's solid, its bounding ball (centre, radius) for a quick reject, and its z extent.
struct Shaped {
    solid: Solid,
    centre: [f64; 3],
    radius: f64,
    z: [f64; 2],
}

/// A part's z extent, from its corners.
fn z_extent(p: &Part) -> [f64; 2] {
    corners(p)
        .iter()
        .fold([f64::INFINITY, f64::NEG_INFINITY], |[lo, hi], c| {
            [lo.min(c.z), hi.max(c.z)]
        })
}

fn shaped(p: &Part) -> Shaped {
    let s = p.size_f64();
    Shaped {
        solid: solid_of(p).unwrap(),
        centre: p.centre_f64(),
        radius: s.iter().map(|v| v * v).sum::<f64>().sqrt() / 2.0,
        z: z_extent(p),
    }
}

fn within(a: &Shaped, b: &Shaped, reach: f64) -> bool {
    let d = (0..3).map(|k| (a.centre[k] - b.centre[k]).powi(2)).sum::<f64>().sqrt();
    d <= a.radius + b.radius + reach && distance(&a.solid, &b.solid).unwrap() <= reach
}

/// The union of two bands (`None` the empty band).
fn union(a: Option<[f64; 2]>, b: [f64; 2]) -> Option<[f64; 2]> {
    Some(a.map_or(b, |a| [a[0].min(b[0]), a[1].max(b[1])]))
}

/// The landers, each with its kind's class.
struct Landers {
    tie: Vec<Shaped>,
    roof: Vec<Shaped>,
    plate: Shaped,
}

impl Landers {
    /// The band of every lander touching `s` (each lander's z extent widened by `reach`), and the class of the first
    /// kind that touches it (seat patch, tie shoe, roof seat).
    fn touching(&self, s: &Shaped, needle: bool, reach: f64) -> (Option<[f64; 2]>, Option<Class>) {
        let mut band = None;
        let mut class = None;
        let plate = needle.then_some(&self.plate);
        let kinds = [
            (Class::SeatPatch, plate.into_iter().collect::<Vec<_>>()),
            (Class::TieShoe, self.tie.iter().collect()),
            (Class::RoofSeat, self.roof.iter().collect()),
        ];
        for (kind, landers) in kinds {
            for l in landers.into_iter().filter(|l| within(s, l, reach)) {
                band = union(band, [l.z[0] - reach, l.z[1] + reach]);
                class = class.or(Some(kind));
            }
        }
        (band, class)
    }
}

/// The extractor's selection on the pages in `folder` (module doc); `tol` is `Kit.Detail.JOINT_TOL`.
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
    let (x, y) = SEAT_PLATE_AT;
    let half = reach / 2.0;
    let square = [
        Vec2::new(x - half, y - half),
        Vec2::new(x + half, y - half),
        Vec2::new(x + half, y + half),
        Vec2::new(x - half, y + half),
    ];
    let all = Landers {
        tie: landers(&stadium.rows, &TIE_LANDERS),
        roof: landers(&roof.rows, &ROOF_LANDERS),
        plate: Shaped {
            solid: Solid::Prism(Prism::new(&square, SEAT_PLATE_Z.0, SEAT_PLATE_Z.1).unwrap()),
            centre: [x, y, (SEAT_PLATE_Z.0 + SEAT_PLATE_Z.1) / 2.0],
            radius: (SEAT_PLATE_Z.1 - SEAT_PLATE_Z.0) / 2.0 + reach,
            z: [SEAT_PLATE_Z.0, SEAT_PLATE_Z.1],
        },
    };
    let rows = &towers.rows;
    let law = law_rows(rows, tol);
    let tower_of = |p: &Part| TowerKey::from_key(meta(rows, p).2.split(PLACEMENT_SEP).next().unwrap_or_default());
    // Each fin a tie plate lands on, with the band of every lander touching any of its rows.
    let mut fins: BTreeMap<String, (bool, Option<[f64; 2]>)> = BTreeMap::new();
    for p in rows.parts.iter().filter(|p| meta(rows, p).0 == FIN_COMPONENT) {
        let s = shaped(p);
        let (band, _) = all.touching(&s, tower_of(p) == Some(TowerKey::Needle), reach);
        let tied = all.tie.iter().any(|l| within(&s, l, reach));
        let fin = fins.entry(meta(rows, p).1).or_insert((false, None));
        fin.0 |= tied;
        if let Some(b) = band {
            fin.1 = union(fin.1, b);
        }
    }
    let mut out = Vec::new();
    for (i, p) in rows.parts.iter().enumerate() {
        let (component, source, _) = meta(rows, p);
        let Some(t) = tower_of(p) else {
            continue;
        };
        if law.contains(&i) {
            continue;
        }
        let by_component = Class::from_key(&component)
            .filter(|c| COPIED.contains(c))
            .filter(|c| *c != Class::NeckRoof || NECK_ROOF_TOWERS.contains(&t));
        let (class, band) = match by_component {
            Some(c) => (c, None),
            None => match fins
                .get(&source)
                .filter(|(tied, _)| component == FIN_COMPONENT && *tied)
            {
                Some((_, band)) => (Class::FinStub, *band),
                None => match all.touching(&shaped(p), t == TowerKey::Needle, reach) {
                    (band, Some(c)) => (c, band),
                    (_, None) => continue,
                },
            },
        };
        let row = CopiedRow {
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
            band,
            cut_from: None,
        };
        let z = z_extent(p);
        match band {
            Some(b) if z[0] < b[0] - LANDING_SLACK || z[1] > b[1] + LANDING_SLACK => out.extend(trim(p, &row, b, tol)),
            _ => out.push(row),
        }
    }
    out
}

/// `row` (the page row `p`) trimmed to the band `b` (the module doc of `ground::interface::copied`): its section square
/// to a horizontal axis of its own (a wedge's run, a box's first level axis) clipped to the band's heights, cut into
/// rectangles and right triangles (missing it by at most `tol`, `Kit.Detail.JOINT_TOL`) and run along that axis, each
/// piece a row of `row`'s values.
fn trim(p: &Part, row: &CopiedRow, b: [f64; 2], tol: f64) -> Vec<CopiedRow> {
    let f = frame(p);
    let axes = f.axes();
    let size = p.size_f64();
    let k = (0..3)
        .find(|&k| axes[k].z.abs() <= EPS && (p.shape != Shape::Wedge || k == 0))
        .unwrap_or_else(|| panic!("{}: no level axis to run its section along", row.source));
    let n = axes[k];
    let plane = Plane {
        origin: f.position,
        e1: Vec3::Z.cross(n),
        e2: Vec3::Z,
        normal: n,
    };
    let section = hull(&corners(p).iter().map(|c| plane.local(*c)).collect::<Vec<_>>());
    let (lo, hi) = (b[0] - f.position.z, b[1] - f.position.z);
    let clipped = clip_y(&clip_y(&section, lo, true), hi, false);
    let cut = cut(&clipped);
    assert!(
        cut.gap <= tol,
        "{}: its trimmed section cuts with a gap {}",
        row.source,
        cut.gap
    );
    let z = z_extent(p);
    extrude(&plane, &cut, [-size[k] / 2.0, size[k] / 2.0])
        .into_iter()
        .map(|s| CopiedRow {
            shape: s.shape.name().to_owned(),
            centre: s.centre.to_array().map(round_milli),
            size: s.size.map(round_milli),
            angles: s.angles().map(round_milli),
            cut_from: Some(z),
            ..row.clone()
        })
        .collect()
}

/// A value on the page's lattice (thousandths, as the pages write them).
fn round_milli(v: f64) -> f64 {
    Milli::from_f64(v).unwrap().to_f64()
}

/// The part of the convex polygon `poly` (section coordinates) at or above `y` (`keep_above`), or at or below it.
fn clip_y(poly: &[Vec2], y: f64, keep_above: bool) -> Vec<Vec2> {
    let inside = |p: Vec2| if keep_above { p.y >= y } else { p.y <= y };
    let mut out = Vec::new();
    for i in 0..poly.len() {
        let (a, c) = (poly[i], poly[(i + 1) % poly.len()]);
        if inside(a) {
            out.push(a);
        }
        if inside(a) != inside(c) {
            let t = (y - a.y) / (c.y - a.y);
            out.push(Vec2::new(a.x + (c.x - a.x) * t, y));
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
    let folder = pages_at(RECORDED_SOURCE);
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
        let landed = [Class::FinStub, Class::SeatPatch, Class::TieShoe, Class::RoofSeat].contains(&class);
        assert_eq!(r.band.is_some(), landed, "{r:?}: a landing band only on a landed class");
        if let Some(b) = r.band {
            let z = z_extent(&r.part().unwrap());
            assert!(
                z[0] >= b[0] - LANDING_SLACK && z[1] <= b[1] + LANDING_SLACK,
                "{r:?}: reaches {z:?}, past its landing band {b:?} by more than LANDING_SLACK"
            );
        }
        let at = Vec2::new(r.centre[0], r.centre[1]);
        let off = wrap(angle_of(frames, at) - axis);
        assert!(
            (lo..=hi).contains(&off) && (at - root).length() < (form.centre - root).length(),
            "{r:?}: outside {}'s drum sector ({off:.3} degrees off its axis, {lo:.3} to {hi:.3})",
            t.key()
        );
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

/// The data file against its source, run by hand
/// (`cargo test -p seoul-facades --test interface_copied -- --ignored the_rows_equal_the_recorded_pages`): the
/// extractor's selection on the pages committed at [`RECORDED_SOURCE`] equals the file row for row (so no other row is
/// in it), and the file records those pages' sha256. It reads the pages through git, since the Python Towers pages were
/// replaced by the Rust ones at brief 64's turn.
#[test]
#[ignore]
fn the_rows_equal_the_recorded_pages() {
    let kit = Kit::load(&repo()).unwrap();
    let data = copied().unwrap();
    let folder = pages_at(RECORDED_SOURCE);
    let got = select(&folder, reach(&kit), joint_tol(&kit));
    for (k, (g, w)) in got.iter().zip(&data.rows).enumerate() {
        if g != w {
            println!("row {k}: selected {g:?}\n  file {w:?}");
        }
    }
    println!("selected {} rows, the file {}", got.len(), data.rows.len());
    println!("shas at {RECORDED_SOURCE}: {:?}", page_shas(&folder));
    assert_eq!(
        got, data.rows,
        "the selection on {RECORDED_SOURCE}'s pages differs from {DATA_FILE}: re-extract with `{EXTRACT}`"
    );
    assert_eq!(
        page_shas(&folder),
        data.pages,
        "{DATA_FILE} records other pages than {RECORDED_SOURCE}'s"
    );
}
