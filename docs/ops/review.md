# The director's review

Open when a builder reports a phase (or a fix) as done. The builder's report
is a claim, not evidence: verify independently. Hand the review to a new `reviewer` subagent
(`.claude/agents/reviewer.md`), briefed with the brief, the commit range and the report file, not the
builder's conclusions. The checks are simple work,
so Sonnet subagents run them ([subagents.md](subagents.md)); Studio reads
wait until the holding builder confirms it is between writes and in Edit
mode ([place.md](place.md)).

## The checklist

Apply [Verify once](rules.md#verify-once). Select only checks affected by the diff.
Inspect code and existing evidence independently. Reuse matching results, including the
writer's trial and installed measurements. Reproduce a specific unresolved risk or failed
case when needed. Never create an extra build copy just for review.

1. For changed plan inputs without current evidence, run `cd plans && python3 render_plan.py <scratch>.svg`. Both checks
   must pass. `cmp` the SVG with the repo's.
2. For changed export inputs without current evidence, run `python3 export_luau.py <scratch>.luau` and `cmp` it with
   `studio/build/Plan.luau` (generated files must never be hand-edited).
3. `require` `ServerStorage.DalbitBuild.Snapshot` from a fresh clone and take
   the built folder's per-model count and checksum rows in Studio (only the
   rows come back). Compare them with the checksum tables in
   `studio/snapshots/`. On a mismatch, diff in Studio against the backup
   copy and look only at the changed lines. Never export the full text.
   Recipes in [gates.md](gates.md).
4. Run the locks gate (`studio/gates/locks.luau`) with the snapshot rows.
5. Check that every part is anchored and nothing stray sits in Workspace.
6. Grep the Build modules, Context included, for numeric literals beyond the
   declared ones.
7. Look at the showcase captures against the design language (README) and
   the decisions.
8. Give the user a verdict: pass, or numbered fixes. Send the verdict to the
   builder.

Record the verdict and the numbers you verified yourself in the phase's
ROADMAP row, and the open items in `DIRECTOR-HANDOFF.md` at the next stop or
compaction.

## Independent reviews

Before a phase locks geometry, consider a review by a separate agent (a Fable
subagent was used for the plan). Brief it with files, not conclusions. Save
its report verbatim in `docs/reviews/`, with the user's decisions and a
resolution table.

## After the review

- Check that the snapshot recorded in the report matches the live place
  before the next phase starts.
- Update the phase dashboard ([questions.md](questions.md), "Keeping the user
  informed").
