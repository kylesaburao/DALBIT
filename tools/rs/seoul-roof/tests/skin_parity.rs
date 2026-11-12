//! The skin's lay against the committed Roof page on the Python's domain (package P15; inputs `tests/skin`): every
//! lobe's courses, the spine caps and the crown laid with no crest seam and no lift, as `seoul_roof_skin._layout`
//! lays them, and each strip's parts counted by kind against the page's rows of its sourceId. This is the lay core's
//! parity; the rules that change the lay (decisions 3 to 5) are the oracle's (`skin_oracle`).
//! cargo test --release -p seoul-roof --test skin_parity -- --nocapture
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::print_stdout)]

mod skin;

use std::collections::BTreeMap;

use seoul_roof::skin::capping::{cap_strip, crown_part};
use seoul_roof::skin::courses::{courses, pencils};
use seoul_roof::skin::crown::crown;
use seoul_roof::skin::laying::{Lay, LayOut, lay_strip};
use seoul_roof::skin::part::SkinPart;

/// How many strips' differences to print.
const SHOWN: usize = 20;

/// Per sourceId, its part count per component.
type Counts = BTreeMap<String, BTreeMap<String, usize>>;

fn count(out: &mut Counts, parts: &[SkinPart]) {
    for p in parts {
        *out.entry(p.tag.strip.source_id())
            .or_default()
            .entry(p.kind.component().to_owned())
            .or_default() += 1;
    }
}

#[test]
fn whole_skin_on_the_python_domain() {
    let s = skin::shell();
    let r = skin::rules();
    let cr = crown(&s, &r).unwrap();
    let mut ours: Counts = BTreeMap::new();
    let mut number = 0u32;
    let mut dropped = Vec::new();
    for k in 0..s.seats.len() {
        let poly = skin::python_poly(&s, k, &r);
        let got = courses(k, pencils(&s, k, &poly).unwrap(), &r, number).unwrap();
        number += u32::try_from(got.len()).unwrap();
        for c in &got {
            let lay = Lay {
                shell: &s,
                rules: r,
                joints: &c.joints,
                pick: true,
                crown: &cr,
                seams: &[],
                lift: None,
            };
            let mut out = LayOut::default();
            lay_strip(&lay, &mut out, &c.strip, &poly).unwrap();
            count(&mut ours, &out.parts);
            dropped.extend(out.dropped);
        }
    }
    let outline = skin::python_outline(&s, &r);
    for i in 0..s.seats.len() {
        let (strip, cuts) = cap_strip(&cr, &r, i).unwrap();
        let lay = Lay {
            shell: &s,
            rules: r,
            joints: &cuts,
            pick: false,
            crown: &cr,
            seams: &[],
            lift: None,
        };
        let mut out = LayOut::default();
        lay_strip(&lay, &mut out, &strip, &outline).unwrap();
        count(&mut ours, &out.parts);
        dropped.extend(out.dropped);
    }
    count(&mut ours, &[crown_part(&s, &cr, &r).unwrap()]);
    let mut theirs: Counts = BTreeMap::new();
    for (sid, parts) in skin::page_skin() {
        for (_, comp) in parts {
            *theirs.entry(sid.clone()).or_default().entry(comp).or_default() += 1;
        }
    }
    let total = |c: &Counts| c.values().flat_map(BTreeMap::values).sum::<usize>();
    println!(
        "courses {number}; strips rust {} python {}; parts rust {} python {}",
        ours.len(),
        theirs.len(),
        total(&ours),
        total(&theirs)
    );
    let keys: std::collections::BTreeSet<&String> = ours.keys().chain(theirs.keys()).collect();
    let off: Vec<&&String> = keys.iter().filter(|k| ours.get(**k) != theirs.get(**k)).collect();
    println!("strips that differ: {}", off.len());
    for k in off.iter().take(SHOWN) {
        println!("  {k}: rust {:?} python {:?}", ours.get(**k), theirs.get(**k));
    }
    for d in &dropped {
        println!("  dropped: {d}");
    }
    assert!(off.is_empty(), "{} strips differ", off.len());
    assert!(dropped.is_empty(), "{} stretches dropped", dropped.len());
}
