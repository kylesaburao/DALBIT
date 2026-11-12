//! The site functions against the study's own code run under node (`oracle/prims_ref.js`'s fixture, read through
//! `prims`): `clipHP`, the stadium's envelope (`roofIn`, `roofS`, `envTop`, `envHits`), each tower's `siteEnv` and
//! `stadiumBay`, on the site data `SiteData::load` reads. Numbers are held to `TOL`; the yes/no answers are exact.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod prims;
mod support;

use prims::{all_close, close, close_inf, fixture, inf_or};
use seoul_facades::names::StudyTower;
use seoul_facades::study::poly::Poly;
use seoul_facades::study::site::{SiteData, clip_hp, env_hits, env_top, roof_in, roof_s, site_env, stadium_bay};

#[test]
fn clip_hp_is_the_studys() {
    let fx = fixture();
    let cham = fx.polys["cham"].poly();
    for case in &fx.clips {
        let [px, pz, nx, nz] = case.h;
        let got = clip_hp(&cham, px, pz, nx, nz);
        assert!(got.tags.is_empty(), "{:?}: no tags", case.h);
        assert!(all_close(&got.pts.concat(), &case.out.pts.concat()), "{:?}", case.h);
    }
}

#[test]
fn the_envelope_is_the_studys() {
    let fx = fixture();
    let d = &SiteData::load().unwrap();
    assert!(!fx.env.is_empty());
    for e in &fx.env {
        let [x, y] = e.p;
        assert_eq!(roof_in(d, x, y), e.roof_in, "roofIn {:?}", e.p);
        assert!(close(roof_s(d, x, y).unwrap(), e.roof_s), "roofS {:?}", e.p);
        let top = env_top(d, x, y).unwrap();
        assert!(close_inf(top, inf_or(e.env_top, -1.0)), "envTop {:?}: {top}", e.p);
        for ((y0, y1), want) in [(0.0, 146.0), (100.0, 200.0), (60.0, 70.0)].into_iter().zip(e.hits) {
            assert_eq!(env_hits(d, x, y, y0, y1).unwrap(), want, "envHits {:?} {y0}..{y1}", e.p);
        }
    }
    for s in &fx.sites {
        let env = site_env(d, StudyTower::parse(&s.key).unwrap()).unwrap();
        for p in &s.pts {
            let [x, z] = p.q;
            assert!(all_close(&env.plan(x, z), &p.plan), "{} plan {:?}", s.key, p.q);
            assert!(
                all_close(&env.local(env.plan(x, z)), &p.local),
                "{} local {:?}",
                s.key,
                p.q
            );
            assert!(
                close_inf(env.top(x, z).unwrap(), inf_or(p.top, -1.0)),
                "{} top {:?}",
                s.key,
                p.q
            );
            assert_eq!(env.hits(x, z, 0.0, 146.0).unwrap(), p.hits, "{} hits {:?}", s.key, p.q);
        }
    }
}

#[test]
fn each_towers_stadium_bay_is_the_studys() {
    let fx = fixture();
    let data = SiteData::load().unwrap();
    assert_eq!(fx.bays.len(), StudyTower::ALL.len());
    for b in &fx.bays {
        let key = StudyTower::parse(&b.key).unwrap();
        let got = stadium_bay(&data, key, &fx.polys[&b.key].poly()).unwrap();
        let k = &b.key;
        assert_eq!(got.i, b.i, "{k}: face");
        assert_eq!(
            [got.n, got.j0, got.j1, got.ja, got.jb],
            [b.n, b.j0, b.j1, b.ja, b.jb],
            "{k}: piers"
        );
        assert!(
            close_inf(got.h0, inf_or(b.h0, 1.0)) && close_inf(got.h1, inf_or(b.h1, -1.0)),
            "{k}: stretch"
        );
        assert!(
            all_close(&[got.ur0, got.ur1, got.r0, got.r1], &[b.ur0, b.ur1, b.r0, b.r1]),
            "{k}: returns and bay"
        );
        assert_eq!(
            got.ring,
            Poly {
                pts: got.ring.pts.clone(),
                tags: b.ring.poly().tags
            },
            "{k}: ring tags"
        );
        assert!(all_close(&got.ring.pts.concat(), &b.ring.pts.concat()), "{k}: ring");
        assert!(all_close(&got.o.pts.concat(), &b.o.pts.concat()), "{k}: outline");
    }
}
