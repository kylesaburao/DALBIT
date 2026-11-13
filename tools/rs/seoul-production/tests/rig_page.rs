//! The rig's members against Production's committed page (package PR3), at page precision: the Rig table's `Rings`
//! (with `Segments` exactly), `CrossMembers` and `Pa` rows equal the port's, and every member's Frame parts on the page
//! (its chunk model, shape, centre, size, angles, finish, flags and its own Meta, in the page's order, with the PA rams'
//! `PaRamSpan` and `PaRamRing` attributes) equal the parts its element writes. The hangers are `hangers_page.rs`'.
//!
//! `cargo test -p seoul-production --test rig_page`
#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "rig/mod.rs"]
mod rig;
mod support;

use kit::Kit;
use seoul_core::consts::RoofDims;
use seoul_core::facts::RigRing;
use seoul_core::facts::production::PaHang;
use seoul_core::keepouts::RIG_RING;
use seoul_core::rows::geometry::bounds;
use seoul_production::frame::ring::{ring_parts, ring_pieces};
use seoul_production::names::keepout::PA_CARRIER;
use seoul_production::names::rows::model;
use seoul_production::rig::cross::{archive_cross, cross, cross_id};
use seoul_production::rig::pa::{STRIP_BREAK_CLEAR, pa, pa_hangs, pa_id};
use seoul_production::rig::rams::{TRAVEL_PATH, carrier_ring, layout};
use seoul_production::rig::rings::{rig_rings, ring, ring_id};

use rig::{assert_parts, element, page_cross, page_pa, page_rig, page_rows, parts_of};

/// A ram's attributes: `PaRamSpan` and `PaRamRing` on the sleeve and rod, `PaRamRing` on the ring bracket.
const RAM_ATTRS: usize = 5;

#[test]
fn the_rings_are_the_pages() {
    let (archive, frames, _) = support::load();
    let got = rig_rings(&frames, archive.objects()).unwrap();
    let page = page_rig().rings;
    assert_eq!(got, page);
    let segments: Vec<u32> = got.iter().map(|r| r.segments).collect();
    println!("rings: {} rows as the page, Segments {segments:?}", got.len());
}

#[test]
fn the_ring_parts_are_the_pages() {
    let (archive, frames, _) = support::load();
    let page = page_rows();
    let mut count = 0;
    for row in rig_rings(&frames, archive.objects()).unwrap() {
        let out = ring(element(&ring_id(&row.id).unwrap()), &row).unwrap();
        count += assert_parts(&out.rows, &page, &row.id, model::RINGS);
        assert_eq!(
            out.keep_outs.len(),
            ring_pieces(&row).len(),
            "{}: a keep-out per band piece",
            row.id
        );
        assert_eq!(out.facts, row);
        let (_, bands) = ring_parts(element(&ring_id(&row.id).unwrap()), &row).unwrap();
        for (k, band) in out.keep_outs.iter().zip(bands) {
            assert_eq!(k.class().as_str(), RIG_RING);
            assert_eq!(k.clearance().value(), RoofDims::RING_CLEAR);
            let part = &out.rows.parts[band as usize - 1];
            let raw = bounds(std::slice::from_ref(part)).unwrap();
            assert!(
                k.aabb().unwrap().contains(&raw),
                "{}: its band inside its keep-out",
                row.id
            );
        }
    }
    println!("rings: {count} parts as the page's");
}

#[test]
fn a_ring_with_too_few_pieces_for_its_collar_is_an_error() {
    let (archive, frames, _) = support::load();
    let rings: Vec<RigRing> = rig_rings(&frames, archive.objects()).unwrap();
    let mut few = rings[0].clone();
    few.segments = 3;
    assert!(ring(element(&ring_id(&few.id).unwrap()), &few).is_err());
}

#[test]
fn the_cross_members_are_the_pages() {
    let (archive, frames, _) = support::load();
    let rings = rig_rings(&frames, archive.objects()).unwrap();
    let members = archive_cross(&frames, archive.objects()).unwrap();
    let out = cross(element(&cross_id().unwrap()), &members, &rings).unwrap();
    assert_eq!(out.facts, page_cross());
    let page = page_rows();
    let count: usize = out
        .facts
        .iter()
        .map(|m| assert_parts(&out.rows, &page, &m.id, model::CROSS_MEMBERS))
        .sum();
    println!(
        "cross members: {} rows and {count} parts as the page's",
        out.facts.len()
    );
}

fn travel() -> f64 {
    Kit::load(&support::repo()).unwrap().number(&TRAVEL_PATH).unwrap()
}

#[test]
fn the_pa_hangs_are_the_pages() {
    let (archive, frames, _) = support::load();
    let got: Vec<PaHang> = pa_hangs(&frames, archive.objects()).unwrap();
    assert_eq!(got, page_pa());
    let modules: usize = got.iter().map(|h| h.modules.len()).sum();
    println!("pa: {} hangs and {modules} modules as the page's", got.len());
}

#[test]
fn the_pa_steel_and_rams_are_the_pages() {
    let (archive, frames, _) = support::load();
    let rings = rig_rings(&frames, archive.objects()).unwrap();
    let page = page_rows();
    let (mut count, mut spans) = (0, Vec::new());
    for (n, hang) in (1..).zip(pa_hangs(&frames, archive.objects()).unwrap()) {
        let out = pa(element(&pa_id(n).unwrap()), &hang, &rings, travel()).unwrap();
        count += assert_parts(&out.rows, &page, &hang.carrier.id, model::PA_STEEL);
        count += assert_parts(&out.rows, &page, &hang.hanger.id, model::PA_STEEL);
        assert_eq!(out.keep_outs.len(), 1, "pa {n}: its carrier's keep-out");
        assert_eq!(out.keep_outs[0].class().as_str(), PA_CARRIER);
        assert_eq!(out.keep_outs[0].clearance().value(), STRIP_BREAK_CLEAR);
        let attrs: usize = parts_of(&page, &hang.carrier.id).iter().map(|s| s.attrs.len()).sum();
        assert_eq!(attrs, RAM_ATTRS, "pa {n}: the page's ram attributes");
        let ram = layout(&hang.carrier, carrier_ring(&hang.carrier, &rings).unwrap(), travel()).unwrap();
        spans.push(ram.rest);
    }
    println!("pa: {count} PaSteel parts with their PaRamSpan and PaRamRing as the page's; spans {spans:?}");
}
