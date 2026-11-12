//! The repo's Site run, built once per test binary (pull it in with `#[path = "support/site_run.rs"] mod site_run;`):
//! [`build`] runs `section::build_all` on a cold executor (no cache) over a machine pool of the test's own.
#![allow(clippy::unwrap_used, clippy::expect_used, dead_code)]

use std::path::{Path, PathBuf};
use std::sync::OnceLock;

use common::machine_lock::Pool;
use graph::Executor;
use seoul_site::register::CheckPlan;
use seoul_site::section::{SiteBuild, build_all};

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

/// The repo's Site, built once.
pub fn build() -> &'static SiteBuild {
    static BUILD: OnceLock<SiteBuild> = OnceLock::new();
    BUILD.get_or_init(|| {
        let pool = pool();
        build_all(&repo(), &Executor::new(&pool, None, POOL_SIZE), &CheckPlan::default()).unwrap()
    })
}
