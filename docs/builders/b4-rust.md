# b4: Rust tooling

b4's durable state (docs/builders/README.md). Created by the director on 2026-11-11 for brief 62 (the user: "Immediately
begin Rust tooling adoption, and new tooling is Rust"; "Full rewrite per tool"; "New builder b4"). No test place. b4
updates this file at each step end and before the director stops or compacts. The earlier b4's club record is `b4.md`.

## Live state

- **Brief:** `docs/prompts/62-rust-tooling.md`. Rules: `docs/ops/rules.md` "Tooling is Rust", "Computed-result cache",
  "Construction architecture".
- **Worktrees and branches:** `../k-bbq-roblox-b4-rust` on `b4-62-rust` (item 2 in progress); `../k-bbq-roblox-b4-land`
  on `b4-62-land1` (item 1's landing).
- **Item 1 (workspace, `common`):** `tools/rs/` with the 1.99.1 pin, `check.sh`, README; `common` = `machine_lock`
  (a port of `studio/gates/machine_lock.py`, same files and flock protocol, interop-tested against the Python),
  `runlog` (`DONE exit N`), `status` (`<log>.status`: `pid P; stage S; step n of N; started T; elapsed Es[; sources
  loaded][; done exit C]`). Plus `which_suites.py` (b4 owns it now) treating `tools/rs/` as covered by `check.sh`, and
  `land.sh` step 3 running `check.sh` when a range touches `tools/rs/`. Landing.
- **Item 2 (`mjob`, `mstatus`):** an implementer is building it on `b4-62-rust`.
- **Item 3 (seoul, re-architected):** plan in progress (a survey of the Python tool; arch-fable's proposals to fold
  in); the kernel and graph are shared crates for every generator ("Construction architecture"). No seoul code until
  the director has the plan.
- **Toolchain:** `1.99.1-aarch64-apple-darwin` (rustfmt, clippy), installed by rustup for the pin.
- **Seoul commits on main to carry into the Rust design:** listed from the plan's start sha once the plan is set.
