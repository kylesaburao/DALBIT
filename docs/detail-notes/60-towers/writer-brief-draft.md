DRAFT (paused 2026-11-11): the single moonlight-writer brief for brief 60, turn a part (District, then the Bamboo Prism). Fold in
b3new/turn-d-brief.md (Stadium) and b1r/turn-g-brief.md (Production) notes, now in this folder, and add Site, Below,
Towers and Roof before use; the director runs ONE writer for every section (2026-11-10). Original text follows.

You are b2s moonlight-writer for brief 60, turn a (District, then the Bamboo Prism in the context). The director has
released this turn. MOONLIGHT is placeId 104997607967276: pick it by placeId from list_roblox_studios. Never change
HttpEnabled and never load code over HTTP. No Play. Each execute_luau call runs a few seconds at most; heavy work goes in
task.spawn and is polled by later short calls.

Read first: `.claude/agents/moonlight-writer.md` (your role), then on main (the train is merged to main at <TRAIN_SHA>)
docs/detail-notes/60-towers/deploy.md: "The turns" (the rules that hold for each), "a. District", "The baseline".
Then docs/ops/build.md "Seoul: swap only the chunks that differ" and "The district and the Sky Garden". Use the call shapes
in /private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/4f3ed451-8ccd-4f09-905b-3a550d59c2e6/scratchpad/b2/rehearsal.md:
the Build5o API there is checked against the code with file:line citations. Note that Build5o.swap has no status call
and runs in its caller, so wrap it in task.spawn and poll it.

Before anything: confirm Rojo has synced main <TRAIN_SHA> into MOONLIGHT. Compare the Source lengths of DistrictPlan,
ContextPlan, Kit and SeoulPlan (its version string, read from Source text, not a cached require) with the files on main
(`rojo sourcemap` one-shot or `wc -c`). If any differ, stop and report.

a1. The district (root: the first name of Kit.Lifts.Floors[Kit.Lifts.STREET].lobby):
- Read the live root's part count first (the baseline expects 107,453 at a22b513a; report what you find).
- Build from a fresh DalbitBuild/DalbitContext clone tree: Build5o.spawn("district", kit), polled with Build5o.status.
- Route: SeoulGraft.plan and apply with cap = DistrictPlan.GROUND.D.chunk and no stamp (the kit folder takes the live
  root's name), in task.spawn, polled. If the plan is refused, fall back to Build5o.swap("district", built), backup
  DalbitDistrict_Pre5o.
- Expected diff (the trial diff and plan.paths must fit it):
  - the ground plate east to about x 2780 over the site's y band;
  - the walks round the collared footprints;
  - Hanmadang-gil's T at about x 1079, with its legs, kerbs, crossings and lamps;
  - the plate cuts at the collared footprints and at the moved openings (the NE stair at (1840, 150), the truck ramp at
    about x 1844 to 1868 and y -790.6 to -598.6, the yard at about x 1875 to 1975 and y -880.6 to -790.6);
  - the stale plate tile at the NE service stair's head (deploy.md explains it);
  - m1's boutique: spare display anchors and taller vitrines;
  - Traffic > DistrictPlan.
  Plus every studio/build or studio/context constructor commit on main since a22b513a: run
  `git log --oneline a22b513a..<TRAIN_SHA> -- studio/build studio/context` and list each constructor (non-generated)
  commit that touches what the district builds. Anything in the trial diff outside this list stops the turn.
- Backup SeoulGraft_60a_District.
a2. The Bamboo Prism (ContextPlan.TOWERS "ESE-mid", Workspace.DalbitContext.Skyline["ESE-mid"]):
- Check that ServerStorage has no DalbitContext_Pre5o, because the swap refuses on one.
- Build5o.spawn("context", folder), polled, then Build5o.swap("context", folder) in task.spawn, polled. The swap carries
  the live Sky Garden across, so the SkyGarden is exempt from the diff.
- Expected: Skyline/ESE-mid and its chunks at the new centre (910, -880), plus whatever 49d853f6e or a Kit commit since
  28fb4cd2 changes in a context model. Any other model in S.diff(live, kit, true) stops the turn.
Gates for each: result.equal true where the graft gives it; Build5o.counts(root) equal to the kit's with unanchored 0;
locks PASS with _G.gateRoots = { root }; nothing stray in Workspace; the console clean (no errors).
Backups: KEEP them. The user's call for this delivery is to keep every turn's backup until the one Play after turn g
passes. Don't delete them.
Part total: start from the place's live total (count it at the start; the last recorded figure is 396,402) and give
before, live, kit and after for a1 and a2. Stop on a cap breach (about 500,000).

Stop and report on anything unexpected. Report in ten lines at most: each root's live, kit and after counts, the gates,
the backup names, the place total, and anything outside the expected diff.
