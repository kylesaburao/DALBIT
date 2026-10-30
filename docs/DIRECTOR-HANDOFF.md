# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-10-30, before the director's compaction (see Live state).

## Live state (2026-10-30): read this first

- **Snapshot before compaction (2026-10-30 afternoon):** done and reviewed: 5s, 5c2 (ROADMAP). Place order now: b2 swaps 5j+5c3 fixes (joints and coplanar gates PASS, items 25–29 in, merge then a slot from b3) → b3 finishes 5d in the place (Building swapped, sound tests mostly pass, 20-minute day per brief 13 §5 items 9–10 still to build and test) → director reviews 5j+5c3, then 5d → b4 6a in the place (offline done, brief 14 §5 items 1–6) → b1 5o (brief 15 §1–§1d; b4 builds pedestrians on `5o-peds`) → final Play check → stop. Open with the user: a save after b3's lighting restore was asked for and not confirmed. Transient tests sit inside the standing yes (brief 13 item 8); the user can't save during Play, so builders stop at a save point and the director asks the user to save. Rojo runs from the main checkout (port 34872) with the auto-pull loop; restart both on resume. Idle subscriptions: re-subscribe to b1–b4 on resume.

- **Sessions:** director `k-bbq-roblox-5c2-bf` [c9b8f6] (runs from the 5c2 worktree but commits director docs on main in the main checkout); **b1** [8c45f3], **b2** [3a19c0] (fresh sessions; the user named them). The user: "Do not ask me for trivial asks such as committing or pushing."
- The 2026-10-29 stop is over. 6e is done and published, so the publish hold is moot.
- **5s (b1): released** with brief 09's 2026-10-30 amendment (HEAD 8a43615; push 5s-r1 first, rebase onto main, 6e runtime outside the Building, ECLIPSE lock cases to the director). b1 holds the place. b1 reported (2026-10-30): 5s-r1 pushed as backup (e999cec); rebased as **5s-r2** (106793d, docs redo 496b9a1), pushed; read-only: 27 Rojo-mapped scripts equal main's mirrors, Building 13551 / 766342801, Context 8930 / 717132973; 7 Building_* backups still in ServerStorage. Next from b1: the ECLIPSE lock cases. Then 5c2 (b1; 5c2-r1 rebases onto main).
- **5c3 (b2): interview prep started offline** under brief 08 item 22 (worktree ../k-bbq-roblox-5c3, branch 5c3-layout off origin/5c2-r1, no Studio calls). Its questions come to the director; fold the open user items into the first round.
- **Rojo always on, held by the director** ("Please just operate with ROJO always on"; then the user, 2026-10-30: "You should hold ROJO open rather than delegating because if b1 doesn't need it, then it decides to shutdown then my intent was not met."): the director runs `rojo serve default.project.json` in the background from the main checkout (port 34872) and keeps it up across phases. A new director restarts it at once, plus a background loop that fast-forwards the main checkout to origin/main every 15 s (`while true; do git fetch -q origin main && git merge -q --ff-only origin/main; sleep 15; done`), so a builder's push reaches the place in about 20 s without asking. It is never stopped or repointed for a builder (the user, 2026-10-30: "DO NOT LET BUILDER ASK YOU TO STOP. BUILDERS WORK ON WORKTREE, THEN THEIR CHANGES ARE MERGED INTO MAIN"): builders merge their worktree branch into main to go live.
- **Stop condition (the user, 2026-10-30: "When b1, b2, b3, b4 all deliver their work and everything is publishable, stop."):** the scope is 5c2 (b1), 5j and 5c3 (b2), 5d (b3) and 6a (b4), each built in the place, merged into main, reviewed and passing, with the place publishable (clean Play run, no console errors from our scripts, the user has saved). No new phases (6b stays unbriefed). Place order: 5c2 → 5j → 5c3 → 5d → 6a → **5o** (the user moved the stop point after 5o, 2026-10-30, "Prep now, build after"; brief 15, b1). Then report to the user and stop.
- **Process interview (the user, 2026-10-30):** see the "Process rules" section at the top of DIRECTOR.md and BUILDER.md: a standing yes in scope, builders delete their own backups, no mirror checksums, snapshots only at the phase start and end, few captures, no SESSION-LOG, and the director handoff updated only at a stop or compaction.
- **No performance checks** (the user, 2026-10-30: "Please stop overengineering with client FPS/frametime/etc checks. It is fine."): no FPS, frame-time, MicroProfiler or F9 performance checks in any phase, brief or review; the F9 item is closed. Open with the user (non-blocking): NpcHeft by feel.

## Where the rest is

- How to take the role, the loop and the rules: [`DIRECTOR.md`](DIRECTOR.md).
- Procedures by topic (Rojo, the place, reviews, compaction, pause): [`ops/README.md`](ops/README.md).
- Earlier live states, the 2026-10-29 pause, the phase-by-phase log and past
  reviews: [`DIRECTOR-HANDOFF-history.md`](DIRECTOR-HANDOFF-history.md).
