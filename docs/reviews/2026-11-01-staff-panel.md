# STAFF panel review (2026-11-01)

Read-only review of the staff menu (the sky panel), requested by the user: "Please run agent to review the staff menu
code - it just seems buggy in general". Reviewer: the `reviewer` subagent, on main at 3ca0a197. Nothing was edited,
committed or run in Studio.

Scope read in full: `studio/sky/client/SkyPanel.client.luau`, PanelUi, PanelFrame, PanelLayout, PanelTime, PanelRain,
PanelDrones, PanelMusic, PanelCrowd, CrowdRow, PanelLights, LightsRow, PanelBanner, PanelVisit, VisitRow,
PanelTeleport; the shared components they draw with (`studio/player/client/HudChips.luau`, `HudTracks.luau`, the
relevant parts of HudText, HudInputs, EdgeSlot, EdgeDisc); the server (`studio/sky/Sky.server.luau` request path,
`SkyStaff.luau`, `SkyDrones.luau`); the far ends (`studio/club/ClubLights.luau`, `club/client/ClubLightsNames`,
`ClubLightsConfig`, `ClubLightsRules`, `ClubLightsRig.client`, `ClubBlasts`; `DalbitCeleb/CelebRules` and
`CelebRuntime.visit`; `studio/sound/Playlists` attribute writers). Specs: `docs/detail-notes/b4-features-design.md`
section 1, `docs/prompts/36-hud-pass.md` panel 04 and answers 12 and 20, `studio/Workspace.README.lua` staff panel
section.

## Verdict

Not a pass. Eight findings: two High, four Medium, two Low. The user's four symptoms map as follows:

- 1 (no hand cursor until a click): root cause **not established** from code; one structural candidate, see the
  "Hover cursor" section below.
- 2 (needs 2 or 3 clicks): findings 1, 2 and 5, made worse by finding 4 (no press feedback anywhere).
- 3 (FOG BLAST acts like a toggle): finding 3. Its length is right (6 s); it sits on the modes' channel.
- 4 (CONFETTI doesn't light): finding 4. By design in the code (`PanelLights.luau:8-9`), and no chip on the panel has a
  press look at all.

## Findings

### High

**1. VISIT: the act on stage can't be sent home from its row.**
`studio/player/client/HudTracks.luau:332-335`:
```
button.Activated:Connect(function()
    if list.selected == index then
        return
    end
```
`studio/sky/client/PanelVisit.luau:107` selects the first act in (`ui.hudTracks.choose(list, view.selected, ...)`,
`PanelLayout.luau:201`: `selected = if firstIn ~= nil then firstIn else firstWait`) on every refresh. The server's
rule is that a second press on an act that's in sends it home
(`services/ServerScriptService/DalbitCeleb/CelebRules.luau:26`, `CelebRuntime.luau:221-223`).
Scenario: staff press SEOAH, she arrives and her row shows ON STAGE (selected). They press her row to send her home:
the press is swallowed on the client, nothing is sent, and they press again and again with no result. The same
applies to a WAITING row (also selected). With two acts in, the second one's row does send home, so the behaviour is
inconsistent too. Only `/visit` in chat works.
Direction: a list box whose selected row is also a live action needs the press to reach onSelect.

**2. Server drops are silent, and tabs revert straight after the tap.**
`studio/sky/Sky.server.luau:863-883`: every request shares one per-player gap (`Kit.Atmosphere.Staff.gap`, 0.5 s,
`Kit.luau:1374`) across all request types and chat commands, and any drop (gap, not staff, event-night lock, bad
value) returns with no word:
```
if previous ~= nil and now - previous < A.Staff.gap then
    return
end
```
On the client, `HudTracks.luau:216-219` selects the tab before onSelect, then PanelTime (`PanelTime.luau:31`),
PanelRain (`:26`) and PanelCrowd (`:62`) call `changed()`, whose refresh re-selects the server's value at once. So a
tab shows the server's state until the echo, and a dropped request looks exactly like a missed click.
Scenario: staff tap RAIN ON then, within half a second, TIME NIGHT. The second request is dropped; the NIGHT tab never
lights; they tap it again and it works. The same happens for any two controls pressed in quick succession (SKIP then
a track, two LIGHTS cues). Teleport refusals (`SkyStaff.luau:152`: seated, in a lift, dead, already moving) also
show nothing.
Direction: refusals the staff can cause by normal use need an answer the panel shows (VISIT already has one,
`VisitAnswer`), or a gap that doesn't span different controls.

### Medium

**3. FOG BLAST shares the light modes' channel and cancels whatever cue runs.**
`studio/club/ClubLights.luau:66-72`: only CONFETTI gets its own channel; FOG writes the same Kind, Until and At as the
modes:
```
if kind == Names.Kind.Confetti then
    life:SetAttribute(A.ConfettiAt, at)
    return true
end
life:SetAttribute(A.Until, at + Config.Span[kind])
life:SetAttribute(A.Kind, kind)
```
`ClubLightsRules.luau:112-113` gives FOG the rig cue Music. The panel lights it like a mode
(`PanelLights.luau:95`, lit until Until) and un-lights AUTO.
What the code does: FOG runs exactly `ClubLightsConfig.Span.Fog` (6 s), then the haze machines get their own rate
back; so the length matches the spec ("the haze machines puff hard for 6 s", `b4-features-design.md:27`). What reads as
a toggle: it is drawn and stored as a mode. Scenario: a BLACKOUT DROP is holding the rig dark for the next drop;
staff press FOG BLAST; the rig comes straight back to Music and the blackout is lost; the panel shows FOG BLAST lit,
AUTO dark, for 6 s. Same for a running STROBE BURST or LASER SWEEP.
Direction: decide with the user whether FOG BLAST is a puff beside the modes (its own channel, like CONFETTI) or a
mode; the spec text describes a puff.

**4. CONFETTI, and every other one-shot, gives no feedback on press.**
`studio/sky/client/PanelLights.luau:8-9`: "CONFETTI, a burst, is never lit." `ClubLights.luau:66-68` writes only
`LightsConfettiAt`, which the panel doesn't read. `HudChips.luau:28`: "No hover change (the spec has none on chips)",
and `HudText.luau:309` turns `AutoButtonColor` off. The burst falls only over the club pit (`ClubBlasts.luau:1-4`).
Scenario: staff on the main floor press CONFETTI: nothing on the panel changes and nothing is visible, so it looks
broken and they press again. SKIP, SEND, RANDOM and the TELEPORT chips also have no press look, which adds to "needs
2 or 3 clicks". The code matches its own header here, so this is a spec gap rather than a slip.
Direction: show CONFETTI from the server's state (ConfettiAt), consistent with "follows the state, never the tap";
whether one-shot chips get a press look is the user's call.

**5. MUSIC list boxes jump back to the playing row on every panel refresh.**
`studio/sky/client/PanelMusic.luau:149-157` runs `keepInView` for every zone on every refresh, and the panel's
refresh fires from every section: any SoundSync attribute (`:122-129`), the LIGHTS cue's end, the banner's end,
drones, crowd, visits, and after each tap.
Scenario: ECLIPSE is playing row 2; staff scroll its list to row 9 and press it. The press's own `changed()`
(`:81`) runs refresh before the server's echo, the playing row (2) is out of view, so the list scrolls back to it
under the cursor; then the echo scrolls again to row 9. Any unrelated refresh while they are scrolling (a cue
ending, another zone changing track) also snaps it back, so a row press can miss or land on the wrong row.
`Workspace.README.lua:3446` says the playing row is "scrolled to when it changes"; the module header says "on every
refresh". Code and README disagree.
Direction: scroll only when the playing row changes, as the README says.

**6. LIGHTS lit state drifts from what the rig shows.**
The panel lights a cue until its `Until` (`LightsRow.lit`, `PanelLights.luau:63-67`). BLACKOUT DROP's Until is its
32 s give-up (`ClubLightsConfig.luau:23`), but the rig hands back at the drop (`ClubLightsRules.luau:76-78`).
LASER SWEEP is lit for `Span.Sweep` (15 s) while the rig runs 8 bars at the track's tempo
(`ClubLightsRules.sweepEnd`).
Scenario: staff press BLACKOUT DROP; the drop hits 4 s later and the lights fire; the panel still says BLACKOUT DROP
lit for another 28 s, AUTO dark. At 100 BPM the sweep runs 19 s while the chip goes dark at 15 s.
Direction: the published end should be the end the rig uses, or the chip should read the rig's own end.

### Low

**7. BANNER clears the typed text before the server accepts it.**
`studio/sky/client/PanelBanner.luau:37-40`:
```
if string.match(box.Text, "%S") ~= nil then
    ui.ask(N.Request.Banner, box.Text)
    hud.text(box, "")
```
A gap drop (finding 2) or a filter failure (`Sky.server.luau:593-596`, a server warn only) loses the message; the
staff see an empty field and no banner.
Direction: clear on the server's acceptance, or keep the text on a refusal.

**8. Code quality.**
- `PanelMusic.luau:116`, `PanelCrowd.luau:70`, `PanelVisit.luau:77` spawn `WaitForChild` threads that aren't
  cancelled with `ui.scope` (PanelLights does cancel its finder, `PanelLights.luau:87-89`). If the panel is cleaned
  before SoundSync, the crowd Configuration or the celeb State arrives, the late thread adds connections to the
  cleaned scope (`Scope.clean` leaves it usable), which nothing cleans again.
- `PanelTeleport.luau:37` hard-codes black (`Color3.new()`) and `:62` builds its own TweenInfo easing beside
  PanelUi's `ui.fade`; the two fade times are Kit's, the easing isn't.
- `LIST_SEPARATOR = ","` is defined four times for the same published format: `PanelUi.luau:177`, `SkyStaff.luau:43`,
  `VisitRow.luau:19` and `Sky.server.luau:190`. One owner should name it.
- `PanelVisit.luau:103-105` rebuilds every list row when any row's state changes (`HudTracks.items` destroys the
  buttons), so a hover or press in progress on that list is lost at that moment. Minor; rows are few.

## Hover cursor (symptom 1): not established

What I ruled out from the code:
- Controls are not rebuilt on refresh or attribute changes: chips (`HudChips.chip`) and tabs (`HudTracks.tabs`) are
  built once; refresh only repaints them. Only VISIT's list rows are rebuilt, and only when the visits' state changes.
- Presses use `Activated` throughout (HudChips, HudTracks, EdgeDisc, the disc's toggle in `SkyPanel.client.luau:158`);
  no `MouseButton1Click`.
- No Active frame sits above the controls inside the panel's own ScreenGui (disc, then the CanvasGroup; the sheet,
  sections and rules are transparent, non-Active Frames behind or beside the chips).
- No script overrides the mouse icon (`MouseIcon`/`MouseIconEnabled` appear only in PhotoCamera).
- The DANCE panel is built the same way (CanvasGroup, ScrollingFrame, EdgeDisc, HudChips), so the structure itself
  isn't unique.

The one staff-only structural difference: `studio/sky/client/PanelTeleport.luau:27-41` makes a second ScreenGui,
`TeleportFade`, one DisplayOrder above the panel (above every house HUD: they all use `Kit.House.HudDisplayOrder`),
holding a full-screen black Frame that is always Visible with BackgroundTransparency 1, created at build for every
staff client and never disabled (PhotoCamera has to special-case it, `Workspace.README.lua:5501`). Clicks pass
through it (non-Active), which fits "the click works"; whether the engine's hover state, and so the hand cursor, also
passes through I could not confirm offline. Caveat: it covers the MOON and DANCE panels too for the same staff
account, so if those show the hand for that account, this isn't the cause. Enabling the fade's ScreenGui only during
a fade is worth doing on its own merits either way.

## What I verified myself

- Offline tests, from the repo root:
  - `luau studio/sky/tests/panellayout.luau`: 19 passed, 0 failed.
  - `luau studio/sky/tests/panelwidth.luau`: 5 passed, 0 failed.
  - `python3 studio/gates/luau_bundle.py studio/sky/tests/staff.luau studio/build/Plan.luau kit`: 24 passed, 0 failed
    (includes the LIGHTS request and lit-chip tests).
  - `luau studio/club/tests/clublights.luau`: 11 passed, 0 failed.
  They pass, and none of them covers findings 1 to 6: those are in the wiring between pure modules and the shared
  components, or in what the spec asks.
- Server permission and validation: every target in `Sky.server.luau:792-857` checks its value with `StaffRules`
  (`cue`, `music` against the zone's list in force, `banner` length) before `set`; `request` checks `mark(player)`
  (owner or group member) and the event-night lock; chat commands go through the same `request`. Teleport floors come
  from the Panel's list; banners are filtered for broadcast; LIGHTS kinds are checked against `ClubLightsNames.KINDS`.
  No trust gap found.
- FOG length: `ClubLightsConfig.Span.Fog = 6`; the rig blows only while `now < Until` and restores each emitter's own
  rate and speed after (`ClubLightsRig.client.luau:86-101`, `:213-221`).
- Lights requests are one-per-tap: `ui.actions` maps each chip's index to `ClubLightsNames.KINDS` in order
  (`PanelLights.luau:51-53`); no duplicate connections.

## Not checked

- Anything live: no Studio, no Play, so the cursor behaviour and the real round-trip timing are unconfirmed.
- The code-quality gate was not run; this review read the code against the rules instead.
- Haze emitter Lifetime (how long the puffed fog lingers after 6 s) is a Build value I didn't trace.

## The user's answers (2026-11-01)

- Fog runs on top of the running cue on its own channel ("Run on top").
- Multi-click: it happens on all controls (the MUSIC list and skip and the LIGHTS row included), with no pattern on when.
- Click limit: "Per control, no drops": each control has its own short limit, so clicking different controls quickly
  always works; a too-fast repeat of the same control is queued and applied, never silently lost.
- VISIT: pressing the ON STAGE row again sends the act home, as the server already expects.
- Hover cursor, after b3-staff (18265cb2, the plain Frame root): "it seems fixed on studio" (the user, 2026-11-01, MOONLIGHT
  in Studio Play). So the CanvasGroup root was the cause; the DANCE panel (DanceHudView.luau:110) gets the same change.
