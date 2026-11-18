# plans/

- `sky-junction-c3.svg` and `.png`: the plan sheet, written by `tools/rs/bin/plan render` (`docs/ops/plan.md`).
- `render_plan.py`: frozen and read-only. It stays on disk only while `tools/rs/plan/tests/frozen_readers.rs` reads it,
  for the constants that build_anims (`studio/anim`) and the Seoul Python generators (`studio/context/seoul_*.py`)
  still take from it. It is deleted, with that test, once those are ported. The plan's source of truth is the Rust
  crate `tools/rs/plan`.
