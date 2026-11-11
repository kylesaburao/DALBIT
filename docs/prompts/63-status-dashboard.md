# Brief 63: the status dashboard

The user, 2026-11-11: "a local webserver with dashboard page where deterministic check-in tools called by builders, you,
agents are able to report status of tasks in progress, and it makes it easier for me to see. The website itself is
served locally and should automatically receive status updates from the webserver. The tooling called by the agents
remains rust. The webserver itself could be simple like python, node, but at least one director must keep it up. The
state being tracked should be inline with current progress, but be capable of handling cases of inconsistency such as
updates not written, or the server dies while work still occurring." The director's design, answered "Build it as
described". Owner b4 (`docs/builders/b4-rust.md`), built beside brief 62's quick wins by its own helpers.

## The spec

1. **`mcheck`, a Rust binary** in `tools/rs/` (beside mjob and mwait, installed on PATH the same way):
   `mcheck start <task> --owner <name> --title <text> [--pid N] [--log path] [--expect 40m]`,
   `mcheck step <task> <stage> n/N`, `mcheck block <task> <reason>`, `mcheck done <task> pass|fail [--sha X]`,
   `mcheck note <task> <text>`, and `mcheck needs-user <text>` / `mcheck needs-user --clear <id>` for the director.
   Each call appends one JSON line (event id, writer, per-writer sequence number, wall time, task, kind, fields) to the
   writer's journal `status/journal/<writer>.jsonl` in the **main checkout's** root (found as the parent of
   `git rev-parse --git-common-dir`; `/status/` is gitignored), written with one `write` call and fsync, then tries a
   notify to the server with a 200 ms timeout and ignores any failure. A call never blocks or fails on the server.
2. **Wired into the tools**, so most status needs no agent: `mjob`, `land.sh`, `run_suites`, `seoul_plan` and
   `places.sh` (holds, moves, serves) call `mcheck` at each stage they already write to `.status`. Agents add only task
   lines (start, block, done); the director posts MOONLIGHT turns and "needs you" items.
3. **The server, Python standard library only** (`tools/dash/server.py` plus one `index.html`): binds `127.0.0.1:34900`,
   folds the journals into state, serves the page, pushes changes as Server-Sent Events (the page reconnects by itself
   and re-reads the whole state on reconnect), and keeps a snapshot file it rewrites atomically so a replay stays fast.
   Run, stop and health-checked by `tools/director/places.sh dash start|stop|status`; `places.sh status` shows it. The
   director keeps it up and restarts it when it is down.
4. **Inconsistency is shown, never hidden.**
   - Server down: the journals keep growing; on start the server replays them from its snapshot; event ids and sequence
     numbers make replay and out-of-order arrival idempotent. The page shows "server offline" with the last update time.
   - Updates not written: every few seconds the server compares check-ins with what it can observe (each task's pid,
     the `.status` files, git branches and main's head, the hold file, machine-lock holders, `places.sh`) and marks a
     task **lost** (process gone, no done), **overdue** (past `--expect`), **landed, not closed** (its sha is on main),
     and lists **unclaimed** heavy runs (running with no task).
   - A half-written line is skipped and counted, never misread.
5. **The page:** "Needs you" at the top; one lane per director, then per builder, with each task's state, stage n of N,
   elapsed, age of the last update, branch or sha and log path; machine (load, free pool slots, hold, regeneration);
   places (each serve and its sha); main (latest commits, known red suites).
6. **The rule** after it lands: a task starts and ends with `mcheck` (`BUILDER.md` "Reporting" points here); builders
   still report to their director.
