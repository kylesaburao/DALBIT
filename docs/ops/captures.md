# Captures

Open before you take or send a capture. Only the place holder, or its
subagents, takes captures in MOONLIGHT ([place.md](place.md)).

## How many

A few showcase shots per phase, not a per-zone before/after set (the process
rules).

## Taking one

- Take captures one at a time: a hung `screen_capture` costs a 5-minute
  timeout. If one hangs, stop it (TaskStop) and retake the shot.
- **`screen_capture` lights the scene from the editor camera, not from the
  capture camera.** It moves the camera only for the shot, but Studio picks
  the local lights to render (and their shadows) from where the editor
  camera really is, so a lit view far from it comes out with missing or
  wrong lights. Move the editor camera to the view first
  (`workspace.CurrentCamera.CFrame`), wait about 2 to 2.5 s, then capture at
  the same position:
  ```lua
  workspace.CurrentCamera.CFrame = CFrame.lookAt(Vector3.new(70, 30, -165), Vector3.new(70, 22, -215))
  task.wait(2.5)
  ```
  The puck test's camera script is
  `docs/detail-notes/5c1-tools/tablelights/stage2-camera.luau`. Lit captures
  from before phase 5b were taken without this; retake a "before" view
  rather than compare with them.
- `screen_capture` returns a 1830 × 1080 JPEG. Hide the avatar
  (`Transparency` 1, Play only) or park it out of frame.
- **Saving a capture**: `screen_capture` returns the image with a line
  `[Image: source: <path>]`, the JPEG it saved locally. Copy that file into
  the phase's captures folder under its record name
  (`cp "<path>" docs/detail-captures/<name>.jpg`); that copy is the saved
  capture. It stays local: git ignores capture images (below).

## Captures are ephemeral

Capture images are local diagnostic files. `.gitignore` keeps every
`.png`/`.jpg` under `docs/*-captures/` and all of `docs/feedback-screenshots/`
out of git, and none are in the history. A capture exists only on the machine
and checkout that took it, and may be gone later.

- A doc or report that refers to a capture gives its path and says in words
  what it shows (the finding, the camera position), so it still reads when
  the file is missing.
- Never commit a capture: no `git add -f`, and no copying one to a tracked
  path to get it into git.
- Never make a decision record, gate or tool depend on a capture file.
- Images that are part of the design (the HUD spec in `docs/ui-spec/`,
  `reference-images/`, the images in `docs/detail-notes/`, the plan render
  `plans/sky-junction-c3.png`) are committed as usual.

## Quirks

- A flat dark-grey frame with only the HUD drawn means the place's Studio window is covered or minimized: ask the user
  to bring it to the front. The reliable Play form: set the camera Scriptable at its CFrame, wait 2.5 s, then
  `screen_capture` with no camera argument (the camera-argument form lit the GUST park wrongly; gust, 2026-11-16).
- `screen_capture` failed in one Play session ("missing field `data`") and
  worked again after stopping and restarting Play.
- `screen_capture` timed out with many parts loaded. TaskStop the hung call
  and take it again, one capture at a time.
- **`screen_capture` doesn't draw prompt billboards** (the house prompt pill, HousePrompts; brief 86, 2026-11-27):
  check a prompt's look with a client recorder of its instances instead.
- **`screen_capture` ignores a client Scriptable camera.** Aim it with a
  camera position instead; for a moving craft, aim about 1.5 s ahead of it.
- **`screen_capture` can miss moving SpotLight pools** that render in the
  live view: the moving heads' pools were missing from the Play captures
  after W1 (`5c1-play-01`, `-02`) while the user saw them live. Judge moving
  light in Play with the user, not from captures alone.
- **Measure the haze with camera-only captures**: no parts written, only
  `screen_capture` camera positions at set distances from the building (the
  massing and its contrast against the fog), and from higher up at a slant
  (README §16: captures 00a–00d).

## Sending

- The builder sends every capture to the director as it is taken, with its
  absolute path and camera position. The user can't see SendUserFile cards
  from a builder or other subagent session (2026-10-30: the user "could not
  see the images you sent directly"), so images reach them only through the
  director.
- **Check before sending** (the user, 2026-11-07, on the STAFF panel sketch:
  "take a screenshot of the artifact before proposing it"). Render or
  screenshot a sketch, page or UI look first, then check it yourself for
  padding, margins and text fit before the user sees it.
- **Send photos, not questions** (the user, the same day: "Send photos don't
  invoke ask user questions"). The director sends the images the user must
  judge with SendUserFile and waits for their reply; a look never goes in an
  AskUserQuestion.
- **A job of many renders opens once** (brief 61's meshes, 2026-11-10: "You
  never showed the renders anywhere", when only paths were listed, then
  "don't keep opening. wait until everything is done"). Hold the renders
  until the whole job is rendered, copy them to
  `$MOONLIGHT_ROOT/uploads/review-<job>/` and `open` them in
  Preview in one go, then ask for the review in one plain chat message. Fixes
  after the review get one more combined look. Paths in chat don't count as showing.

## Where they are kept

Verification views are kept locally per phase (ephemeral, above): `docs/slice-captures/`,
`docs/kit-lock-captures/`, `docs/shell-captures/`,
`docs/fitout-main-captures/` (phase 3; plan crops in its `plan/` folder),
`docs/fitout-lower-captures/` (phase 4; plan crops and the §4 proposals in
`plan/`, the facade tint test in `tint/`), `docs/context-captures/` (phase
5a; the haze tests, test towers and first ring at the top level, the plan
sketch in `plan/`, the signature towers' elevations, in-place test and ring
captures in `signature/`), `docs/lighting-captures/` (phase 5b) and
`docs/detail-captures/` (phase 5c and later; files named by phase, `5c1-*`,
plan crops in `plan/`). The camera positions of the phases up to 5c1 are in
SESSION-LOG. Camera positions up to phase 4 are given in plan coordinates
(x, y, z) and passed as world (x, z, −y); the context's and phase 5c1's are
recorded in world coordinates.
