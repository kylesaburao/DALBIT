//! The wrapper `bin/mwatch`'s per-checkout build, cleanup, locks, shared-folder refusal and prebuilt cache, checked by
//! the one test file every wrapper's crate shares (`suites/tests/wrapper_tree_test.rs`, whose header lists its cases).
//!
//! Run: cargo test -p mwatch --test wrapper_tree_test
#[path = "../../suites/tests/wrapper_tree_test.rs"]
mod wrapper_tree_test;
