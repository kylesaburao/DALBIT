# Rojo

Open when a module or the README must reach the place, when the director
starts or resumes, or when the plugin drops. The project, its design and the
offline proof are in [`docs/detail-notes/rojo-setup.md`](../detail-notes/rojo-setup.md).

## Who runs it

**Rojo is the director's and always on** (the user, 2026-10-30: "You should
hold ROJO open rather than delegating because if b1 doesn't need it, then it
decides to shutdown then my intent was not met."). The director keeps
`rojo serve` running at all times from the main checkout and never stops or
repoints it for a builder (the user, 2026-10-30: "DO NOT LET BUILDER ASK YOU
TO STOP. BUILDERS WORK ON WORKTREE, THEN THEIR CHANGES ARE MERGED INTO
MAIN"). It is the director's only write path into the place.

Builders work in their own worktree and go live by merging into main. They
never start, stop or repoint Rojo.

## How it maps the place

- Modules reach the place through Rojo (7.7.1, installed by Homebrew, with its
  Studio plugin in `~/Documents/Roblox/Plugins`), never by retyping a Source
  through a tool call.
- `default.project.json` at the repo root maps every `ServerStorage.DalbitBuild`
  module (`Plan`, `Kit`, `Snapshot`, `Build` and its children),
  `ServerStorage.DalbitContext`'s modules (the context, the ground district,
  the Sky Garden and `Build5o`, with their Script templates),
  `Workspace.README` (from `studio/readme/README.server.lua`, a symlink to
  the mirror `studio/Workspace.README.lua`), `ServerStorage.DalbitAnims`, and
  the runtime scripts in `ServerScriptService` and `ReplicatedStorage`
  (`DalbitClub`, `DalbitLifts`, `DalbitSound`, `DalbitSky`). Never the
  building. The file is the list.
- `"servePlaceIds": [104997607967276]`: the plugin refuses to sync into any
  other place.
- **Rojo never deletes what it doesn't map** (`$ignoreUnknownInstances` on
  every node). A script whose node leaves the project stays in the place:
  delete it there by hand, with the user's yes, and confirm the folder's
  children equal the project's nodes. A new module file needs its node in
  `default.project.json` before it syncs.
- Workspace is mapped for the README; `$ignoreUnknownInstances` is what keeps
  Rojo off the rest.
- While connected, every mirror that changes on main writes its Source into
  the place at once. So no session edits, checks out, stashes, pulls or
  rebases files under `studio/` in the main checkout; changes arrive there
  only by merges into main. Two-Way Sync stays off.
- Tell the user to save after any durable push.

## Ports

| Port | Serves | Into |
|---|---|---|
| 34872 | main (the main checkout) | DALBIT, placeId `104997607967276` |
| 34873 | the testplace2 worktree (detached at the user's commit) | TestPlace2, placeId `72231162201649` |
| 34874 | the testplace worktree (detached at the user's commit) | TestPlace, placeId `135283198056591` |

DALBIT is on 34872 (main) only. The scratch places are described in
[studio-mcp.md](studio-mcp.md).

## The director: serving

1. Run `rojo serve default.project.json` from the main checkout, in the
   background. Check it with `curl -s localhost:34872/api/rojo`.
2. Run the auto-pull loop in the background in the main checkout, so a
   builder's push reaches the place in about 20 s without asking:
   `while true; do git fetch -q origin main && git merge -q --ff-only origin/main; sleep 15; done`
3. A new or resumed director restarts both at once.

## Connected, and reconnecting

Only the user can press Connect in Studio's Rojo plugin, and Rojo's
connection ends when Studio closes or `rojo serve` stops.

- **Connected** means all three hold: the session lock
  `ServerStorage.__Rojo_SessionLock` exists, `curl -s localhost:34872/api/rojo`
  answers, and the lock's Value is set.
- **A stale session lock.** If the place was saved while connected, the lock
  is saved with it and is still there after a restart, with its Value nil:
  no session is live. Leave it, don't delete it; the plugin takes it over on
  Connect (seen at the 5c1 resume).
- **When the plugin drops** (a builder sends `ROJO CONNECT NEEDED`, or a Studio
  restart is due), the director:
  1. checks the three conditions above;
  2. makes sure `rojo serve` is running (step 1 of serving);
  3. asks the user right away, with `AskUserQuestion`, to press Connect in
     the Rojo plugin (Plugins tab) with Two-Way Sync off, and to reply when
     it is connected; then relays the reply. These block the builder's
     module pushes.
- Until Rojo is connected, push no modules and build nothing that depends on
  a module change. Never retype modules through a tool call as a stand-in.

## Worktrees and main

- **Worktree agents can't run git on the main checkout** (they can't
  `git -C` into it from their worktree). A builder that runs agents in their
  own worktrees merges their branches into main itself (fast-forward), and
  that merge is what Rojo syncs. Merging is in
  [merge-and-record.md](merge-and-record.md).
- **`require` caches modules for the whole Edit session**: after a sync,
  require a fresh clone ([build.md](build.md)).

## The test places' project files

Each test-place worktree serves an untracked `testplace.project.json`: its `default.project.json` with `servePlaceIds` pinned to that place. A director-run loop regenerates it within about 5 s whenever a checkout changes `default.project.json`. Rojo serve does not reload a changed project file: a branch that adds or moves a mapping (a new script file) needs the director to restart that port, and the user then reconnects the place. Tell the director whenever your change adds a mapping, before you rely on it. The same holds for DALBIT on 34872 when such a change merges to main.
