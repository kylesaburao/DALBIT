//! The spines against the Python (package P9): the dump `oracle/dump_spines.py` writes (its header says how to run it),
//! the committed fixture ([`FIXTURE`]) or the dump `SEOUL_ORACLE_SPINES` names. The Shell is built from the dumped
//! seats; then per tower:
//! - the eased curve within the parity tolerance;
//! - rule A2: the Rust drop runs to convergence, so it equals the Python's three passes where those settled, and every
//!   chord stands at most `SPINE_OVER_S` over S but at the spring end, whose height is kept (the figures printed);
//! - rule A3 on the Python's `_under_s` points: the member rule's cut (`by_member`) with the same points, its cut point
//!   within `FIT_TOL` (the Python's bisection step); design decision 1 leaves NEEDLE's fin cut out (printed); the
//!   keep-off node's `fixture` keep-outs over all the tower's exposed members cut at least where the seat's band's
//!   members' do, and SKY GATE's collecting beam, over that band, cuts its spine (both ends printed);
//! - the spine rows and the crown's given the Python's shipped curves: every row's shape, finish, flags, Meta and model
//!   exactly, and its numbers on the lattice (the Python's floats rounded to thousandths) exactly.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

mod spines;

use geom::{Milli, Vec3};
use graph::NodeId;
use seoul_core::ElementRows;
use seoul_core::consts::roof_dims::RoofDims;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::Ref;
use seoul_roof::names::keepout::{FIXTURE as FIXTURE_CLASS, class};
use seoul_roof::primaries::band::seat_band;
use seoul_roof::primaries::keepoff::band_members;
use seoul_roof::spines::consts::{SPINE_OVER_S, SPINE_UNDER_AT};
use seoul_roof::spines::crown::crown;
use seoul_roof::spines::curve::{cut_end, eased, over_at_spring, plate, spine_curve, under_s};
use seoul_roof::spines::layout::layout;
use seoul_roof::spines::spine::spine;
use seoul_roof::spines::sweep::swept_overlap;
use seoul_roofshell::ShellEval;
use serde_json::Value;

use spines::{PARITY, arr, curve, dump, f, fixture_keep_outs, member, pts, repo, rules, shell};

/// The Python's names for which rule cut a shipped curve.
const CUT_FIN: &str = "fin";

fn close(what: &str, got: Vec3, want: Vec3, tol: f64) {
    let d = (got - want).length();
    assert!(
        d <= tol,
        "{what}: {got:?} against the Python's {want:?} ({d} over {tol})"
    );
}

#[test]
fn curves_match_the_python_under_the_rust_rules() {
    let Some(d) = dump() else { return };
    let sh = shell(&d);
    let mut rust_curves = Vec::new();
    for (i, c) in arr(&d["curves"]).iter().enumerate() {
        let seat = &sh.seats[i];
        let tower = seat.key;
        let section = seat.spine_section;
        let got = eased(&sh, i, section).unwrap();
        for (g, w) in got.iter().zip(pts(&c["eased"])) {
            close("eased", *g, w, PARITY);
        }
        let py_under = pts(&c["under"]);
        let under = under_s(&sh, i, &got, section).unwrap();
        let settled = f(&c["fourth_pass_drop"]) == 0.0;
        let (mut lower, mut higher) = (0.0_f64, 0.0_f64);
        for (g, w) in under.iter().zip(&py_under) {
            if settled {
                close("under S (the Python settled)", *g, *w, PARITY);
            }
            assert_eq!((g.x, g.y), (w.x, w.y), "{tower:?}: A2 moves points plumb only");
            lower = lower.max(w.z - g.z);
            higher = higher.max(g.z - w.z);
        }
        for (k, w) in under.windows(2).enumerate() {
            let (a, b) = (w[0], w[1]);
            let len = (b.plan() - a.plan()).length();
            let across = geom::Vec2::new(
                -(b.y - a.y) / len * section.w / 2.0,
                (b.x - a.x) / len * section.w / 2.0,
            );
            for t in SPINE_UNDER_AT.into_iter().filter(|&t| k > 0 || t > 0.0) {
                for side in [-1.0, 1.0] {
                    let p = a.plan() + (b.plan() - a.plan()) * t + across * side;
                    let over = a.z + (b.z - a.z) * t + section.h / 2.0 - sh.height(p).unwrap();
                    assert!(over <= SPINE_OVER_S, "{tower:?}: A2 leaves a chord {over} over S");
                }
            }
        }
        let spring = over_at_spring(&sh, &under, section).unwrap();
        println!(
            "spines oracle: {tower:?} A2 against the Python's three passes: at most {lower} lower, {higher} \
             higher; the spring end stands {spring} over S"
        );
        let owner = NodeId::new("seoul.roof.keepoff.test").unwrap();
        let members: Vec<_> = arr(&d["seats"][i]["tower_members"]).iter().map(member).collect();
        let keep = fixture_keep_outs(&owner, &members);
        let fixture = class(FIXTURE_CLASS).unwrap();
        let cut = cut_end(
            tower,
            &py_under,
            section,
            keep.as_slice(),
            std::slice::from_ref(&fixture),
        )
        .unwrap();
        let want = pts(&c["by_member"]);
        let got = cut.clone().unwrap_or_else(|| py_under.clone());
        assert_eq!(
            got.len(),
            want.len(),
            "{tower:?}: the member cut keeps the Python's points"
        );
        close("the cut point", got[0], want[0], RoofDims::FIT_TOL);
        let full = spine_curve(&sh, seat, keep.as_slice(), &fixture).unwrap();
        let in_band = band_members(&members, seat_band(seat.deck_z, section));
        let band_keep = fixture_keep_outs(&owner, &in_band);
        let band_only = spine_curve(&sh, seat, band_keep.as_slice(), &fixture).unwrap();
        assert!(
            full.points.len() <= band_only.points.len(),
            "{tower:?}: every exposed member's keep-out cuts the spine at least where the seat's band's members' do"
        );
        if tower == TowerKey::SkyGate {
            assert!(
                full.points.len() < band_only.points.len(),
                "SkyGate: its collecting beam, over the seat's band, cuts the spine"
            );
        }
        println!(
            "spines oracle: {tower:?} the spine's end with the seat's band's {} members' keep-outs {:?} ({} points), \
             with all {} exposed members' {:?} ({} points)",
            in_band.len(),
            band_only.spring,
            band_only.points.len(),
            members.len(),
            full.spring,
            full.points.len()
        );
        let own = cut_end(tower, &under, section, keep.as_slice(), std::slice::from_ref(&fixture)).unwrap();
        assert_eq!(
            full.points,
            own.clone().unwrap_or(under.clone()),
            "{tower:?}: the curve is A3 on A2"
        );
        assert_eq!(
            full.spring,
            if own.is_some() {
                full.points[0]
            } else {
                seat.spring.at_z(seat.deck_z - section.h / 2.0)
            }
        );
        let u = (full.points[full.points.len() - 1].plan() - full.points[0].plan())
            .normalise()
            .unwrap();
        for w in full.points.windows(2) {
            let start = plate(w[0], u, section).unwrap();
            for k in &keep {
                let fixed = geom::Prepared::new(k.solid()).unwrap();
                if let Some((lo, hi)) = swept_overlap(&start, w[1] - w[0], &fixed) {
                    assert!(
                        hi <= PARITY || lo >= 1.0 - PARITY,
                        "{tower:?}: A3 leaves a chord in a fixture keep-out"
                    );
                }
            }
        }
        rust_curves.push(full.clone());
        println!(
            "spines oracle: {tower:?} the member cut point lies {} from the Python's; the Rust curve keeps {} points",
            (got[0] - want[0]).length(),
            full.points.len()
        );
        for (g, w) in got.iter().zip(&want).skip(1) {
            close("the kept points", *g, *w, PARITY);
        }
        if c["cut"].as_str() == Some(CUT_FIN) {
            println!(
                "spines oracle: {tower:?} the Python cuts at a fin ({} points); decision 1 keeps {}",
                arr(&c["points"]).len(),
                want.len()
            );
        }
    }
    let rules = rules(&repo());
    for c in &rust_curves {
        let id = NodeId::new(format!("seoul.roof.spine.{}", c.tower.key())).unwrap();
        let out = spine(&id, c, sh.root, &rules).unwrap();
        println!(
            "spines oracle: {:?} on the Rust curve: {} rows",
            c.tower,
            out.rows.parts.len()
        );
    }
    let id = NodeId::new("seoul.roof.spine_crown.main").unwrap();
    let out = crown(&id, &rust_curves, &sh, &rules).unwrap();
    println!(
        "spines oracle: the crown on the Rust curves: {} rows",
        out.rows.parts.len()
    );
}

/// The Python's Parts rows of the models whose names start with `prefix`, with their Meta and model names.
fn python_rows<'a>(d: &'a Value, prefix: &str) -> Vec<&'a Value> {
    let models = arr(&d["models"]);
    arr(&d["parts"])
        .iter()
        .filter(|row| {
            let m = usize::try_from(row[13].as_u64().unwrap()).unwrap();
            models[m - 1][0].as_str().unwrap().starts_with(prefix)
        })
        .collect()
}

/// Compares an element's rows with the Python's in order: names exactly, numbers on the lattice exactly.
fn compare_rows(what: &str, d: &Value, rows: &ElementRows, want: &[&Value]) {
    assert_eq!(rows.parts.len(), want.len(), "{what}: the row count");
    let mut worst = 0_i64;
    for (k, (p, w)) in rows.parts.iter().zip(want).enumerate() {
        assert_eq!(p.shape.name(), w[0].as_str().unwrap(), "{what} row {k}: the shape");
        assert_eq!(p.finish.as_str(), w[10].as_str().unwrap(), "{what} row {k}: the finish");
        assert_eq!(p.flags.as_str(), w[12].as_str().unwrap(), "{what} row {k}: the flags");
        let meta = &rows.meta[usize::try_from(p.meta).unwrap() - 1];
        let py_meta = &arr(&d["meta"])[usize::try_from(w[11].as_u64().unwrap()).unwrap() - 1];
        assert_eq!(
            meta.source_id,
            py_meta[0].as_str().unwrap(),
            "{what} row {k}: the sourceId"
        );
        assert_eq!(
            meta.component,
            py_meta[2].as_str().unwrap(),
            "{what} row {k}: the component"
        );
        assert_eq!(
            meta.placement,
            py_meta[3].as_str().unwrap(),
            "{what} row {k}: the placement"
        );
        let Ref::Local(m) = p.model else {
            panic!("{what} row {k}: no model")
        };
        let py_model = &arr(&d["models"])[usize::try_from(w[13].as_u64().unwrap()).unwrap() - 1];
        assert_eq!(
            rows.models[usize::try_from(m).unwrap() - 1].name,
            py_model[0].as_str().unwrap()
        );
        let got: Vec<Milli> = p.centre.iter().chain(&p.size).chain(&p.angles).copied().collect();
        for (j, g) in got.iter().enumerate() {
            let want = Milli::from_f64(f(&w[1 + j])).unwrap();
            worst = worst.max((g.0 - want.0).abs());
        }
    }
    println!(
        "spines oracle: {what}: {} rows, the most a number differs on the lattice {worst} thousandths",
        want.len()
    );
    assert_eq!(worst, 0, "{what}: a number differs on the lattice");
}

#[test]
fn rows_match_the_python_given_its_curves() {
    let Some(d) = dump() else { return };
    let sh = shell(&d);
    let rules = rules(&repo());
    let curves: Vec<_> = arr(&d["curves"]).iter().map(curve).collect();
    for (c, l) in curves.iter().zip(arr(&d["layouts"])) {
        let sp = layout(c, sh.root, seoul_core::consts::roof_dims::RoofDims::SPINE_CLAD, &rules).unwrap();
        for (got, key) in [
            (sp.t_edge, "t_edge"),
            (sp.t_first, "t_first"),
            (sp.t_end, "t_end"),
            (sp.t_root, "t_root"),
        ] {
            assert!((got - f(&l[key])).abs() <= PARITY, "{:?} {key}", c.tower);
        }
        assert_eq!(sp.bays.len(), arr(&l["bays"]).len(), "{:?}: the bays", c.tower);
        let id = NodeId::new(format!("seoul.roof.spine.{}", c.tower.key())).unwrap();
        let out = spine(&id, c, sh.root, &rules).unwrap();
        for (g, w) in out.facts.work_points.iter().zip(arr(&l["work_points"])) {
            close("work points", g.at_z(0.0), spines::p2(w).at_z(0.0), PARITY);
        }
        let want = python_rows(&d, &format!("RoofSpine{}", c.tower.key()));
        compare_rows(&format!("spine {}", c.tower.key()), &d, &out.rows, &want);
        assert_eq!(
            out.keep_outs.len(),
            out.rows.parts.len(),
            "one structure keep-out a part"
        );
    }
    let id = NodeId::new("seoul.roof.spine_crown.main").unwrap();
    let out = crown(&id, &curves, &sh, &rules).unwrap();
    compare_rows("crown", &d, &out.rows, &python_rows(&d, "RoofCrown"));
    assert_eq!(out.keep_outs.len(), 1, "the crown reserves the one hub");
}
