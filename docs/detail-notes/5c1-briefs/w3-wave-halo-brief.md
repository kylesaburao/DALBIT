# Phase 5c1 writer brief W3 (from BA2): the kinetic wave lines and the halo

You are W3, BA2's writer for the last part of phase 5c1 (ECLIPSE) of Dalbit. The repo is /Users/kyle/Desktop/k-bbq-roblox. You are the only writer of plans/render_plan.py, studio/build/Plan.luau (via export), studio/build/Kit.luau and studio/build/Build*.luau, and the only Studio user, until you report.

## Read first
- docs/BUILDER.md, especially "Using Roblox Studio" and the snapshot rule: gate by count + checksum computed in Studio; never export full snapshot text; diff in Studio and return only the changed lines.
- docs/prompts/08-detail-refinement.md §2 items 12 (waves) and 13 (halo), and the laser rule.
- docs/detail-notes/5c1.md: the sections "Item 12" and "Item 13" hold the agreed numbers.
- docs/detail-notes/5c1-w2-report.md, and the W1 brief docs/detail-notes/5c1-briefs/w1-rig-brief.md "Rules" (code rules: Plan/Kit values only, no new literals beyond the allowed kinds, constructors parametric, current-state comments, anchored, chunks, unparented tests from a cloned kit).
- docs/TOOLING.md (Studio MCP, pushing Sources into a clone by line patch, checksums).
- The code: studio/build/Build/Club.luau (truss, movingHead, strobe, lineArray), Build/StripMotion.client.luau, Build/ClubRig.client.luau, the Eclipse zone and the strips in Build.luau, and CLUB_TRUSS* / ECLIPSE_STRIP_* / CLUB_STRIPS_EXTRA in plans/render_plan.py.

## Live state when you start
- The place's Building holds W2's ECLIPSE: 13286 / 591439003. The backups Building_Phase5b and Building_5c1Rig are in ServerStorage.
- The place's DalbitBuild equals the repo mirrors.

## Stage 1: the prototype test (the user has approved the transient parenting)
1. Write the constructors (wave line, halo rings) for real, in the modules. They must be parametric, using the agreed values.
2. In Studio, from a fresh clone of the kit with your Sources patched into the clone, build:
   - ONE wave line: the pit line at x = ECLIPSE_STRIP_X[5];
   - the two halo rings with their heads, strobes and cables.
   Build them unparented, then parent them into Workspace in a temporary Model "W3_Prototype". This is the user-approved transient change.
3. Run the wave motion in Edit mode from a test loop:
   - measure the bar heights over about 10 s at idle amplitude and at max amplitude (min and max z, the max per-frame change, end-to-end gaps between bars);
   - check the ring top against the trough clearance;
   - check the heads' lowest corner against 11 (≥ 11 with HALO_LIFT).
4. Captures, one at a time. Set workspace.CurrentCamera.CFrame, wait 2 s, then capture:
   - docs/detail-captures/5c1-w3-proto-01-wave.jpg: from the pit floor looking up at the line and the rings, at max amplitude;
   - docs/detail-captures/5c1-w3-proto-02-wave.jpg: the same camera about half a wavelength later, so the motion shows as a pair.
   - Send each to the director as it's saved: SendMessage to "uds:/tmp/cc-socks/49521.sock", "BA2 capture 5c1-w3-proto-NN: <absolute path>, wave + halo prototype, camera (world) → (world)".
5. Destroy W3_Prototype and confirm the live Building snapshot is still 13286 / 591439003.
6. Message BA2 ("main") with the measurements, and STOP until BA2 says "go W3".

## Stage 2: the build (after "go W3")
Item 12, the waves:
- Every ceiling LED line (the 9 ECLIPSE_STRIP_X lines over the pit and the 7 CLUB_STRIPS_EXTRA lines) becomes a chain of LedWhite bars:
  - WAVE_BAR 2 long, each tilted to the local slope, meeting end to end;
  - WAVE_LENGTH 16 and WAVE_PHASE_STEP TURN/8 per line (crests running diagonally);
  - the crest at the strip plane (15.9), centre line 15.4, trough centre ≥ 14.9;
  - amplitude WAVE_AMP_IDLE 0.15 to WAVE_AMP_MAX 0.5 from the smoothed RmsLevel (0.07–0.38), WAVE_SWELL_TAU 1.5 s, WAVE_ROLL 3 studs/s.
- One SurfaceLight per line, on a carrier (the light count is unchanged).
- The chase, strobe and pulse of StripMotion must still play along each chain: extend StripMotion, or move the strip logic into the wave driver, keeping STRIP_STROBE as it is (the user's choice).
- The motion is client-side, smooth (integrated phase, low-passed level, a dt clock, one BulkMoveTo per frame for all bars), and nothing replicates.
- Values in Kit/Plan with reasons.
Item 13, the halo:
- REMOVE the truss and its drop cables entirely.
- Add HALO_OUTER (an oval with semi-axes 15 × 30) and HALO_INNER (a circle of radius 8), centred on the pit centre.
- Section HALO_W 1.2 × HALO_D 0.8:
  - segmented bronze bands, Finish ClubHalo = Kit.Palette.Fin (no palette change);
  - a LedWhite glow strip along each inner edge, breathing with the wave's swell (same level, WAVE_SWELL_TAU; no new lights).
- HALO_Z (the underside) = CLUB_RIG_MIN_Z + the head hang (derived from the head's dimensions) + HALO_LIFT 0.1. The ring top must clear the wave trough's underside by WAVE_HALO_CLEAR ≥ 0.3: assert it in code or report it.
- Outer oval: 4 heads at N/S/E/W and 4 strobes on the diagonals. Inner ring: 4 heads on its diagonals and 2 strobes at N/S. Each fixture hangs on a bronze ring clamp.
- 12 fine Stainless cables with ceiling cups and clamps: 8 on the outer oval, 4 on the inner ring.
- The 4 line arrays stay at their corner positions, each on its own pair of cables with ceiling plates; their hang height is derived from a constant, not the truss.
- Plan: replace the CLUB_TRUSS* constants with the HALO_* constants in render_plan.py (draw the rings on the plan), re-run both checks (they must stay 0 below and all targets reached), re-render, and re-export Plan.luau.
- ClubRig: the heads' positions come from the rings now. The VIP sweep is by range per head (already generic). Check that the pools reach the pit and the ledge within each head's range.
- The laser gate must still pass. The lasers now end on the wave bars where they meet them (natural termination).

## Test (unparented, from a cloned kit)
- the full building count + checksum in Studio, plus the in-Studio diff against the live Building, returned as changed-line counts by area (only ECLIPSE may change);
- the slice exact (487 / 393438148);
- 0 unanchored;
- the light and shadow counts;
- parts against the truss's 574;
- the literal grep;
- a fake-client test of the waves and the halo glow: the per-frame change, no jitter, and the heights within bounds.
Write your report to docs/detail-notes/5c1-w3-report.md, and message BA2 ("main") with it and the mirror lengths and checksums. Don't push to the place's DalbitBuild and don't commit; BA2 does both.

## Appendix: changes since this brief was written (read these; they override the text above)
- PUSHING: Rojo is connected. `rojo serve default.project.json` is running from the repo root and the Studio plugin is connected (docs/detail-notes/rojo-setup.md). Saving a mirror under studio/build/ syncs its Source into ServerStorage.DalbitBuild at once. Don't line-patch or retype Sources. Edit the mirrors, then clone ServerStorage.DalbitBuild fresh for each unparented test. While you work, the place's modules hold your work in progress; the live Building doesn't change.
  - Before each test, check in Studio that the module you changed matches its mirror (length/checksum), so you know the sync has landed.
  - A NEW module file needs a node in default.project.json first: ask BA2.
- Studio instance id is now 387e8276-83a5-479a-94f7-78f8ee034af0 (confirm with list_roblox_studios).
- Also fix these in this pass (from the Play check after W2):
  - DROP_RATIO: no drop fired in 92 s of the real track. The fast/slow peaks were 1.344, 1.222 and 1.166 against 1.6. Set it to about 1.3 with a reason (so it fires a few times per minute on this track), or retune the time constants.
  - The LED wall and the console LED face are still the brightest thing in the club (a flat white grid). Lower their base level and peak further, with the values in Kit.
