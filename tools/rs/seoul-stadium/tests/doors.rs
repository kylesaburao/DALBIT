//! The tower joints' closure on the committed Stadium pages (brief 64 items 30.1 and 34.4):
//! - the port: a doored exit's frame runs and doors (`_run`, `_doors`, `seoul_stadium_parts.prism` with its oblique
//!   branch), built for Exit01 with the values the Python gave it, are rows of the committed Exit01 model;
//! - the pages: the closure appends only (every existing row, the other keys and pages unchanged), a second run gives
//!   the same bytes, and the run's checks all pass;
//! - the keep-outs: every closure part stays inside the glazing's outer face (`FIN_R0`, where b6's passage and the
//!   housed rig columns' casings start), between the threshold's top and the head bar's underside, and clear of the
//!   joints' existing pieces; the closed leaves stay inside the glazing's inner polygon.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::path::PathBuf;

use geom::Vec3;
use seoul_core::consts::stadium::{EXIT_CLEAR, FIN_R0, OPENING_FRAME, exit_deg};
use seoul_core::decode::DecodedSection;
use seoul_core::finishes::Finishes;
use seoul_core::rows::geometry::{corners, solid_of};
use seoul_core::rows::writer::ElementWriter;
use seoul_core::rows::{AttrValue, Part, Ref};
use seoul_core::tolerance::{COPLANAR_TOL_PATH, OVERLAP_TOL};
use seoul_core::{ElementRows, Frames};
use seoul_stadium::doors::append::{append, strings_of};
use seoul_stadium::doors::closure::{Out, full, glass, oak, pane, run};
use seoul_stadium::doors::page::{Pages, strip};
use seoul_stadium::doors::spec::{
    EXIT_HEAD, JOINT_HEAD, LEAF_LAP, LEAF_T, Opening, Posts, SIGN_W, THRESHOLD_PROUD, exit_park, inner_apothem, joints,
};
use seoul_stadium::doors::{PAGES_DIR, build, checks, compacted, element_id, leaves};
use seoul_stadium::names::doors::{CLOSED_PIVOT, LEAF, LEAVES_PER_ENTRANCE, OPENINGS_PER_JOINT};

/// `TRANSOM_H` (`studio/context/seoul_stadium_entrances.py:127`): the doored exits' transom bar.
const TRANSOM_H: f64 = 0.15;
/// `SIGN_H` (`:150`): the doored exits' sign panel in the transom.
const SIGN_H: f64 = 0.35;
/// Exit01's number.
const EXIT01: usize = 1;
/// The radius the gate check runs at here: Kit's, read as the binary reads it.
const RADIUS: [&str; 2] = checks::RADIUS_PATH;

fn root() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn frames() -> Frames {
    Frames::load(&root()).unwrap()
}

fn finishes() -> Finishes {
    Finishes::load(&root()).unwrap()
}

fn committed() -> Pages {
    Pages::read(&root().join(PAGES_DIR)).unwrap()
}

/// The closure on `pages`: built against their models, their own closure rows off, the new rows on.
fn closed(pages: &Pages) -> (Pages, ElementRows) {
    let d = pages.decode().unwrap();
    let model_of = |n: &str| {
        d.rows
            .models
            .iter()
            .position(|m| m.name == n)
            .and_then(|i| u32::try_from(i + 1).ok())
    };
    let rows = compacted(&build(&frames(), &model_of).unwrap(), &finishes()).unwrap();
    let mut out = pages.clone();
    strip(&mut out, &strings_of(&rows)).unwrap();
    append(&mut out, &rows).unwrap();
    (out, rows)
}

/// A part's look as a comparable key: shape, centre, size, angles, finish, flags.
fn key(p: &Part) -> String {
    format!(
        "{:?} {:?} {:?} {:?} {} {}",
        p.shape,
        p.centre,
        p.size,
        p.angles,
        p.finish.as_str(),
        p.flags.as_str()
    )
}

#[test]
fn exit01_frame_and_doors_are_its_committed_rows() {
    let ctx = frames();
    let d = committed().decode().unwrap();
    let model = d.rows.models.iter().position(|m| m.name == "Exit01").unwrap() + 1;
    let theirs: BTreeSet<String> = d
        .rows
        .parts
        .iter()
        .filter(|p| p.model == Ref::Local(u32::try_from(model).unwrap()))
        .map(key)
        .collect();
    let op = Opening {
        key: "Exit01".to_owned(),
        theta: exit_deg(EXIT01),
        clear: EXIT_CLEAR,
        door_head: EXIT_HEAD,
        park: exit_park(&ctx),
        one_side: None,
        posts: Posts::Both,
        signed: false,
    };
    let mut w = ElementWriter::new(element_id().unwrap());
    let meta = w.meta("house.stadium.test.001", "stadium", "test", "Exit01").unwrap();
    let mut o = Out {
        w: &mut w,
        ctx: &ctx,
        model: Ref::None,
        meta,
    };
    let (h, f, t) = (EXIT_CLEAR / 2.0, OPENING_FRAME, op.theta);
    let (half, top) = (h + f, JOINT_HEAD);
    let (panel0, panel1) = (EXIT_HEAD + TRANSOM_H, EXIT_HEAD + TRANSOM_H + SIGN_H);
    run(&mut o, t, (-half, -h), (0.0, top), oak(), None).unwrap();
    run(&mut o, t, (h, half), (0.0, top), oak(), None).unwrap();
    run(&mut o, t, (-h, h), (EXIT_HEAD, panel0), oak(), None).unwrap();
    run(&mut o, t, (-h, -SIGN_W / 2.0), (panel0, panel1), glass(false), None).unwrap();
    run(&mut o, t, (SIGN_W / 2.0, h), (panel0, panel1), glass(false), None).unwrap();
    run(&mut o, t, (-h, h), (panel1, top - f), glass(true), None).unwrap();
    run(&mut o, t, (-h, h), (top - f, top), oak(), None).unwrap();
    leaves::doors(&mut o, &op, &Ref::None).unwrap();
    let ours = compacted(&w.finish(), &finishes()).unwrap();
    let missing: Vec<String> = ours.parts.iter().map(key).filter(|k| !theirs.contains(k)).collect();
    assert!(
        missing.is_empty(),
        "{} of our Exit01 rows aren't committed, {:#?}",
        missing.len(),
        missing
    );
    assert_eq!(
        ours.parts.len(),
        55,
        "6 posts, 5 transom, 8 + 8 glass, 1 mullion, 5 head, 22 doors"
    );
    let _ = (full(), pane());
}

#[test]
fn the_closure_appends_only_twice_the_same_and_passes_its_checks() {
    let ctx = frames();
    let pages = committed();
    let (once, rows) = closed(&pages);
    let (twice, _) = closed(&once);
    assert_eq!(
        once.texts().unwrap(),
        twice.texts().unwrap(),
        "a second run changes the pages"
    );
    let mut base = pages.clone();
    strip(&mut base, &strings_of(&rows)).unwrap();
    let (b, o) = (base.decode().unwrap(), once.decode().unwrap());
    assert!(o.rows.models.starts_with(&b.rows.models));
    assert!(o.rows.parts.starts_with(&b.rows.parts));
    assert!(o.rows.meta.starts_with(&b.rows.meta));
    assert_eq!(o.rows.models.len() - b.rows.models.len(), rows.models.len());
    assert_eq!(o.rows.parts.len() - b.rows.parts.len(), rows.parts.len());
    assert_eq!(
        format!("{:?}{:?}", b.before, b.after),
        format!("{:?}{:?}", o.before, o.after)
    );
    let (bt, ot) = (base.texts().unwrap(), once.texts().unwrap());
    let changed = bt.iter().zip(&ot).filter(|(a, b)| a != b).count();
    assert_eq!(changed, 2, "only the section module and the Parts page change");
    let radius = kit::Kit::load(&root()).unwrap().number(&RADIUS).unwrap();
    let section = bt[0].1.as_str();
    let outs = checks::outcomes(&once, section, &ctx, radius, &joints(&ctx).unwrap()).unwrap();
    let failed: Vec<_> = outs.iter().filter(|o| !o.passed).collect();
    assert!(failed.is_empty(), "{failed:?}");
    let openings = joints(&ctx).unwrap().len() * OPENINGS_PER_JOINT;
    assert_eq!(
        outs.len(),
        openings * 2 + checks::SHOW_KEYS.len(),
        "two checks per opening and the show keys"
    );
}

#[test]
fn a_parseable_extra_newline_is_not_byte_parity() {
    let original = committed();
    let folder = std::path::Path::new(env!("CARGO_TARGET_TMPDIR")).join("stadium-newline");
    std::fs::create_dir_all(&folder).unwrap();
    for module in &original.modules {
        let path = folder.join(module.path.file_name().unwrap());
        std::fs::write(path, format!("{}\n", module.original)).unwrap();
    }
    let drifted = Pages::read(&folder).unwrap();
    for (module, (_, text)) in drifted.modules.iter().zip(drifted.texts().unwrap()) {
        assert_ne!(module.original.as_ref(), text);
    }
}

/// The parts the closure wrote on a decoded page (its last `n`).
fn tail(d: &DecodedSection, n: usize) -> &[Part] {
    &d.rows.parts[d.rows.parts.len() - n..]
}

#[test]
fn the_closure_keeps_out_of_the_passage_and_every_stadium_part() {
    let ctx = frames();
    let pages = committed();
    let (once, rows) = closed(&pages);
    let d = once.decode().unwrap();
    let ours = tail(&d, rows.parts.len());
    let root_xy = ctx.xy(0.0, 0.0);
    let (z0, z1) = (ctx.z(THRESHOLD_PROUD), ctx.z(JOINT_HEAD - OPENING_FRAME));
    let seam = ctx.studs(FIN_R0);
    for p in ours {
        for c in corners(p) {
            let r = ((c.x - root_xy.x).powi(2) + (c.y - root_xy.y).powi(2)).sqrt();
            assert!(
                r <= seam + OVERLAP_TOL,
                "a closure corner {r:.4} studs out, past the seam {seam:.4}"
            );
            assert!(
                c.z >= z0 - OVERLAP_TOL && c.z <= z1 + OVERLAP_TOL,
                "a closure corner at z {:.4}",
                c.z
            );
        }
    }
    // the Stadium overlap engine's tolerance, PENETRATION_TOL = Kit.Detail.COPLANAR_TOL
    let tol = kit::Kit::load(&root()).unwrap().number(&COPLANAR_TOL_PATH).unwrap();
    let boxed = |p: &Part| {
        let cs = corners(p);
        let lo = cs
            .iter()
            .fold(Vec3::new(f64::MAX, f64::MAX, f64::MAX), |a, c| a.min(*c));
        let hi = cs
            .iter()
            .fold(Vec3::new(f64::MIN, f64::MIN, f64::MIN), |a, c| a.max(*c));
        (lo, hi)
    };
    let near = |a: &(Vec3, Vec3), b: &(Vec3, Vec3)| {
        a.0.x <= b.1.x + tol
            && b.0.x <= a.1.x + tol
            && a.0.y <= b.1.y + tol
            && b.0.y <= a.1.y + tol
            && a.0.z <= b.1.z + tol
            && b.0.z <= a.1.z + tol
    };
    let all = &d.rows.parts;
    let first_ours = all.len() - ours.len();
    let boxes: Vec<(Vec3, Vec3)> = all.iter().map(boxed).collect();
    let mut checked = 0;
    for (i, p) in ours.iter().enumerate() {
        let a = solid_of(p).unwrap();
        let mine = first_ours + i;
        for (j, q) in all
            .iter()
            .enumerate()
            .filter(|(j, _)| *j != mine && (*j < first_ours || *j > mine))
        {
            if !near(&boxes[mine], &boxes[j]) {
                continue;
            }
            checked += 1;
            let hit = geom::sat::overlap_solids(&a, &solid_of(q).unwrap(), tol).unwrap();
            let depth = hit.map(|h| h.depth);
            assert!(
                hit.is_none(),
                "a closure part at {:?} enters part {} at {:?} by {depth:?}",
                p.centre,
                j + 1,
                q.centre
            );
        }
    }
    assert!(checked > 0);
}

#[test]
fn closed_leaves_stay_inside_the_glazing() {
    let ctx = frames();
    let (once, _) = closed(&committed());
    let d = once.decode().unwrap();
    let root_xy = ctx.xy(0.0, 0.0);
    let limit = ctx.studs(inner_apothem());
    let (lw, depth) = (ctx.studs(EXIT_CLEAR / 4.0 + LEAF_LAP), ctx.studs(LEAF_T));
    let mut n = 0;
    for m in d.rows.models.iter().filter(|m| m.name == LEAF) {
        let Some((_, AttrValue::CFrame(f))) = m.attrs.iter().find(|(k, _)| k == CLOSED_PIVOT) else {
            panic!("a leaf without its ClosedPivot");
        };
        let (c, yaw) = (
            Vec3::new(f.0[0].to_f64(), f.0[1].to_f64(), 0.0),
            f.0[3].to_f64().to_radians(),
        );
        let (u, v) = ((yaw.cos(), yaw.sin()), (-yaw.sin(), yaw.cos()));
        for (a, b) in [(-1.0, -1.0), (-1.0, 1.0), (1.0, -1.0), (1.0, 1.0)] {
            let x = c.x + a * lw / 2.0 * u.0 + b * depth / 2.0 * v.0 - root_xy.x;
            let y = c.y + a * lw / 2.0 * u.1 + b * depth / 2.0 * v.1 - root_xy.y;
            assert!(
                x.hypot(y) < limit,
                "a closed leaf corner {:.4} out, past {limit:.4}",
                x.hypot(y)
            );
        }
        n += 1;
    }
    assert_eq!(
        n,
        joints(&ctx).unwrap().len() * OPENINGS_PER_JOINT * LEAVES_PER_ENTRANCE
    );
}
