# tools/rs: the Rust tooling workspace

New tooling is Rust (the user, 2026-11-11; `docs/ops/rules.md` "Tooling is Rust"). Every new tool, checker, generator
or runner is a crate in this Cargo workspace, one crate per tool. Existing Python and zsh tools are rewritten whole, one
at a time, and keep running until their Rust rewrite reaches byte-identical parity. The procedure, quality bar and order
are in brief 62 (`docs/prompts/62-rust-tooling.md`); the owner is b4 (`docs/builders/b4-rust.md`).

## Build and check

From this folder (`rust-toolchain.toml` pins the toolchain, 1.99.1 with rustfmt and clippy):

- `cargo build` builds every crate to `target/` (gitignored); binaries land in `target/debug/`, or `target/release/`
  with `--release`.
- `./check.sh` runs `cargo fmt --check`, `cargo clippy --all-targets -- -D warnings` and `cargo test`, stopping at the
  first failure, and ends on one line: `check.sh: PASS`, or `check.sh: FAIL at <step>` (`fmt`, `clippy` or `test`)
  with the failing step's exit code. It passes `CARGO_BUILD_JOBS` through: set `CARGO_BUILD_JOBS=2` while the director
  has announced a delivery regeneration (brief 62 rule 5).

## Quality bar (brief 62 rule 4)

- `check.sh` passes on every commit.
- No `unsafe` (`unsafe_code = "forbid"` for the workspace); no `unwrap` or `expect` outside tests (clippy denies both;
  `clippy.toml` allows them in tests, and each integration-test file allows them at its top for its helpers).
- Named constants for every literal, carrying the Python names of a ported tool; doc comments on each public item;
  small modules.
- Dependencies stay minimal, and `Cargo.lock` is committed.
- A tool's tests are ported with it, run offline under `cargo test`, and never touch the machine's real lock files:
  each uses its own lock path under the target's temp dir with a small explicit pool size.

## Crates

| Crate | Binary | Replaces |
|---|---|---|
| `common` | none (library) | nothing; it shares `studio/gates/machine_lock.py`'s pool, so Python and Rust runs take slots from one pool |

### common

- `machine_lock`: a port of `studio/gates/machine_lock.py` with the same constants, messages, files and take order.
  A `Pool` takes and releases slots (`take`, `release`, and `slot()`, a guard that releases on drop); `pool_size`,
  `slot_path`, `held_by_ancestor`, `inherited_slots`, `held_env` and `hold_full_suite` match their Python namesakes.
  The interop tests run the Python module beside it.
- `runlog`: a run's log (`RunLog`), whose final line is the run's DONE line, and the wait command a caller prints.
- `status`: the `<log>.status` file (`StatusFile` writes it; `parse` and `read` read it).

## Log and status formats

### The run log

A run's log holds its lines, then one final line with the run's exit code:

```
DONE exit <code>
```

This is the shell convention of `docs/BUILDER.md` ("A run is its own background job"), where a run's job ends with
`echo "DONE exit $?" >> <log>`. `runlog::DONE_PREFIX` is `DONE exit `. A wait on the run ends on that line or when the
run's process is gone; `runlog::wait_command(log, pid)` gives it:

```
until grep -q '^DONE exit' <log> || ! kill -0 <pid>; do sleep 5; done
```

### The status file

`<log>.status` sits beside the log (the log's path plus `.status`) and holds one line, ended by a newline, with fields
joined by `; ` in this order:

```
pid 4242; stage build; step 2 of 6; started 1762900000; elapsed 41s; sources loaded; done exit 0
```

- `pid <n>`: the run's process id.
- `stage <name>`: the stage the run is in, `start` until it names one. A stage name is non-empty and holds no `; ` and
  no line break.
- `step <n> of <total>`: the step the run is on, 0 before the first.
- `started <unix seconds>`: when the run started.
- `elapsed <n>s`: seconds from the start to the line's last write. A status tool shows live elapsed as now minus
  `started` while the run is going, and this value once it is done.
- `sources loaded`: present once the run has loaded its sources, so editing them no longer affects it.
- `done exit <code>`: present once the run has ended, always last.

Each write is atomic: the line goes to `<log>.status.tmp` in the same folder, which is renamed over `<log>.status`, so a
reader sees the old line or the new one, never part of one. Read the file once to probe a run (`docs/BUILDER.md` "No
polling while you wait": a probe, not polling).
