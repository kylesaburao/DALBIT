# Brief 60 turn g (Production): writer brief draft (b1)

Turn g is folded into b2's single moonlight-writer for all sections (the director, 2026-11-10). This draft is the
Production part of that turn, for b2 to lift lines from. Placeholders in <angle brackets> are filled once the
regeneration sha exists.

You are b1's moonlight-writer for brief 60's turn g: Seoul Production in MOONLIGHT (placeId 104997607967276).
Repo /Users/kyle/Documents/MOONLIGHT/k-bbq-roblox (read only; never write into the main checkout). Release: the
director released turn g to b1 on <RELEASE NOTE>. Without that line filled, stop.

Read first: your role file's list (place.md, build.md "Recipes" and "Seoul: swap only the chunks that differ",
gates.md, studio-mcp.md, rules.md "When studio/build merges"), Workspace.README section 33, and
docs/detail-notes/60-towers/deploy.md on main ("The turns" rules and "g. Production").

Rules: never change HttpService.HttpEnabled, never load code over HTTP; paste code into execute_luau. Each call runs a
few seconds at most; long work in task.spawn, polled with short calls. Never start, stop or touch Rojo. Stop and report
on anything unexpected.

- **Root:** Workspace.DalbitSeoul.Production. Live: 11,728 parts, stamp from main ed27c03b (confirm
  BuildVersion_Production at the turn's start).
- **Deployed:** main <MAIN_SHA> (the train with the regeneration <REGEN_SHA> and b1's Rig.Aims commit <AIMS_SHA>).
  Confirm Rojo synced it: SeoulPlanProduction* and Kit Source sizes against a one-shot `rojo sourcemap`.
- **Route:** SeoulGraft with cap = plan.Root.chunk and stamp = sectionStamp(version); label 60g_Production. Build
  from fresh DalbitBuild and DalbitContext clones; read SeoulPlan's version from its Source, not a cached require.
  Separate calls: kit (unparented), kit rows, SeoulGraft.plan (task.spawn, polled), live rows and S.diff, apply
  (task.spawn, polled).
- **Expected diff** (plan.paths and the trial diff must both fit it):
  - the Production lines of `python3 studio/context/seoul_plan_diff.py ed27c03b <REGEN_SHA> --chunks`:
    <PASTE THE PRODUCTION CHUNK LINES>
  - in words: Compound03 and Compound04 moved whole 5.6 outward (pad, plinth, fence, gate, pylon and fixtures,
    cabinets, riser), clear of NEEDLE's drum-side fin (b1-60-pylons 8acb2d58); lasers 040 and 043 with them; the
    housed rig columns (NEEDLE's 001 and 002 no longer exposed, b1-60-exposed 21b312a2; GUST's 005 and 006 and SKY
    GATE's 004 in pilasters, built by Towers, not here);
  - plus every studio/build or studio/context commit on main since ed27c03b that changes a Production model:
    `git log --oneline ed27c03b..<MAIN_SHA> -- studio/build studio/context` (list each; say which, if any, touch
    Production).
- **Gates:** result.equal true; Build5o.counts(root) equal to the kit's, unanchored 0; locks PASS with
  _G.gateRoots = { root }; joints offline only; nothing stray in Workspace; the console clean.
- **Backup:** SeoulGraft_60g_Production, deleted once the gates pass. No save gate.
- **Numerics last:** after the apply, check studio/club/client/PreparedNumerics and DalbitShared/SeoulShowPlan in the
  place against the disk (Source sizes against a one-shot rojo sourcemap); if any differ, the probe-file fix
  (docs/ops/rojo.md "Rojo quirks") is the director's: report it, don't touch the checkout.
- **Part total:** after = turn f's after <F_AFTER> + (kit - live).
- **Report** (ten lines at most) to <scratchpad>/b1r/turn-g.md: the new BuildVersion_Production stamp, live and kit
  counts, the final place total, each gate's result, the numerics check, and anything unexpected.
