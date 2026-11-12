//! The tag cursor (`study/tower.rs`): each piece takes the builder, the site, the outermost helper and the site's next
//! call index; an inner helper leaves the outer one's name; leaving a scope restores inline drawing even when its body
//! fails; a piece drawn before a builder is set is an error; a peek gives the next tag without taking it.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use seoul_facades::FacadeError;
use seoul_facades::names::{Builder, Helper, Mat};
use seoul_facades::study::{PieceTag, Tower};

/// Two sites a builder might draw from.
const SITES: [u32; 2] = [351, 360];

fn tags(t: &Tower) -> Vec<PieceTag> {
    let mut out: Vec<PieceTag> = t.pieces().map(|p| p.tag).collect();
    out.sort_by_key(|tag| (tag.site, tag.call));
    out
}

#[test]
fn calls_count_per_site_and_the_outermost_helper_names_a_piece() {
    let mut t = Tower::new();
    t.cursor.set_builder(Builder::Gate);
    t.cursor.set_site(SITES[0]);
    t.box_w(Mat::Stone, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0).unwrap();
    t.cursor.set_site(SITES[1]);
    t.tree(0.0, 0.0, 0.0, 1.0).unwrap();
    t.within(Helper::PlantTerrace, |t| t.tree(1.0, 0.0, 0.0, 1.0)).unwrap();
    t.cursor.set_site(SITES[0]);
    t.blob(Mat::Rock, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0).unwrap();
    let tag = |site, helper, call| PieceTag {
        builder: Builder::Gate,
        helper,
        site,
        call,
    };
    assert_eq!(
        tags(&t),
        [
            tag(SITES[0], Helper::Inline, 0),
            tag(SITES[0], Helper::Inline, 1),
            tag(SITES[1], Helper::Tree, 0),
            tag(SITES[1], Helper::PlantTerrace, 1),
        ]
    );
    assert_eq!(t.count, 4);
}

#[test]
fn a_scope_ends_when_its_body_fails() {
    let mut t = Tower::new();
    let failed = t.within(Helper::Band, |t| t.box_w(Mat::Stone, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0));
    assert!(
        matches!(failed, Err(FacadeError::UnknownKey { .. })),
        "no builder: {failed:?}"
    );
    assert_eq!(t.cursor.helper, None);
    assert_eq!(t.count, 0);
    t.cursor.set_builder(Builder::Needle);
    t.box_w(Mat::Stone, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0).unwrap();
    assert_eq!(tags(&t)[0].helper, Helper::Inline);
}

#[test]
fn peeking_gives_the_next_tag_without_taking_it() {
    let mut t = Tower::new();
    assert!(t.cursor.peek().is_err(), "no builder yet");
    t.cursor.set_builder(Builder::Gust);
    t.cursor.set_site(SITES[0]);
    let peeked = t.cursor.peek().unwrap();
    assert_eq!(t.cursor.peek().unwrap(), peeked, "a peek takes nothing");
    assert_eq!(t.cursor.tag().unwrap(), peeked);
    assert_eq!(t.cursor.peek().unwrap().call, peeked.call + 1);
}
