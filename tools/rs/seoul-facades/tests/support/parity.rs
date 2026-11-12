//! A tower's parity with its export fixture (`tests/fixtures/<tower>.json`), shared by the builders' tests: per
//! material, the box, triangle and blob counts equal the export's; every sampled record's floats are within [`TOL`]
//! of the built piece's (a triangle's normal once per corner, its texture coordinates on both sides or neither); every
//! sampled record's tag (builder, site, helper) is the built piece's; the seed after the build is `seedEnd`; and the
//! collar's bay is the export's `meta.collarBay`. A failure names the first mismatch by the built piece's tag
//! (builder, site, helper, call).

use seoul_facades::names::Mat;
use seoul_facades::study::site::StadiumBay;
use seoul_facades::study::{MatTable, PieceTag, Tagged, Tower, Tri};
use serde_json::Value;

use super::{TOL, field, meta, sample_diff};

/// Corners per triangle: the export writes a triangle's normal once per corner.
const CORNERS: usize = 3;

/// The record groups: the fixture's key and its name under `meta.counts`.
const GROUPS: [(&str, &str); 3] = [
    (field::BOXES, field::BOXES),
    (field::TRIS, meta::TRIANGLES),
    (field::BLOBS, field::BLOBS),
];

/// `meta.collarBay`'s fields (the study's export, html line 1795).
mod bay {
    /// The drum-side face's index (`i`).
    pub const EDGE: &str = "edge";
    /// The pier bays on it (`n`).
    pub const BAYS: &str = "bays";
    /// Where the envelope enters (`h0`, `h1`).
    pub const ENVELOPE: &str = "envelope";
    /// The returns (`ur0`, `ur1`).
    pub const RETURNS: &str = "returns";
    /// The junction bay (`r0`, `r1`).
    pub const JUNCTION: &str = "junction";
    /// The piers (`j0`, `ja`, `jb`, `j1`).
    pub const PIERS: &str = "piers";
}

/// `meta.collarSeat`'s fields (the study's export, html line 1796).
mod seat {
    /// The seat's face depth.
    pub const FACE: &str = "face";
    /// The passage between its jambs.
    pub const PASSAGE: &str = "passage";
    /// A jamb's width.
    pub const JAMB: &str = "jamb";
    /// The drum seam's radius.
    pub const SEAM: &str = "seam";
    /// The bay glass's depth.
    pub const GLASS: &str = "glass";
    /// The doors' centres along the face.
    pub const DOORS: &str = "doors";
    /// A door's clear width, frame, transom and head.
    pub const DOOR: &str = "door";
    /// The doors' centres on the plan.
    pub const DOORS_PLAN: &str = "doorsPlan";
}

/// How much of the tower a check holds the built pieces to.
#[derive(Clone, Copy)]
pub enum Scope<'a> {
    /// The whole build: every count equals the export's.
    Whole,
    /// A part drawn first: a count may fall short of the export's, and a sample past the built records is missing
    /// only when `required` says the part draws it.
    Prefix {
        /// Whether a sample (by its record) is one the part draws.
        required: &'a dyn Fn(&Value) -> bool,
    },
}

/// What a passing check compared.
#[derive(Debug, Default)]
pub struct Summary {
    /// Records built: boxes, triangles, blobs.
    pub counts: [usize; 3],
    /// Sampled records compared.
    pub sampled: usize,
}

/// A built piece's tag, as a failure names it.
pub fn describe(tag: &PieceTag) -> String {
    format!(
        "builder {} site {} helper {} call {}",
        tag.builder, tag.site, tag.helper, tag.call
    )
}

/// A box's, triangle's or blob's floats under the fixture's field names.
type Fields = Vec<(&'static str, Option<Vec<f64>>)>;

fn box_fields(m: &[f64; 16]) -> Fields {
    vec![(field::MATRIX, Some(m.to_vec()))]
}

fn tri_fields(tri: &Tri) -> Fields {
    vec![
        (field::POS, Some(tri.p.as_flattened().to_vec())),
        (field::NOR, Some(tri.n.repeat(CORNERS))),
        (field::UV, tri.uv.map(|uv| uv.to_vec())),
    ]
}

fn blob_fields(v: &[f64; 6]) -> Fields {
    vec![(field::VALUES, Some(v.to_vec()))]
}

/// Why a sampled record differs from the built piece's floats and tag, or `None`.
fn differs(sample: &Value, fields: &Fields, tag: &PieceTag) -> Option<String> {
    for (name, ours) in fields {
        match (sample.get(*name), ours) {
            (None, None) => {}
            (Some(_), None) => return Some(format!("{name}: in the export, not built")),
            (None, Some(_)) => return Some(format!("{name}: built, not in the export")),
            (Some(want), Some(got)) => {
                if want.as_array().map(Vec::len) != Some(got.len()) {
                    return Some(format!("{name}: {} floats, the export {want}", got.len()));
                }
                let d = sample_diff(want, got);
                if d > TOL {
                    return Some(format!(
                        "{name}: off by {d} (bound {TOL})\n  built  {got:?}\n  export {want}"
                    ));
                }
            }
        }
    }
    let want = sample.get(field::TAG)?;
    let want = (
        want[field::BUILDER].as_str().unwrap(),
        want[field::SITE].as_u64().unwrap(),
        want[field::HELPER].as_str().unwrap(),
    );
    let got = (tag.builder.as_str(), u64::from(tag.site), tag.helper.as_str());
    (got != want).then(|| format!("the export's tag is {want:?}"))
}

/// One group's records against the fixture's; returns how many samples it compared.
fn check_group<T>(
    fx: &Value,
    (group, counted): (&str, &str),
    table: &MatTable<Tagged<T>>,
    fields_of: impl Fn(&T) -> Fields,
    scope: Scope<'_>,
) -> Result<usize, String> {
    let counts = fx[field::META][meta::COUNTS][counted].as_object().unwrap();
    if let Some((mat, _)) = table
        .iter()
        .find(|(m, v)| !v.is_empty() && counts.get(m.as_str()).and_then(Value::as_u64).unwrap_or(0) == 0)
    {
        return Err(format!("{group} {mat}: built, but the export has none"));
    }
    let mut sampled = 0;
    for (key, want) in counts {
        let mat = Mat::parse(key).unwrap();
        let ours = table.get(mat).unwrap_or(&[]);
        let (got, want) = (ours.len(), want.as_u64().unwrap() as usize);
        let last = || {
            ours.last()
                .map_or_else(|| "none built".to_owned(), |p| describe(&p.tag))
        };
        if (matches!(scope, Scope::Whole) && got != want) || got > want {
            return Err(format!(
                "{group} {mat}: {got} records, the export {want} (last: {})",
                last()
            ));
        }
        for sample in fx[group][key][field::SAMPLES].as_array().into_iter().flatten() {
            let index = sample[field::INDEX].as_u64().unwrap() as usize;
            let Some(piece) = ours.get(index) else {
                if let Scope::Prefix { required } = scope
                    && !required(sample)
                {
                    continue;
                }
                return Err(format!("{group} {mat} #{index}: not built (last: {})", last()));
            };
            if let Some(why) = differs(sample, &fields_of(&piece.piece), &piece.tag) {
                return Err(format!("{group} {mat} #{index} ({}): {why}", describe(&piece.tag)));
            }
            sampled += 1;
        }
    }
    Ok(sampled)
}

/// `t`'s boxes, triangles and blobs against the fixture `fx` within `scope`.
pub fn check_pieces(fx: &Value, t: &Tower, scope: Scope<'_>) -> Result<Summary, String> {
    let sampled = check_group(fx, GROUPS[0], &t.boxes, box_fields, scope)?
        + check_group(fx, GROUPS[1], &t.tris, tri_fields, scope)?
        + check_group(fx, GROUPS[2], &t.blobs, blob_fields, scope)?;
    Ok(Summary {
        counts: [t.boxes.total(), t.tris.total(), t.blobs.total()],
        sampled,
    })
}

/// The fixture's `meta` seed `name` (`seedStart` or `seedEnd`).
pub fn seed(fx: &Value, name: &str) -> u32 {
    u32::try_from(fx[field::META][name].as_u64().unwrap()).unwrap()
}

/// Why `bay` differs from the fixture's `meta.collarBay`, or `None`.
pub fn bay_differs(fx: &Value, got: &StadiumBay) -> Option<String> {
    let want = &fx[field::META][meta::COLLAR_BAY];
    let fields: [(&str, Vec<f64>); 6] = [
        (bay::EDGE, vec![got.i as f64]),
        (bay::BAYS, vec![got.n]),
        (bay::ENVELOPE, vec![got.h0, got.h1]),
        (bay::RETURNS, vec![got.ur0, got.ur1]),
        (bay::JUNCTION, vec![got.r0, got.r1]),
        (bay::PIERS, vec![got.j0, got.ja, got.jb, got.j1]),
    ];
    fields.into_iter().find_map(|(name, ours)| {
        let w = &want[name];
        let wanted = if w.is_array() {
            w.clone()
        } else {
            Value::from(vec![w.clone()])
        };
        (sample_diff(&wanted, &ours) > TOL).then(|| format!("collarBay.{name}: built {ours:?}, the export {w}"))
    })
}

/// Why `t`'s junction seat differs from the fixture's `meta.collarSeat`, or `None`.
pub fn seat_differs(fx: &Value, t: &Tower) -> Option<String> {
    let want = &fx[field::META][meta::COLLAR_SEAT];
    let Some(got) = &t.collar_seat else {
        return Some("collarSeat: not drawn".to_owned());
    };
    let flat = |pts: &[[f64; 2]]| pts.iter().flatten().copied().collect::<Vec<f64>>();
    let fields: [(&str, Vec<f64>); 8] = [
        (seat::FACE, vec![got.face]),
        (seat::PASSAGE, got.passage.to_vec()),
        (seat::JAMB, vec![got.jamb]),
        (seat::SEAM, vec![got.seam]),
        (seat::GLASS, vec![got.glass]),
        (seat::DOORS, got.doors.clone()),
        (seat::DOOR, got.door.to_vec()),
        (seat::DOORS_PLAN, flat(&got.doors_plan)),
    ];
    fields.into_iter().find_map(|(name, ours)| {
        let w = &want[name];
        let wanted = match w {
            Value::Array(items) if items.iter().all(Value::is_array) => Value::from(
                items
                    .iter()
                    .flat_map(|i| i.as_array().unwrap().clone())
                    .collect::<Vec<_>>(),
            ),
            Value::Array(_) => w.clone(),
            _ => Value::from(vec![w.clone()]),
        };
        (sample_diff(&wanted, &ours) > TOL).then(|| format!("collarSeat.{name}: built {ours:?}, the export {w}"))
    })
}

/// The tower's whole parity: its pieces, the seed it leaves (`rng_seed`), its collar bay and its junction seat; prints
/// one line of what it compared and panics, naming the first mismatch, when anything differs.
pub fn assert_tower(name: &str, fx: &Value, t: &Tower, rng_seed: u32, bay: &StadiumBay) {
    let summary = check_pieces(fx, t, Scope::Whole).unwrap_or_else(|first| panic!("{name}: first mismatch: {first}"));
    assert_eq!(
        rng_seed,
        seed(fx, meta::SEED_END),
        "{name}: the seed after the build (seedEnd)"
    );
    if let Some(why) = bay_differs(fx, bay) {
        panic!("{name}: {why}");
    }
    if let Some(why) = seat_differs(fx, t) {
        panic!("{name}: {why}");
    }
    let [boxes, tris, blobs] = summary.counts;
    println!(
        "{name}: parity: {boxes} boxes, {tris} triangles, {blobs} blobs; {} samples within {TOL}; seedEnd {rng_seed}; \
         collarBay edge {} piers {:?}",
        summary.sampled,
        bay.i,
        [bay.j0, bay.ja, bay.jb, bay.j1]
    );
}
