# Rojo setup: the build kit's modules as files

Written by BA2's tooling agent. Goal: push the module scripts into the place from their mirror
files through Rojo, instead of retyping them through `execute_luau`. Nothing here has connected
Rojo to Studio or written to the place; the first connect needs the user's yes, and BA2 asks for
it.

Tools: Rojo 7.7.1 (`rojo` on PATH) and its Studio plugin (visible after a Studio restart).

## The project file: `default.project.json`

It maps 23 scripts, and nothing else:

- `ServerStorage.DalbitBuild` (Folder): `Plan`, `Kit`, `Snapshot` (`studio/build/*.luau`) and
  `Build` (`studio/build/Build.luau`) with its 16 children (`studio/build/Build/*.luau`): the
  ModuleScripts `Club`, `Core`, `Facade`, `Fitout`, `Furniture`, `Props`, `Raft`, `Stair`,
  `Structure`, `Surfaces`, `Walls` and the Script templates `ClubMuffle`, `ClubRig`, `DoorSwing`,
  `SeatResponse`, `StripMotion`.
- `ServerStorage.DalbitContext` (Folder): `Context`, `ContextPlan` and the Script template
  `TaxiMotion` (`studio/context/*.luau`; the `.py` files there are not mapped).

Design:

- **One node per file.** Every script is its own node with a `$path` to its mirror file. `Build`
  is a node whose `$path` is `Build.luau` and whose children are listed one by one, because the
  mirror keeps `Build.luau` next to a `Build/` folder (Rojo's own convention would be
  `Build/init.luau`). No mirror file is renamed and no `.meta.json` is added.
- **`"$ignoreUnknownInstances": true` on every node**: the DataModel, ServerStorage, both
  folders, `Build` and each of the 23 script nodes. Rojo never deletes an instance it doesn't map,
  under any of them (backups such as `ServerStorage.DalbitBuild_*`, the `Building_*` folders and
  everything outside ServerStorage are untouched). The leaf nodes carry it too: without it Rojo
  would delete any child sitting under a module in the place.
- **`"emitLegacyScripts": false`, and every Script states its class settings.** With
  `emitLegacyScripts` true (Rojo 7's default), `*.client.luau` builds a **LocalScript**, the wrong
  class for the client templates; `*.server.luau` builds a Script with RunContext Legacy. With it
  false, `*.client.luau` builds a Script with RunContext Client and `*.server.luau` a Script with
  RunContext Server. Both were tested on the mirror files. The project sets it false and gives
  each of the six Script nodes `$properties` with `RunContext` and `Disabled`, the values the
  place has: `Client` and `Disabled: true` for ClubMuffle, ClubRig, StripMotion and TaxiMotion;
  `Legacy` and `Disabled: false` for DoorSwing and SeatResponse. The output never depends on the
  file suffix. `Disabled` is the name Roblox serializes in model
  files (`Enabled` is its runtime form).
- **`"servePlaceIds": [104997607967276]`**: the plugin refuses to sync into any other place.
  `placeId` and `gameId` are not set (the plugin would write them on connect).
- The project emits only `Name` and `Source` for a ModuleScript and `Name`, `Source`,
  `RunContext` and `Disabled` for a Script (checked in the built file and in the served tree).
  Rojo's sync compares only the properties a node emits, so it should leave every other property,
  attribute and tag alone; step 5 of the first connect checks that.

### Never map

The project maps these modules, `Workspace.README`, and every service a script could go into, pre-mapped to empty directories under `studio/services/` (the user, 2026-10-30, yes to pre-mapping every service so new features never need a serve restart; table in `docs/ops/rojo.md`). Every node carries `$ignoreUnknownInstances` and no `$properties`, so a mapped service keeps its children and its values (Lighting stays frozen). The README node (the
user, 2026-10-29: "Why can't you just use ROJO?") is a Script with RunContext Legacy and Disabled
true, from `studio/readme/README.server.lua`, a symlink to the mirror `studio/Workspace.README.lua`
(Rojo makes a Script only from a `.server` file name). Its `Workspace` parent and the node itself
carry `$ignoreUnknownInstances`, so nothing else in Workspace is touched (checked at the first
connect: Building and DalbitContext snapshots unchanged). Never add the building
(`Workspace.Dalbit.*`) or its backups, never put `$properties` on a service node, and never add a
top-level mapping (the director batches any truly needed one into a single planned restart): the building is built by `Build.building` and checked by its snapshot, never synced
from files. Rojo reloads a changed project tree only on a restart of `rojo serve` and a new
Connect. The symlink needs a checkout that keeps symlinks (git `core.symlinks` true; macOS does):
without them the file holds the path text and Rojo would push that as the README. Rojo watches
the symlink's path, not its target: if a README edit doesn't reach the place, run
`touch -h studio/readme/README.server.lua`, then confirm by checksum. Any further change to this rule needs the user's yes.

## Offline proof

`rojo build default.project.json -o <scratchpad>/rojo/dalbit.rbxmx`, then the `.rbxmx` parsed
with Python (`xml.etree`; RunContext token 0 = Legacy, 1 = Server, 2 = Client; Enabled is the
negation of `Disabled`) and every Source's UTF-8 bytes checked with the rolling checksum of
`docs/TOOLING.md` against its mirror file. Mirrors as of 2026-10-28.

| Instance (under ServerStorage) | Class | RunContext | Enabled | Length | Checksum | Mirror | Mirror's length / checksum |
|---|---|---|---|---|---|---|---|
| DalbitBuild.Plan | ModuleScript | - | - | 37743 | 196684968 | `studio/build/Plan.luau` | same |
| DalbitBuild.Kit | ModuleScript | - | - | 74456 | 170592420 | `studio/build/Kit.luau` | same |
| DalbitBuild.Snapshot | ModuleScript | - | - | 4024 | 641117978 | `studio/build/Snapshot.luau` | same |
| DalbitBuild.Build | ModuleScript | - | - | 113142 | 459372593 | `studio/build/Build.luau` | same |
| DalbitBuild.Build.Club | ModuleScript | - | - | 56760 | 921716340 | `studio/build/Build/Club.luau` | same |
| DalbitBuild.Build.ClubMuffle | Script | Client | false | 1456 | 534598122 | `studio/build/Build/ClubMuffle.client.luau` | same |
| DalbitBuild.Build.ClubRig | Script | Client | false | 16012 | 426250725 | `studio/build/Build/ClubRig.client.luau` | same |
| DalbitBuild.Build.Core | ModuleScript | - | - | 4177 | 646476567 | `studio/build/Build/Core.luau` | same |
| DalbitBuild.Build.DoorSwing | Script | Legacy | true | 4088 | 449949268 | `studio/build/Build/DoorSwing.server.luau` | same |
| DalbitBuild.Build.Facade | ModuleScript | - | - | 8406 | 337273363 | `studio/build/Build/Facade.luau` | same |
| DalbitBuild.Build.Fitout | ModuleScript | - | - | 85095 | 220814693 | `studio/build/Build/Fitout.luau` | same |
| DalbitBuild.Build.Furniture | ModuleScript | - | - | 27467 | 610603827 | `studio/build/Build/Furniture.luau` | same |
| DalbitBuild.Build.Props | ModuleScript | - | - | 15501 | 786021771 | `studio/build/Build/Props.luau` | same |
| DalbitBuild.Build.Raft | ModuleScript | - | - | 6675 | 35858065 | `studio/build/Build/Raft.luau` | same |
| DalbitBuild.Build.SeatResponse | Script | Legacy | true | 2439 | 7973600 | `studio/build/Build/SeatResponse.server.luau` | same |
| DalbitBuild.Build.Stair | ModuleScript | - | - | 6261 | 932728173 | `studio/build/Build/Stair.luau` | same |
| DalbitBuild.Build.StripMotion | Script | Client | false | 2812 | 441383920 | `studio/build/Build/StripMotion.client.luau` | same |
| DalbitBuild.Build.Structure | ModuleScript | - | - | 5133 | 86235878 | `studio/build/Build/Structure.luau` | same |
| DalbitBuild.Build.Surfaces | ModuleScript | - | - | 4732 | 808662590 | `studio/build/Build/Surfaces.luau` | same |
| DalbitBuild.Build.Walls | ModuleScript | - | - | 7911 | 191133977 | `studio/build/Build/Walls.luau` | same |
| DalbitContext.Context | ModuleScript | - | - | 64563 | 944004287 | `studio/context/Context.luau` | same |
| DalbitContext.ContextPlan | ModuleScript | - | - | 11442 | 513508634 | `studio/context/ContextPlan.luau` | same |
| DalbitContext.TaxiMotion | Script | Client | false | 3806 | 179535637 | `studio/context/TaxiMotion.client.luau` | same |

All 23 built Sources equal their mirrors byte for byte. The build holds nothing else: one
DataModel, ServerStorage, the two Folders and the 23 scripts.

The per-instance metadata was also read from a `rojo serve` on port 34999 (not the plugin's
default 34872), queried with `curl` and stopped at once, without Studio: all 27 nodes carry
`ignoreUnknownInstances: true`, and the server reports `expectedPlaceIds`
`[104997607967276]`, no `gameId` and no `placeId`.

## Live comparison (read-only)

Run 2026-10-28 with `execute_luau` in the Edit DataModel of DALBIT (placeId 104997607967276),
between holders' writes, after BA2's "Studio free". It read each mapped script's class,
RunContext, Enabled, Source length and checksum, attributes and tags, the class of both
containers, and every descendant of the two folders. Nothing was written.

| Instance (under ServerStorage) | Class | RunContext | Enabled | Length | Checksum | Attributes / tags | vs `.rbxmx` |
|---|---|---|---|---|---|---|---|
| DalbitBuild.Plan | ModuleScript | - | - | 37743 | 196684968 | none / none | match |
| DalbitBuild.Kit | ModuleScript | - | - | 74456 | 170592420 | none / none | match |
| DalbitBuild.Snapshot | ModuleScript | - | - | 4024 | 641117978 | none / none | match |
| DalbitBuild.Build | ModuleScript | - | - | 113142 | 459372593 | none / none | match |
| DalbitBuild.Build.Club | ModuleScript | - | - | 56760 | 921716340 | none / none | match |
| DalbitBuild.Build.ClubMuffle | Script | Client | false | 1456 | 534598122 | none / none | match |
| DalbitBuild.Build.ClubRig | Script | Client | false | 16012 | 426250725 | none / none | match |
| DalbitBuild.Build.Core | ModuleScript | - | - | 4177 | 646476567 | none / none | match |
| DalbitBuild.Build.DoorSwing | Script | Legacy | true | 4088 | 449949268 | none / none | match |
| DalbitBuild.Build.Facade | ModuleScript | - | - | 8406 | 337273363 | none / none | match |
| DalbitBuild.Build.Fitout | ModuleScript | - | - | 85095 | 220814693 | none / none | match |
| DalbitBuild.Build.Furniture | ModuleScript | - | - | 27467 | 610603827 | none / none | match |
| DalbitBuild.Build.Props | ModuleScript | - | - | 15501 | 786021771 | none / none | match |
| DalbitBuild.Build.Raft | ModuleScript | - | - | 6675 | 35858065 | none / none | match |
| DalbitBuild.Build.SeatResponse | Script | Legacy | true | 2439 | 7973600 | none / none | match |
| DalbitBuild.Build.Stair | ModuleScript | - | - | 6261 | 932728173 | none / none | match |
| DalbitBuild.Build.StripMotion | Script | Client | false | 2812 | 441383920 | none / none | match |
| DalbitBuild.Build.Structure | ModuleScript | - | - | 5133 | 86235878 | none / none | match |
| DalbitBuild.Build.Surfaces | ModuleScript | - | - | 4732 | 808662590 | none / none | match |
| DalbitBuild.Build.Walls | ModuleScript | - | - | 7911 | 191133977 | none / none | match |
| DalbitContext.Context | ModuleScript | - | - | 64563 | 944004287 | none / none | match |
| DalbitContext.ContextPlan | ModuleScript | - | - | 11442 | 513508634 | none / none | match |
| DalbitContext.TaxiMotion | Script | Client | false | 3806 | 179535637 | none / none | match |

- `DalbitBuild` and `DalbitContext` are Folders in the place (as in the project), with no
  attributes or tags. No duplicate names among the mapped instances or their parents.
- **No unmapped instance** under either folder: their descendants are exactly the 23 mapped
  scripts (and `Build`'s 16 children). Other ServerStorage children (the backups) sit outside
  the mapped folders and are kept by `$ignoreUnknownInstances`.
- `game.Name` is `DALBIT`; the project's `name` is set to the same, so the root carries no
  rename either.
- **DoorSwing and SeatResponse are Enabled true in the place** (they don't run from
  ServerStorage, and the build sets `Enabled = true` on each clone regardless), so the project
  gives them `Disabled: false`; the four Client templates are Enabled false and get
  `Disabled: true`.

So, with the mirrors as of this check, the first connect's patch should be empty: every mapped
instance already equals its file in class, RunContext, Enabled and Source. A mirror edited
after this check (other sessions are editing Build modules) shows up as a Source change.

## First connect

Only with the user's yes, and only when the session holding the place says so: `rojo serve`
makes Rojo a writer to the place under the one-writer rule (`docs/BUILDER.md`). Studio in Edit
mode, not Play.

1. Before connecting, in Studio (read-only, `execute_luau`): take the checksum of every mapped
   module (the same check as the live comparison above) and the building's snapshot from a fresh
   clone, which must read 13286 / 591439003:
   ```lua
   local c = game.ServerStorage.DalbitBuild:Clone()
   local S = require(c.Snapshot)
   return S.take(workspace.Dalbit.Building):match("count[^\n]*")
   ```
2. From the repo root: `rojo serve` (it reads `default.project.json`; default port 34872).
3. In Studio, open the Rojo plugin and check its settings: **Two-Way Sync off** (otherwise edits
   in Studio are written back over the mirror files), and the sync confirmation on, so the first
   sync shows its patch before applying it.
4. Press **Connect**. In the patch view, check that every listed change is under
   `ServerStorage.DalbitBuild` or `ServerStorage.DalbitContext`, that it lists no removal, and
   that it touches only `Source` (and, for a script the place lacks, its creation). With the
   mirrors equal to the place, the patch is empty. Anything else:
   Abort, stop `rojo serve`, and report.
5. Accept. Then in Studio, read-only:
   - every mapped module's length and checksum against its mirror (the table above, recomputed
     from the mirrors at that moment);
   - each template's class, RunContext and Enabled unchanged (all Script; ClubMuffle, ClubRig,
     StripMotion and TaxiMotion Client and Enabled false; DoorSwing and SeatResponse Legacy and
     Enabled true);
   - the attributes and tags of the mapped scripts unchanged, and the unmapped instances listed
     above still present;
   - the building snapshot from a fresh clone still 13286 / 591439003 (the connect changes only
     modules, so the live building must not change).
6. Disconnect in the plugin and stop `rojo serve` unless the holder wants it left running. Tell the
   user to save the place.

After the first connect, a module push is: edit the mirror, let `rojo serve` sync it (or reconnect),
then compare the module's checksum with its mirror.
