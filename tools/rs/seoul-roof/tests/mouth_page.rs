//! The mouths' ends and trim (package RF) against the committed Roof page (`studio/context/SeoulPlanRoof*.luau`, read
//! through `seoul_core::decode`). Each mouth (the arrival's too) is laid from the edges oracle's Shell
//! (`tests/fixtures/edges.json`'s seats) and its rows written as its node writes them; then, per mouth model:
//! - page parity by component: the rows of each component, in row order, equal the page's at its 3 places (shape,
//!   centre, size, angles), and the trim read from the page's rows (`edges::trim::trim`) has the same beam rows by
//!   component, the same strips, fills and housings, and the same Soffit-lit strips;
//! - the end-face invariant: each end's face ([`MouthEnd::face`]) lies on its end plate's outer face, the centre of the
//!   page's end-plate row's face away from the beam, or at a meeting end on the middle of its level wedge's vertical
//!   leg, the centre of the page's springer row there, at the level station's height; each within `FIT_TOL`, a
//!   position read back from the rows.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod edges_dump;
mod support;

use std::collections::BTreeMap;
use std::fs;
use std::path::Path;

use geom::Vec3;
use kit::Kit;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_ASPECT_PATH, JOINT_SECTION_PATH, JOINT_TOL_PATH};
use seoul_core::decode::read_section;
use seoul_core::facts::mouth::{EndRole, MouthEnd, MouthTrim};
use seoul_core::oracle::{self, OracleInput};
use seoul_core::rows::Part;
use seoul_core::rows::geometry::corners;
use seoul_core::rows::value::Ref;
use seoul_core::rows::writer::ElementWriter;
use seoul_core::tolerance::COPLANAR_TOL_PATH;
use seoul_core::{ElementId, ElementRows};
use seoul_roof::edges::arrival::arrival;
use seoul_roof::edges::consts::{EdgeKit, FIT_TOL, KIT_PATHS};
use seoul_roof::edges::emit::{Beam, beam_rows, model, sid};
use seoul_roof::edges::mouth::{Mouth, mouth};
use seoul_roof::edges::{trim, wall_shoes};
use seoul_roof::names::ids;
use seoul_roof::names::kinds::MOUTH;
use seoul_roof::names::rows::{component, source};
use seoul_roofshell::ShellEval;
use serde_json::Value;

/// The edges oracle's dump: its seats make the Shell.
const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/edges.json");
/// The fixture's name in a STALE line.
const NAME: &str = "edges";
/// The repo inputs the mouths read beside the dump: the Kit values of [`EdgeKit`].
const INPUTS: [OracleInput; 5] = [
    OracleInput::Kit(&JOINT_TOL_PATH),
    OracleInput::Kit(&COPLANAR_SET_PATH),
    OracleInput::Kit(&JOINT_SECTION_PATH),
    OracleInput::Kit(&JOINT_ASPECT_PATH),
    OracleInput::Kit(&COPLANAR_TOL_PATH),
];
/// The Roof's section key.
const ROOF: &str = "Roof";
/// The pages' folder under the repo.
const PAGES: &str = "studio/context";

fn kit() -> EdgeKit {
    let k = Kit::load(&support::repo()).unwrap();
    let [joint_tol, coplanar_set, joint_section, joint_aspect, coplanar_tol] = KIT_PATHS.map(|p| k.number(p).unwrap());
    EdgeKit {
        joint_tol,
        coplanar_set,
        joint_section,
        joint_aspect,
        coplanar_tol,
    }
}

/// A mouth laid from the oracle's Shell, its rows as its node writes them (the arrival's return in its own model).
struct Laid {
    m: Mouth,
    rows: ElementRows,
}

fn laid(d: &Value, kit: &EdgeKit) -> Vec<Laid> {
    let s = edges_dump::shell(d);
    let shoes = wall_shoes();
    (0..s.seats.len())
        .map(|k| {
            let mut w = ElementWriter::new(ElementId::new(format!("seoul.roof.mouth.k{k}")).unwrap());
            let m = if s.return_edge(k).is_some() {
                let (m, r) = arrival(&s, k, &shoes, kit).unwrap();
                let at_m = model(&mut w, &m.name, sid(source::MOUTH_EDGE, k).unwrap()).unwrap();
                let at_r = model(&mut w, &r.name, sid(source::RETURN_EDGE, k).unwrap()).unwrap();
                beam_rows(&mut w, &at_m, &Beam::from(&m), kit).unwrap();
                beam_rows(&mut w, &at_r, &Beam::from(&r), kit).unwrap();
                m
            } else {
                let m = mouth(&s, k, &shoes, kit).unwrap();
                let at = model(&mut w, &m.name, sid(source::MOUTH_EDGE, k).unwrap()).unwrap();
                beam_rows(&mut w, &at, &Beam::from(&m), kit).unwrap();
                m
            };
            Laid { m, rows: w.finish() }
        })
        .collect()
}

/// A model's rows by component, each in row order.
fn by_component<'a>(rows: &'a ElementRows, name: &str) -> BTreeMap<String, Vec<&'a Part>> {
    let at = rows.models.iter().position(|m| m.name == name).unwrap();
    let mine = Ref::Local(u32::try_from(at + 1).unwrap());
    let mut out: BTreeMap<String, Vec<&Part>> = BTreeMap::new();
    for p in rows.parts.iter().filter(|p| p.model == mine) {
        let comp = rows.meta[p.meta as usize - 1].component.clone();
        out.entry(comp).or_default().push(p);
    }
    out
}

/// What a row is on the page: its shape and its numbers at the page's 3 places.
fn key(p: &Part) -> (String, [i64; 9]) {
    let n: Vec<i64> = p.centre.iter().chain(&p.size).chain(&p.angles).map(|m| m.0).collect();
    (p.shape.name().to_owned(), n.try_into().unwrap())
}

/// The rows of each component that differ from the page's: (model, component, index, ours, page's).
type Misses = Vec<(String, String, usize, (String, [i64; 9]), (String, [i64; 9]))>;

fn compare_rows(name: &str, ours: &ElementRows, page: &ElementRows, misses: &mut Misses) {
    let (a, b) = (by_component(ours, name), by_component(page, name));
    assert_eq!(
        a.iter().map(|(c, r)| (c.clone(), r.len())).collect::<Vec<_>>(),
        b.iter().map(|(c, r)| (c.clone(), r.len())).collect::<Vec<_>>(),
        "{name}: rows by component"
    );
    for (comp, rows) in &a {
        for (i, (x, y)) in rows.iter().zip(&b[comp]).enumerate() {
            let (kx, ky) = (key(x), key(y));
            if kx != ky {
                misses.push((name.to_owned(), comp.clone(), i, kx, ky));
            }
        }
    }
}

fn trim_of(rows: &ElementRows, name: &str, k: u32, kit: &EdgeKit) -> MouthTrim {
    let owner = ids::roof(MOUTH, "page").unwrap();
    trim::trim(&owner, rows, name, k, kit).unwrap().trim
}

/// The beam rows' components, in the trim's order.
fn beam_components(rows: &ElementRows, t: &MouthTrim) -> Vec<String> {
    t.beam
        .iter()
        .map(|&i| rows.meta[rows.parts[i].meta as usize - 1].component.clone())
        .collect()
}

/// A row's centre.
fn centre_of(p: &Part) -> Vec3 {
    let [x, y, z] = p.centre_f64();
    Vec3::new(x, y, z)
}

/// The centres of a member row's two end faces (its local X ends).
fn end_faces(p: &Part) -> [Vec3; 2] {
    let c = corners(p);
    let mean = |s: &[Vec3]| s.iter().fold(Vec3::ZERO, |a, &q| a + q) * (1.0 / s.len() as f64);
    let half = c.len() / 2;
    [mean(&c[..half]), mean(&c[half..])]
}

/// How far `e`'s face stands from where the page's rows put it (module doc).
fn face_gap(e: &MouthEnd, dir: geom::Vec2, rows: &BTreeMap<String, Vec<&Part>>) -> f64 {
    match e.role {
        EndRole::Plate => rows[component::END_PLATE]
            .iter()
            .flat_map(|p| {
                let centre = centre_of(p);
                end_faces(p)
                    .into_iter()
                    .filter(move |f| (*f - centre).dot(Vec3::new(dir.x, dir.y, 0.0)) < 0.0)
            })
            .map(|f| (f - e.face).length())
            .fold(f64::INFINITY, f64::min),
        EndRole::Meet => rows[component::SPRINGER]
            .iter()
            .map(|p| (centre_of(p) - e.face).length())
            .fold(f64::INFINITY, f64::min),
    }
}

#[test]
fn the_mouths_ends_and_trim_match_the_page() {
    if !oracle::fresh(NAME, Path::new(FIXTURE), &support::repo(), &INPUTS).unwrap() {
        return;
    }
    let d: Value = serde_json::from_str(&fs::read_to_string(FIXTURE).unwrap()).unwrap();
    let kit = kit();
    let page = read_section(&support::repo().join(PAGES), ROOF).unwrap().rows;
    let mut misses = Misses::new();
    let mut meets = 0;
    let mut worst: f64 = 0.0;
    for l in laid(&d, &kit) {
        let name = l.m.name.as_str();
        let k = u32::try_from(l.m.k).unwrap();
        compare_rows(name, &l.rows, &page, &mut misses);
        let (ours, theirs) = (trim_of(&l.rows, name, k, &kit), trim_of(&page, name, k, &kit));
        assert_eq!(
            beam_components(&l.rows, &ours),
            beam_components(&page, &theirs),
            "{name}: beam rows"
        );
        assert_eq!(
            (ours.line.len(), ours.line_fill.len(), ours.housings.len()),
            (theirs.line.len(), theirs.line_fill.len(), theirs.housings.len()),
            "{name}: trim rows"
        );
        assert_eq!(ours.soffit_lit, theirs.soffit_lit, "{name}: Soffit-lit strips");
        let plan = l.m.plan().unwrap();
        let details = plan.end_details.as_ref().expect("a mouth's plan carries its ends");
        let rows = by_component(&page, name);
        for (e, frame_end) in details.iter().zip(&plan.ends) {
            let gap = face_gap(e, frame_end.dir, &rows);
            assert!(
                gap <= FIT_TOL,
                "{name} {:?} end: its face {gap} off the page's rows",
                e.role
            );
            if e.role == EndRole::Meet {
                // The level wedge's leg middle is at the level station's height; the rising wedge's is not.
                let dz = (e.face.z - plan.axis[1].z).abs();
                assert!(
                    dz <= FIT_TOL,
                    "{name}: the meeting end's face {dz} off its station's height"
                );
                meets += 1;
            }
            worst = worst.max(gap);
        }
        println!(
            "{name}: rows by component {:?}; beam {}, line {} ({} Soffit-lit), fills {}, housings {}",
            by_component(&l.rows, name)
                .iter()
                .map(|(c, r)| (c.as_str(), r.len()))
                .collect::<Vec<_>>(),
            ours.beam.len(),
            ours.line.len(),
            ours.soffit_lit.len(),
            ours.line_fill.len(),
            ours.housings.len()
        );
    }
    assert_eq!(meets, 1, "the arrival mouth's meeting end");
    println!("the end faces: the farthest {worst:e} off the page's rows");
    for m in &misses {
        println!(
            "  differs from the page: {} {}[{}]: ours {:?}, page {:?}",
            m.0, m.1, m.2, m.3, m.4
        );
    }
    assert!(misses.is_empty(), "{} mouth rows differ from the page", misses.len());
}
