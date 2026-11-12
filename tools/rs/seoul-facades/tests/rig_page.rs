//! The run's rig (`run::band::page_rig`: Production's committed page's portal, boxed by
//! `seoul_production::envelope::portal_envelopes`) equals towerfix2's Python dump of `seoul_production.rig_envelopes`
//! (`tests/fixtures/rig_envelopes.json`, the lowered portal): the same envelopes in the same order, ids, roles and
//! `Exposed` exact, the footings' and columns' numbers exact, the collecting beam's within [`BEAM_TOL`] (its box turns
//! by `atan2`, `cos` and `sin`, whose last bit may differ from the Python's libm).
//!
//! `cargo test -p seoul-facades --test rig_page`
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod interface_support;

use geom::Vec3;
use seoul_core::facts::rig::{RigEnvelope, RigRole};
use seoul_facades::run::band::page_rig;
use seoul_facades::run::checks::PEER_PAGES;

/// How far a collecting beam's numbers may sit from the Python's: libm's last bits, scaled to plan studs.
const BEAM_TOL: f64 = 1e-9;

fn close(a: Vec3, b: Vec3, tol: f64) -> bool {
    (a.x - b.x).abs() <= tol && (a.y - b.y).abs() <= tol && (a.z - b.z).abs() <= tol
}

fn same(got: &RigEnvelope, want: &RigEnvelope) {
    assert_eq!(
        (&got.id, got.role, got.exposed),
        (&want.id, want.role, want.exposed),
        "{}",
        want.id
    );
    let tol = if want.role == RigRole::CollectingBeam {
        BEAM_TOL
    } else {
        0.0
    };
    assert!(
        close(got.c, want.c, tol) && close(got.s, want.s, tol) && (got.yaw - want.yaw).abs() <= tol,
        "{} {:?}: {got:?} against {want:?}",
        want.id,
        want.role
    );
}

#[test]
fn the_page_rig_is_the_lowered_portal() {
    let got = page_rig(&interface_support::repo().join(PEER_PAGES)).unwrap();
    let want = interface_support::rig();
    assert_eq!(got.len(), want.len(), "envelope count");
    for (g, w) in got.iter().zip(&want) {
        same(g, w);
    }
}
