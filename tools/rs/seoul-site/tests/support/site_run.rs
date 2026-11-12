//! The repo's Site run, built once per test binary (pull it in with `#[path = "support/site_run.rs"] mod site_run;`):
//! [`build`] runs `section::build_from` (with the checks) on Stage A's footprints, [`build_stage_b`] `section::build_all`
//! on Stage B's, each on a cold executor (no cache) over a machine pool of the test's own.
#![allow(clippy::unwrap_used, clippy::expect_used, dead_code)]

use std::path::{Path, PathBuf};
use std::sync::OnceLock;

use common::machine_lock::Pool;
use graph::Executor;
use seoul_site::primaries::footprint::FootprintSource;
use seoul_site::section::{RepoInputs, SiteBuild, build_all, build_from};

/// The test pool's size.
pub const POOL_SIZE: usize = 2;

/// The repo root.
pub fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// A machine pool under the test's own target folder.
pub fn pool() -> Pool {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("seoul-site-run");
    std::fs::create_dir_all(&dir).unwrap();
    Pool::new(dir.join("pool.lock"), Some(POOL_SIZE), 0).unwrap()
}

/// The repo's inputs with Stage A's footprints (the Towers' placed forms), which the page oracle pins.
pub fn stage_a_inputs() -> RepoInputs {
    let mut inputs = RepoInputs::load(&repo()).unwrap();
    inputs.footprints = FootprintSource::Towers;
    inputs
}

/// The repo's Site on Stage A's footprints with its checks, built once.
pub fn build() -> &'static SiteBuild {
    static BUILD: OnceLock<SiteBuild> = OnceLock::new();
    BUILD.get_or_init(|| {
        let pool = pool();
        build_from(&stage_a_inputs(), &Executor::new(&pool, None, POOL_SIZE), true).unwrap()
    })
}

/// The repo's Site on Stage B's footprints (b6's Towers facts, the run's default) with its checks, built once.
pub fn build_stage_b() -> &'static SiteBuild {
    static BUILD: OnceLock<SiteBuild> = OnceLock::new();
    BUILD.get_or_init(|| {
        let pool = pool();
        build_all(&repo(), &Executor::new(&pool, None, POOL_SIZE), true).unwrap()
    })
}

/// The page's north-east stair opening as the held Python Site page was laid on it (rust-site.md section 9: 2 west and
/// 1 south of Below's, the door span 1 lower), replacing Below's in its `PlateOpenings` text.
pub const PAGE_NE_STAIR: (&str, &str) = (
    "x0 = 1859,\n\t\t\ty0 = 12.583,\n\t\t\tx1 = 1890,\n\t\t\ty1 = 34.583,\n\t\t\tname = \"North-east service stair\",\n\t\t\tdoor = \"W\",\n\t\t\tdoor_from = 24.583,\n\t\t\tdoor_to = 32.583,",
    "x0 = 1857,\n\t\t\ty0 = 11.583,\n\t\t\tx1 = 1888,\n\t\t\ty1 = 33.583,\n\t\t\tname = \"North-east service stair\",\n\t\t\tdoor = \"W\",\n\t\t\tdoor_from = 23.583,\n\t\t\tdoor_to = 31.583,",
);

/// The repo's Site built once on the page's north-east stair ([`PAGE_NE_STAIR`]): Below's and DistrictPlan's committed
/// pages copied under the test's target folder with Below's opening replaced, the run's page items read there (the
/// Site page's is the held Python page wherever the pages are).
pub fn build_on_page_stair() -> &'static SiteBuild {
    use seoul_site::oracle::PAGES;
    static BUILD: OnceLock<SiteBuild> = OnceLock::new();
    BUILD.get_or_init(|| {
        let from = repo().join(PAGES);
        let to = Path::new(env!("CARGO_TARGET_TMPDIR")).join("seoul-site-stair-pages");
        std::fs::create_dir_all(&to).unwrap();
        for entry in std::fs::read_dir(&from).unwrap() {
            let name = entry.unwrap().file_name().to_string_lossy().into_owned();
            let ours = ["SeoulPlanBelow", "DistrictPlan"]
                .iter()
                .any(|m| name.starts_with(m) && name.ends_with(".luau"));
            if ours {
                let mut text = std::fs::read_to_string(from.join(&name)).unwrap();
                if text.contains(PAGE_NE_STAIR.0) {
                    text = text.replace(PAGE_NE_STAIR.0, PAGE_NE_STAIR.1);
                }
                std::fs::write(to.join(&name), text).unwrap();
            }
        }
        assert!(
            std::fs::read_to_string(to.join("SeoulPlanBelow.luau"))
                .unwrap()
                .contains(PAGE_NE_STAIR.1)
        );
        let mut inputs = stage_a_inputs();
        inputs.pages = to;
        let pool = pool();
        build_from(&inputs, &Executor::new(&pool, None, POOL_SIZE), false).unwrap()
    })
}
