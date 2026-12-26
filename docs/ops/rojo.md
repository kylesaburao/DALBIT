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

**Shut it down at close-up** (the user, 2026-11-04: "You need to shutdown rojo during closing up. Document this rule."). "Always on" holds while the session runs. When the user asks to close up,
pause or stop, the director stops every serve and the main auto-pull as the last step (`docs/PAUSE.md` step 3.5). They
run detached and outlive the session otherwise.

## How it maps the place

- Modules reach the place through Rojo (7.7.1, installed by Homebrew, with its
  Studio plugin in `~/Documents/Roblox/Plugins`), never by retyping a Source
  through a tool call.
- `default.project.json` at the repo root maps whole directories, not
  files: `studio/build` is `ServerStorage.DalbitBuild` (the `Build` module is
  `studio/build/Build/init.luau`, its children the rest of `Build/`),
  `studio/context` is `ServerStorage.DalbitContext`, `studio/anim/out` is
  `ServerStorage.DalbitAnims`; `studio/display` and `studio/streets` are
  `ServerScriptService.DalbitDisplay` and `.DalbitStreets`. The script
  directories that feed both sides are split: `studio/club`,
  `studio/lifts`, `studio/sound`, `studio/player`, `studio/sky` and
  `studio/npc` are `ServerScriptService.DalbitClub`, `.DalbitLifts`,
  `.DalbitSound`, `.DalbitPlayer`, `.DalbitSky` and `.DalbitNpcs`, and
  each one's `client/` subdirectory is the `ReplicatedStorage` folder of
  the same name. `studio/first` is `ReplicatedFirst` itself (the loading
  screen: the LocalScript `Loading.model.json`, which runs the module `LoadingScreen.luau`; the project emits a `.client.luau` as a Script with RunContext Client, so a LocalScript is a model file); a new file there syncs live like any other.
  `Workspace.README` comes from `studio/readme/README.server.lua`, a symlink
  to the mirror `studio/Workspace.README.lua`. Never the building.
- **Every service is pre-mapped.** Each service a script or asset could go
  into has a directory under `studio/services/`, mapped once in the project
  with `$ignoreUnknownInstances` and no `$properties`. The directories are
  empty apart from a `.gitkeep` (Rojo ignores it), so they add nothing to the
  place until a file lands in them. New code goes here:

  | Service | Directory |
  |---|---|
  | ServerScriptService | `studio/services/ServerScriptService/` |
  | ServerStorage | `studio/services/ServerStorage/` |
  | ReplicatedStorage | `studio/services/ReplicatedStorage/` |
  | ReplicatedFirst | `studio/first/` |
  | StarterPlayer.StarterPlayerScripts | `studio/services/StarterPlayer/StarterPlayerScripts/` |
  | StarterPlayer.StarterCharacterScripts | `studio/services/StarterPlayer/StarterCharacterScripts/` |
  | StarterGui | `studio/services/StarterGui/` |
  | StarterPack | `studio/services/StarterPack/` |
  | SoundService | `studio/services/SoundService/` |
  | Lighting | `studio/services/Lighting/` |
  | Teams | `studio/services/Teams/` |
  | TextChatService | `studio/services/TextChatService/` |

  A new feature is a subdirectory: `studio/services/ServerScriptService/DalbitFoo/`
  is the Folder `ServerScriptService.DalbitFoo`, and its client half is
  `studio/services/ReplicatedStorage/DalbitFoo/`. It syncs live, with no
  project change. A `tests/` directory anywhere under `studio/services/` never
  ships (`globIgnorePaths`). The existing feature directories above
  (`studio/club`, `studio/sky` and the rest) keep their own mappings; add to
  them in place, and never create a `studio/services/` subdirectory with the
  same name as one of their instances (`DalbitClub`, `DalbitSky`, ...): Rojo
  would build two instances of that name side by side. Workspace maps only
  the README.
- **Builders never add a top-level mapping** or otherwise edit
  `default.project.json`. If one is ever truly needed, the director batches
  it into a single planned restart of every serve.
- **New script files sync live.** Drop a file into a mapped directory and
  Rojo picks it up while serving: no project edit, no restart, no reconnect.
  `Foo.luau` is a ModuleScript, `Foo.client.luau` a Script with RunContext
  Client, `Foo.server.luau` a Script with RunContext **Server**
  (`emitLegacyScripts` is false).
- **Per-script properties go in a meta file** beside the script, named
  without the `.server`/`.client` part: `Foo.meta.json` with
  `{"properties": {"RunContext": "Legacy", "Disabled": false}}`. Every
  existing `.server.luau` has one setting RunContext Legacy; give a new one
  the same unless it should run as Server. The Script templates that must
  not run (`Disabled: true`) say so there too.
- **`tests` folders never ship**: `globIgnorePaths` in the project excludes
  `studio/*/tests`. Non-script files (`.py`) are ignored by Rojo.
- **Which side a file lands on is its directory.** In a split directory, a
  file at the top level syncs to `ServerScriptService`, a file in
  `client/` to `ReplicatedStorage` (`globIgnorePaths` keeps `studio/*/client`
  out of the server folder). A file's instance name is its file name, so
  `studio/sky/Sky.server.luau` is `ServerScriptService.DalbitSky.Sky`.
- **Only a project-file change needs a serve restart.** Rojo serve does not
  reload `default.project.json`: a project change needs the director to
  restart `rojo serve` and reconnect. Files and directories added
  inside mapped directories never do.
- **Rojo never deletes what it doesn't map** under the folders and services
  (`$ignoreUnknownInstances`). A script whose file is deleted is removed
  from the place by Rojo while connected. A delete that lands while the serve is down leaves its instance behind when
  the script sat directly under a project-mapped node (`$ignoreUnknownInstances: true`), so remove such leftovers after
  the reconnect through the usual place-write path. Scripts that come from a mapped
  directory don't ignore unknown instances unless their meta file says
  `"ignoreUnknownInstances": true` (`Build/init.meta.json` does): an
  instance put under such a script in Studio, without a file, is deleted on
  sync.
- Workspace is mapped for the README; `$ignoreUnknownInstances` is what keeps
  Rojo off the rest.
- While connected, every mirror that changes on main writes its Source into
  the place at once. So no session edits, checks out, stashes, pulls or
  rebases files under `studio/` in the main checkout; changes arrive there
  only by merges into main. Two-Way Sync stays off.

## Ports

| Port | Serves | Into |
|---|---|---|
| 34872 | main (the main checkout) | MOONLIGHT, placeId `104997607967276` |
| 34873 | the testplace2 worktree (detached at the user's commit) | TestPlace2, placeId `72231162201649` |
| 34875 | the testplace3 worktree (detached at the user's commit) | TestPlace3, placeId `115358272845375` |
| 34874 | the testplace worktree (detached at the user's commit) | TestPlace, placeId `135283198056591` |
| 34876 | the testplace4 worktree (detached at main) | TestPlace4, placeId `132261704591630` |
| 34877 | the testplace5 worktree (detached at main) | TestPlace5, placeId `87187194299516` |
| 34878 | the testplace6 worktree (detached at main) | TestPlace6, placeId `108603495422362` |
| 34879 | the testplace7 worktree (detached at main) | TestPlace7, placeId `111075347620240` |
| 34880 | the testplace8 worktree (detached at main) | TestPlace8, placeId `101926913549033` |

MOONLIGHT is on 34872 (main) only. The scratch places are described in
[studio-mcp.md](studio-mcp.md).

## The director: serving

In Codex use [Codex command lifetime](#codex-command-lifetime) below
when running these steps.

Run the launcher from the main clone (`DALBIT` by default). The MOONLIGHT serve
and auto-pull use the checkout containing the script. Test places use the
sibling directories listed in its `DIR` table.

`tools/director/places.sh` does all of this: `serve <ports>` (34872 also starts the auto-pull), `move <port> <sha>`
(the folder check, the project-file check, the detach and the HTTP check), `status` and `stop`. Its table is the one
source for ports, checkouts and placeIds. The steps it runs:

1. Run `rojo serve default.project.json` from the main checkout, in the
   background. Check it with `curl -s localhost:34872/api/rojo`.
2. Run the auto-pull loop in the background in the main checkout, so a
   builder's push reaches the place in about 20 s without asking:
   `while true; do git fetch -q origin main && git merge -q --ff-only origin/main; sleep 15; done`
3. Reuse healthy services on resume. Start only missing ones.

### Codex command lifetime

The launcher checks each port **before** it exits. In a managed Codex
command, its background processes can disappear as the command session
ends. `nohup` handles a terminal hangup. It does not move a process out
of the command's process group or guarantee survival of session cleanup.
The PID files remain on disk even when the processes have gone.

On 2026-12-21 both ports returned HTTP 200 inside the launcher. The next
check found both listeners absent, HTTP 000 and auto-pull down. A separate
`nohup sleep 30` was alive inside its launching command and gone a few
seconds later, before its timeout. With the command session held open,
both servers and auto-pull stayed alive in that session's process group
even after their parent changed to PID 1. This isolates a command-lifetime
problem without assuming which signal ended the first processes.

1. From the main clone run `tools/director/places.sh status` with access
   to host processes and localhost. A sandbox that blocks `ps` and local
   connections can report HTTP 000 and auto-pull down for healthy services.
   This occurred during the same session while a host check returned 200
   on both ports and found the original processes. In that case rerun
   status with `sandbox_permissions: "require_escalated"` before acting.
   Reuse healthy ports. Run only missing
   ports through the launcher. Include 34872 if auto-pull needs restoring
   (the launcher leaves an answering listener alone).
2. Use a dedicated Codex `exec_command` with `tty: true`, a short initial
   yield (for example `yield_time_ms: 9000`) and host access where required.
   Keep a foreground command alive for the lifetime of the services.
   For example, to start MOONLIGHT and TestPlace together in zsh, use
   the following command. Adapt the ports to the actual assignment.

   ```zsh
   set -u
   ports=(34872 34874)
   tools/director/places.sh serve "${ports[@]}"
   logs=/private/tmp/moonlight-director
   pids=()
   for port in "${ports[@]}"; do
     if [[ -r $logs/rojo-$port.pid ]]; then
       pids+=("$(<"$logs/rojo-$port.pid")")
     fi
     if [[ $port == 34872 && -r $logs/autopull.pid ]]; then
       pids+=("$(<"$logs/autopull.pid")")
     fi
   done
   for pid in "${pids[@]}"; do
     while kill -0 "$pid" 2>/dev/null; do sleep 30; done
   done
   ```

3. The tool should yield a running session ID. Preserve that session.
   In the same tool invocation, after the yield, run a separate
   `exec_command` for `tools/director/places.sh status`. Confirm HTTP 200
   on each requested port and auto-pull up for main. This checks that
   another command can reach the servers. It does not prove plugin sync.
   Immediately follow [Connected, and reconnecting](#connected-and-reconnecting)
   for the newly started listeners. Confirm the lock in each place.
4. If Studio cannot connect, repeat status from outside the serving
   session. For HTTP 000 check the recorded PID with `ps` and inspect
   `rojo-<port>.log` and `autopull.log` in the log directory above.
   If the process is gone, restart the missing service as above. For
   HTTP 200 check the plugin's port, place ID and lock before blaming
   the launcher. Leave healthy listeners running.

Do not interrupt the serving session to free a command slot. On close-up
use `tools/director/places.sh stop` per [PAUSE](../PAUSE.md). The foreground
command exits after its services stop. A new Codex session should check
status before relying on any saved session ID.

## Rojo quirks (the user, 2026-10-31)

- **WebSocket 400 is transient.** A Studio console line `Rojo Disconnected from an error: WebSocket error: 400`
  alone needs no action. Leave the serve and connection alone.
- **A folder vanishing crashes the serve; a file delete doesn't** (the user, 2026-11-06, on the research below). Files
  may be deleted or renamed and merged normally while their folder survives, with no restart or reconnect. Any range
  where a directory disappears crashes `rojo serve` 7.7.x as it reaches a served checkout: deleting a folder, removing a
  folder's last file, swapping `Mod/init.luau` for `Mod.luau`. Such a range needs the director's plan for the serves.
  Check every range before it reaches a served checkout, over the whole tree, since ignored paths are watched too; any
  output blocks it:

  ```sh
  git diff --name-only --no-renames --diff-filter=D <old> <new> | grep / | while IFS= read -r p; do git cat-file -e "<new>:$(dirname "$p")" 2>/dev/null || echo "VANISHES $(dirname "$p")"; done | sort -u
  ```

  For a checkout move, `<old>` is the checkout's HEAD. For a branch about to land, `<old>` is
  `$(git merge-base origin/main HEAD)` (or rebase first): against `origin/main` an unrebased branch shows every folder
  main gained since it branched as vanishing (g2, 2026-11-12).
  Keep a folder at risk non-empty with an ignored placeholder such as `.gitkeep`. Rapid temp-file saves (five or more
  temp + rename in a row) crash it as well, so never write that way inside a served checkout. Implementers list every
  delete and rename they make.
- **A range that deletes and adds files in one folder can leave changes behind** (cause unknown). The serve stays up,
  its tree is right and the deletes land, but some changes in that folder never reach the connected place, and touching
  the files doesn't help. The stale folder need not be the one with the deletes. Seen three times:
  - TestPlace2, 2026-11-06: 22 new `PreparedNumerics` modules were missing.
  - MOONLIGHT, 2026-11-09, brief 53's merge: 18 new `PreparedNumerics` modules were missing, and 7 edited modules in
    `studio/club/client` and `PreparedNumerics` kept their old Source. The live stadium show crashed on the mismatch.
  - MOONLIGHT, 2026-11-13, the rain mask merge (deletes and adds in `studio/sky`): 5 edited modules in
    `studio/sound/client`, a folder with no deletes, kept their old Source; a probe file healed them.

  Each time, adding a new file to each affected folder brought every missing and stale module in within seconds, and
  removing the file cleaned up live. So after any merge or checkout move that deletes and adds files in a folder, compare
  every mapped script's Source size in the place with the disk, not just the touched folder. Take the disk sizes from a
  one-shot `rojo sourcemap`; the place side is `PlayKitSizes.digest(<opts>)` and `.folder(path, opts)` in Edit, with
  `msizes snippet <disk.tsv> --kit-opts` giving the opts. If any differ, add a probe file to each affected folder, recheck, then delete the probes. After a clean full compare, a later move that only edits or adds files in existing folders checks just those folders (`msizes snippet <disk.tsv> --folder <name>`).
  If that doesn't heal it, the director reconnects. Anything that requires the missing or stale modules fails until then, so
  Play and publishing wait until every size matches.
- **Two Rojo plugins loaded double every add** (MOONLIGHT, 2026-11-25: two "Rojo 7.7.1" widgets in PluginGuiService;
  brief 85's landing arrived as 61 duplicate scripts with identical Source, edits single). A size compare with extra
  same-name scripts in the folders a range added points to it. Resolve duplicate plugins with the user before the director reconnects through one
  plugin. A single probe file then gives one instance, and one copy of each pair is deleted before the compare.
- **A stale duplicate can hide beside a synced script** (TestPlace3, 2026-11-09): ServerStorage.DalbitContext held two
  ModuleScripts named StreetKit, the Rojo one and an unmapped older copy left by an earlier build. Rojo keeps unknown
  instances, so the copy survives every sync, and a require by name may get it. When comparing the place with disk,
  list every script by full name and flag any name that appears twice; delete the unmapped copy in the place.
  Likewise a script git deleted while a place was closed (or its serve stopped) stays in the place when the serve
  restarts on the moved checkout (TestPlace6, 2026-11-17: three such scripts); the size compare's place-only rows list
  them, and they are deleted in the place before a Play.
- **The cause** (`rojo-research`, 2026-11-06: reproduced with Rojo 7.7.1 and 7.6.1 outside Studio, source read at v7.7.1).
  `src/change_processor.rs` lines 172 and 179 call `vfs.canonicalize(...).unwrap()` on the live disk for an event that
  arrives after its 50 ms debounce, so a directory already gone panics, and the panic ends the process with
  `called Result::unwrap() on an Err value: Os { code: 2, kind: NotFound }`. Rojo 7.6.1 lacks those calls. It's known
  upstream (rojo-rbx/rojo #1305, #1309, #1314, #1321, #1324, #1338, #1349; fix PRs #1319, #1350 unmerged) and unfixed in
  7.7.1. Move to a release whose changelog names the fix. No project setting prevents it.
- **After a crash** the director restarts the same port and reconnects. The plugin does not retry.

- **An edit to a symlink's target doesn't sync under a running serve either** (MOONLIGHT, 2026-11-16, npc-clock E: `studio/npc/client/NpcAnimNames.luau` links to `../NpcAnimNames.luau`; the target synced, the link kept its old Source). Every landing that edits a symlinked file's target needs the probe-file remedy in the link's folder on each served checkout, and the Source-size check finds any it missed. `find studio -type l` lists the links.
- **A new symlink doesn't sync under a running serve** (b6's TestPlace3 Play run, 2026-11-01): a symlink added under a mapped path after `rojo serve` started never reached the place (the regular file beside it did). Don't add symlinks under mapped paths; use a regular file. A new symlink that is already on a served checkout reaches the place with the probe-file remedy above, no restart (brief 66 step 1's `DalbitShared/BuildingFrame`, MOONLIGHT 2026-11-12); the Source-size check before the next write finds it.

## No more disconnects (the user, 2026-10-31)

"you cannot allow a disconnect again. If a disconnect occurs, consider the ROJO connection lost." Once a place is connected, nothing may stop or restart its serve without a reason. Test-place checkouts move to any commit whose range from the current one passes the folder check in "Rojo quirks", fast-forward or not (the user, 2026-11-07: "Move it", on a checkout sitting on a branch commit main never took in); otherwise they stay put and builders write sources through MCP. Changes to `default.project.json`, and any range where a folder vanishes, need the user's explicit yes first. If a serve dies anyway, the director restarts it and reconnects.

## Connected, and reconnecting

The director connects, reconnects and disconnects Rojo directly through
[Roblox Studio MCP](studio-mcp.md#plugin-windows) without a routine user
prompt. Builders send `ROJO CONNECT NEEDED` and wait for verified sync.
Connection controls do not grant permission to change the game, restart
Studio, save or publish.

1. **Target.** Follow [place access](place.md) in Edit with the holder between
   writes. Match `list_roblox_studios` by placeId to the launcher table,
   checkout and project's `servePlaceIds`. Inspect the Rojo widget and
   session lock. Stop on duplicate widgets, an unexpected endpoint or another
   active session. Reuse a verified connection.
2. **Connect.** On startup, restart or a confirmed drop, verify HTTP 200 at
   `localhost:<port>/api/rojo` for that checkout. In the plugin check
   Two-Way Sync is off and sync confirmation is on. Set and read back
   `localhost` and the assigned port. Click Connect. Review any proposed
   patch against the authorized checkout and mapped paths. Accept only
   expected changes. Cancel and report unexpected or unreadable changes.
   Never override a lock or approve an unknown diff.
3. **Verify.** Require the connected plugin on the intended endpoint, the
   responding serve and a non-nil `ServerStorage.__Rojo_SessionLock.Value`.
   Leave a stale nil lock for Rojo to reclaim. Run the applicable Source-size
   checks above and report the result to the holder. No module pushes or
   dependent builds until verified. Never retype modules to bypass a drop.
4. **Disconnect.** On request, before an authorized restart or at close-up,
   click Disconnect on the matching session if connected. Confirm the plugin returns to
   Connect and the lock is absent or nil. Hiding the widget does not disconnect.
   Leave the server running for a plugin-only disconnect. At shutdown still
   stop the serves and auto-pull per [PAUSE](../PAUSE.md), even if Studio closed.
   Keep connections through compaction.

If MCP cannot act safely, tell the user the place, port and exact blocker.
Ask for the missing action only when needed, then verify again before
resuming dependent work. Never use Codex Computer Use.

## Worktrees and main

- **Worktree agents can't run git on the main checkout** (they can't
  `git -C` into it from their worktree). A builder that runs agents in their
  own worktrees merges their branches into main itself (fast-forward), and
  that merge is what Rojo syncs. Merging is in
  [merge-and-record.md](merge-and-record.md).
- **`require` caches modules for the whole Edit session**: after a sync,
  require a fresh clone ([build.md](build.md)).

## The test places' project files

Each test-place worktree serves an untracked `testplace.project.json`: its `default.project.json` with `servePlaceIds` pinned to that place. A director-run loop regenerates it within about 5 s whenever a checkout changes `default.project.json`. Rojo serve does not reload a changed project file: a branch that changes `default.project.json` (only the director's batched changes do; a new, moved or renamed file or directory in a mapped directory needs none) needs the director to restart that port and reconnect the place. The same holds for MOONLIGHT on 34872 when such a change merges to main: the director pauses the auto-pull loop, merges, restarts `rojo serve`, and reconnects.

- A worktree or branch cleanup never removes a `k-bbq-roblox-testplace*` checkout, served or not: `places.sh serve` expects it (2026-11-16: a merged-worktree cleanup removed testplace4, 5 and 8; the director recreated them with `git worktree add --detach`).
- Rojo syncs scripts, not built geometry: a test place's Building stays as last built. A Play that reads build output (tables, rig attributes, spots) first rebuilds that place's Building from the checkout under test; a runtime error that MOONLIGHT's Building doesn't show is checked for this before any code guard is written (2026-11-16: RigCache:133 nil on test places built before 2861384e6).
- A move `places.sh move` refuses for a vanishing folder: stop that serve (`kill $(cat /private/tmp/moonlight-director/rojo-<port>.pid)`), `git worktree remove` the clean checkout and `git worktree add --detach` it at the target (a `git checkout` there is hook-blocked), `places.sh serve <port>`, then the director reconnects and the place holder runs the size compare by hand (2026-11-16, TestPlace6). A vanishing folder on main blocks every open test place behind it, so restart them all in one step for one reconnect round (2026-11-19).
- Only the director moves a test-place checkout, after the folder check in "Rojo quirks" passes; a range that fails it means stopping and restarting that place's serve in the same step, requiring a reconnect. To try other code in a test place without moving the checkout, write the script sources through MCP; the test place isn't saved.
- A folder vanishing on main crashes a live `rojo serve` the same way, requiring a reconnect. Builders tell the director before merging such a change. File deletes and renames that leave their folder in place, and adding and editing files, are safe.
