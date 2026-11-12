//! The suites crate's wrapper test (its docs say what it checks and the failure it catches), run here for the wrapper
//! whose `CRATE=` names this crate, so a change to that wrapper alone runs it.
//! Run: cargo test -p whichsuites --test wrapper_tree_test
#[path = "../../suites/tests/wrapper_tree_test.rs"]
mod wrapper_tree_test;
