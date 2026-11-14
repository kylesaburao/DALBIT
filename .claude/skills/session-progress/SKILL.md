---
name: session-progress
description: Show the user one combined progress diagram across every director in the session. Use when the user types /session-progress or asks for current progress, a progress diagram or a percentage to completion.
---

# Session progress

A director answers with one ASCII diagram covering the whole session, not only its own area (the user, 2026-11-13:
"Show ascii diagram of current progress. Ask other director before showing").

**1. Ask first.** If any other director is running (a peer session such as dir-1 or dir1), message each one before
drawing and wait for every reply. Ask for a few lines on each of these:
- each MOONLIGHT write turn it owns: where it stands and what's left before it's live;
- runtime-only work that lands through main and Rojo (no write turn), and its state;
- each of its builders' areas: what's left, and its `subagent_tokens` if near 400k;
- the brief or phase picture: turns live out of the total, and its estimate of the percentage complete;
- anything blocked on the user.

Send your own state in the same message, so the other director has it as well. Read your own builders' state from their
latest reports and `mstatus`, not by asking them.

**2. Draw.** Use one fenced block with these sections, in this order:

```
BRIEF NN: <NAME> (by MOONLIGHT write turns; scope count, not time)
═══════════════════════════════════════════════════════════════════════
 #  Turn                      Owner         State
 ─  ────────────────────────  ────────────  ──────────────────────────────
 1  <turn>                    <dir>/<bldr>  ████████████ LIVE + saved
 2  <turn>                    <dir>/<bldr>  █████████░░░ <where it is> →
                                                         <next steps> → YOUR RELEASE
 ─────────────────────────────────────────────────────────────────────
 Brief NN overall: <live> of <total> live ... ≈ <a>–<b>%
 <each director's area> ........................ ≈ <a>–<b>%

RELEASE ORDER (agreed between the directors)
 <turn> ──► <turn> ──► <turn>
   ▲          ▲          ▲
   └ your OK  └ your OK  └ your OK

ALONGSIDE (no MOONLIGHT write turn; doesn't block the build)
 <work> ── <state>

WAITING ON YOU: <nothing right now | each item, action first>
 Next ask: <the next release or question coming to the user>
```

**Runs on the critical path.** When a long run (check.sh, a suite run, a regeneration) is what a turn waits on, add a
second block for it, read from its log and `ps` rather than asked:

```
<run> on <commit>                          <earlier steps> ✓  <current step> ↓
 <group> .......... <done>/<total>  ████████████ done
 <group> .......... <done>/<total>  ███████████░ <what is running now>
 <group> .......... 0/<total>       ░░░░░░░░░░░░
 ───────────────────────────────────────────
 overall .......... <done>/<total> <units>  ≈ <n>% by count, <failures> failures
```

- One row per group the run works through in order (a crate, a suite folder), with its unit count (test programs,
  suites) and a 12-cell bar; the running row names what is running.
- The overall line gives the count and its percentage, never a time; then one sentence on whether the count
  understates or overstates the work left (for example, the slow group is done).

- **Rows:** one per MOONLIGHT write turn of the brief, live ones first and then in release order. The owner column is
  `director/builder`.
- **Every active brief gets its own block with bars.** A brief with no write turn yet has one row per workstream, design and build alike (each
  design accepted, code built, landed), with the final row its MOONLIGHT turn at an empty bar. ALONGSIDE is only for
  work outside any drawn brief.
- **Bars:** 12 cells. A bar is a judgement of scope done, not time. LIVE + saved is full. A ready candidate waiting only
  on the user's release is 10 to 11.
- **Percentages:** give a range, never a time estimate ("No time estimates; describe scope instead"). Use the other
  director's own figure for its area.
- **ALONGSIDE:** lists runtime-only work, reviews and records fixes, so the user can see they don't hold back the
  build.

**3. Then** add two or three plain sentences under the block: what's closest to the user's next release, and anything at
risk, such as a builder near 400k or a blocked turn. Attribute each item to the director or builder that owns it.
