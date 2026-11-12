//! The drift test of the primaries' ported constant: `FIT_TOL` still holds what `seoul_roof_dims.py` assigns. The Python
//! is read here only, through `pysource`; the tool never reads a `.py` file.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

mod support;

use pysource::PySource;
use seoul_core::consts::roof_dims::ROOF_DIMS_PY;
use seoul_roof::primaries::offset::FIT_TOL;

#[test]
fn fit_tol_matches_its_python() {
    let src = PySource::load(&support::repo(), ROOF_DIMS_PY).unwrap();
    assert_eq!(src.number("FIT_TOL", &[]).unwrap(), FIT_TOL);
}
