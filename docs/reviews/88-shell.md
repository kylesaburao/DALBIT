# Brief 88 shell and Settings pre-Play review

Reviewed hud88 from 8820e747d through 2f9fa4c3c against brief 88 including item 12, the approved plan phase 1 and the local boards. Two findings at this revision.

1. **High — Hidden Settings can keep input holds.** In `studio/player/client/Settings.client.luau:261–269`, `HudModal.shared().hold(SELF, open)` and `HudFocus.enter(panel, disc.root, edge.close, first)` follow requested open state. Lines 314–333 call `HudLayout.panel(..., metrics.Gap, anchor, center)` without the optional minimum and handle a rejected claim with `panel.Visible = box ~= nil` and a warning alone. Wide chat can leave the meter narrower than its label and readout combined. If a higher priority reservation overlaps the pinned panel, the solver hides Settings while the mouse remains free and the focus surface stays registered. On phones, cover also keeps Jump disabled (`Sprint.client.luau:167–168`, `JumpHold.set(humanoid, JumpHold.Reason.Cover, covered)`). Enforce minimum usable space and release input ownership whenever the window cannot be shown.
2. **Low — Header and disc disagree about the Settings symbol.** `docs/ui-spec/88/index.dc.html:145,171` uses three sliders for both. `studio/player/client/HudPaneHeader.luau:178` calls `HudIcons.new(box, spec.icon, { size = size })`, resolving the cog at `HudIconShapes.luau:79`. The disc uses `glyph = EdgeIcons.Art[opts.icon]` at `EdgeDisc.luau:350`, resolving the sliders at `EdgeIcons.luau:12`. Opening Settings visibly switches symbols. Share the board glyph for this header and disc.

## Verified offline

- Inspected the controls, reservations, focus, Settings data path, prompts, sprint and loading changes. The runtime diff leaves server settings, commercial rules, palette, finish and lighting intact. `git diff --check 8820e747d HEAD -- studio` was clean.
- Rechecked two corrections during review. cb5031479 creates an opening anchor, samples the rail before phone cover and reuses the top across tabs. 2f9fa4c3c applies the tested offset, width and thickness to the actual slider rail.
- Ran `luau studio/player/tests/<name>.luau` for hud_layout (20), hud_modal (7), hud_viewport (9), hud_pane_header (3), hud_notice (4), hud_focus and hud_controls. All seven passed.

No Studio access or heavy runs in this assignment. No live evidence for font fit, actual selection and drag behavior, first person, chat and movement coexistence, device changes, camera replacement, respawn, remote persistence or loading timeout. Read the matrix tests without running the fixture bundles. No geometry edits to assess, no place snapshot, locks, joints, anchoring or construction checks performed.

## Resolution at e01698cb0

**Pass for Play.** Both findings closed by source inspection. In 5dcdfbf7c Settings passes a content minimum, declines zero-sized boxes and ties drag, phone cover, mouse hold and focus to the solved panel visibility. In e01698cb0 the header and disc both supply EdgeIcons.Art. I also inspected the coalesced reservation cleanup and repeated the runtime diff whitespace check through e01698cb0. The live verification limits above remain.
