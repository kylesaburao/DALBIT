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
   folds the journals into state, serves the page, pushes changes as Server-Sent Events. **Live** (the user, 2026-11-11:
   "ideally this is a live update system"): an event is on the page within 1 s, from `mcheck`'s notify, with the server
   also tailing the journals every second so a lost notify still shows within 1 s, and the reconciler's states within 5 s (the page reconnects by itself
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
   **Look** (the user, 2026-11-11: "dont make it look visually flashy like gradients or 'LLM stray text that
   overexplains or gives disclaimers'. this is a functional engineering dashboard"): plain dense tables, one monospace
   font, system colours with state shown by a short word plus at most one muted colour (no gradients, shadows, cards,
   icons, emoji or animation); labels are single words or ids; no explanatory sentences, tips, captions or disclaimers
   anywhere on the page; times as absolute clock times and durations (`12m04s`).
6. **The rule** after it lands: a task starts and ends with `mcheck` (`BUILDER.md` "Reporting" points here); builders
   still report to their director.

## The log in git (the user, 2026-11-11)

"I'm thinking that the checkin persists deterministically to git somewhere so it can also serve as a reference for
development speed. It just so happens that a website can view it." Answered "Own branch":

7. **The `progress` branch** in this repo, append-only, pushed to origin, never merged into main and never force-pushed.
   It holds `progress/<YYYY-MM-DD>/<writer>.jsonl`, one file per writer per day, events in (writer, sequence) order, so
   the same events always give the same bytes and writers never conflict.
8. **`mcheck flush`** (Rust) copies journal lines not yet flushed into a dedicated worktree of `progress` (beside the main
   checkout), commits ("progress: <n> events, <writers>") and pushes; one flush at a time under a machine lock; a flush
   with nothing new makes no commit. Every event reaches git within 30 s (the user, 2026-11-11: "every 10 minutes is not
   frequent enough"): the server flushes 30 s after the first unflushed event (later events in that window ride along),
   and `mcheck` itself flushes when the server is down; the director also runs it at close-up. A missed flush loses nothing: the local journal is the source and the next flush catches up.
9. **Development speed** is read from the branch: per task, start-to-done time, time per step, time blocked, waits,
   result; summed per brief, builder and kind (landing, regeneration, MOONLIGHT turn, suite run). The page shows these
   beside the live state, read from the same files.
