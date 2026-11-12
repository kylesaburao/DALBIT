//! NEEDLE's port against the study's export (`tests/fixtures/needle.json`): built from the fixture's start seed, every
//! material's box, triangle and blob counts equal the export's, every sampled record equals the port's within the
//! fixture's rounding, box and blob tags name the same builder, helper and site, the seed left equals the export's end
//! seed, and the drum-side fin's foot equals the export's `meta.finFoot` when the fixture keeps it. A failure names the
//! first mismatch by the port's tag.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use seoul_facades::names::{Mat, StudyTower};
use seoul_facades::study::needle::build_needle;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::site::SiteData;
use seoul_facades::study::{MatTable, PieceTag, Tagged, Tower};
use serde_json::Value;
use support::{DATA, field, meta, read_json};

/// A record's bound: the export rounds to 4 decimals, so the port's value lies within half a step of it; this is the
/// plan's tolerance on a record (section 1; `tests/sample`'s `ORACLE_TOL`), one step.
const ROUND_BOUND: f64 = 1e-4;
/// Corners per triangle: the study writes a triangle's normal once per corner.
const CORNERS: usize = 3;
/// The site data cut from the spec (`SITES` and `STADIUM`), under [`DATA`].
const SITE_FILE: &str = "site.json";
/// The export's `meta.finFoot` (the study's `T.finFoot`) and its fields, when the fixture keeps it.
const FIN_FOOT: &str = "finFoot";
/// See [`FIN_FOOT`].
const FOOT_LEVEL: &str = "level";
/// See [`FIN_FOOT`].
const FOOT_ENVELOPE_TOP: &str = "envelopeTop";

/// A record's floats, by the field the fixture keeps them under (`None` where the port has none).
type Fields = Vec<(&'static str, Option<Vec<f64>>)>;

/// The first difference found, with where it lies.
struct Mismatch {
    group: &'static str,
    mat: Mat,
    index: usize,
    tag: Option<PieceTag>,
    what: String,
}

impl Mismatch {
    fn fail(&self) -> ! {
        let tag = self.tag.map_or_else(
            || "no piece".to_owned(),
            |t| {
                format!(
                    "builder {} site {} helper {} call {}",
                    t.builder, t.site, t.helper, t.call
                )
            },
        );
        panic!("{} {} #{} ({tag}): {}", self.group, self.mat, self.index, self.what);
    }
}

fn floats(v: &Value) -> Vec<f64> {
    v.as_array().unwrap().iter().map(|x| x.as_f64().unwrap()).collect()
}

/// The first field off its fixture value by more than [`ROUND_BOUND`], or present on one side only.
fn compare(rec: &Value, fields: &Fields) -> Option<String> {
    for (name, ours) in fields {
        match (rec.get(*name).map(floats), ours) {
            (None, None) => {}
            (Some(want), Some(ours)) => {
                if want.len() != ours.len() {
                    return Some(format!(
                        "{name}: the export has {} values, the port {}",
                        want.len(),
                        ours.len()
                    ));
                }
                let off = want.iter().zip(ours).position(|(w, o)| (w - o).abs() > ROUND_BOUND);
                if let Some(i) = off {
                    return Some(format!("{name}[{i}]: the port has {}, the export {}", ours[i], want[i]));
                }
            }
            (want, ours) => {
                return Some(format!(
                    "{name}: in the export {}, in the port {}",
                    want.is_some(),
                    ours.is_some()
                ));
            }
        }
    }
    None
}

/// The fixture tag's builder, helper and site against the port's.
fn compare_tag(rec: &Value, tag: &PieceTag) -> Option<String> {
    let want = &rec[field::TAG];
    let same = want[field::BUILDER] == tag.builder.as_str()
        && want[field::HELPER] == tag.helper.as_str()
        && want[field::SITE].as_u64() == Some(u64::from(tag.site));
    (!same).then(|| format!("tag: the export has {want}"))
}

/// One group's records (`group` in the fixture, `table` in the port): every sampled record through `fields_of`, its
/// tag when `tagged`, then the count.
fn check_group<T>(
    fx: &Value,
    group: &'static str,
    table: &MatTable<Tagged<T>>,
    fields_of: impl Fn(&T) -> Fields,
    tagged: bool,
) -> Result<(), Mismatch> {
    for mat in table.mats() {
        if fx[group].get(mat.as_str()).is_none() {
            let what = "the port draws it, the export has none".to_owned();
            return Err(Mismatch {
                group,
                mat,
                index: 0,
                tag: None,
                what,
            });
        }
    }
    for (key, rec) in fx[group].as_object().unwrap() {
        let mat = Mat::parse(key).unwrap();
        let ours = table.get(mat).unwrap_or(&[]);
        let count = rec[field::COUNT].as_u64().unwrap() as usize;
        let at = |index, tag, what| Mismatch {
            group,
            mat,
            index,
            tag,
            what,
        };
        for sample in rec[field::SAMPLES].as_array().unwrap() {
            let index = sample[field::INDEX].as_u64().unwrap() as usize;
            let Some(piece) = ours.get(index) else {
                let tag = ours.last().map(|p| p.tag);
                return Err(at(index, tag, format!("the port has {} records", ours.len())));
            };
            let diff = compare(sample, &fields_of(&piece.piece))
                .or_else(|| if tagged { compare_tag(sample, &piece.tag) } else { None });
            if let Some(what) = diff {
                return Err(at(index, Some(piece.tag), what));
            }
        }
        if ours.len() != count {
            let tag = ours.last().map(|p| p.tag);
            return Err(at(
                ours.len(),
                tag,
                format!("the port has {} records, the export {count}", ours.len()),
            ));
        }
    }
    Ok(())
}

#[test]
fn needle_matches_the_study_export() {
    let fx = read_json(&support::tower_fixture(StudyTower::Needle.as_str()));
    let m = &fx[field::META];
    let start = u32::try_from(m[meta::SEED_START].as_u64().unwrap()).unwrap();
    let end = u32::try_from(m[meta::SEED_END].as_u64().unwrap()).unwrap();
    let mut rng = Lcg(start);
    let mut t = Tower::new();
    let data: SiteData = serde_json::from_value(read_json(&std::path::Path::new(DATA).join(SITE_FILE))).unwrap();
    let foot = build_needle(&mut t, &mut rng, &data).unwrap();

    let boxes = check_group(
        &fx,
        field::BOXES,
        &t.boxes,
        |m| vec![(field::MATRIX, Some(m.to_vec()))],
        true,
    );
    let tris = check_group(
        &fx,
        field::TRIS,
        &t.tris,
        |tri| {
            vec![
                (field::POS, Some(tri.p.as_flattened().to_vec())),
                (field::NOR, Some(tri.n.repeat(CORNERS))),
                (field::UV, tri.uv.map(|uv| uv.to_vec())),
            ]
        },
        false,
    );
    let blobs = check_group(
        &fx,
        field::BLOBS,
        &t.blobs,
        |v| vec![(field::VALUES, Some(v.to_vec()))],
        true,
    );
    for result in [boxes, tris, blobs] {
        if let Err(mismatch) = result {
            mismatch.fail();
        }
    }
    assert_eq!(rng.seed(), end, "the seed NEEDLE leaves");
    if let Some(want) = m.get(FIN_FOOT).filter(|v| !v.is_null()) {
        let foot = foot.expect("the export has a fin foot, the port none");
        for (name, ours) in [(FOOT_LEVEL, foot.level), (FOOT_ENVELOPE_TOP, foot.envelope_top)] {
            let w = want[name].as_f64().unwrap();
            assert!(
                (w - ours).abs() <= ROUND_BOUND,
                "finFoot.{name}: the port has {ours}, the export {w}"
            );
        }
    }
}
