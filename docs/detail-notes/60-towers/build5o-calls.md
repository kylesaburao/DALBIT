# Brief 60 rehearsal: TestPlace2 (placeId 72231162201649), ready to run

Prepared by b2's rehearsal helper from `origin/b2-60-train` at b2727d207 (pre-regeneration). Every citation below is
`file:line` on that commit. Re-check the citations on the post-regeneration sha if Build5o, SeoulBuild or locks changed
(`git diff b2727d207 <train> -- studio/context/Build5o.luau studio/context/SeoulBuild.luau studio/context/SeoulNames.luau studio/gates/locks.luau`
should print nothing).

## Where the API differs from deploy.md (read first)

1. **`Build5o.swap` has no spawn or status of its own.** It runs to the end in the calling thread
   (Build5o.luau:285-331; Seoul through SeoulBuild.swap, SeoulBuild.luau:128-150), and yields only between SwapMover
   stretches. Swapping DalbitSeoul moves about 195k parts in and the same out, so one direct call would outlast a
   "few seconds" call. deploy.md says "each step its own call and polled", but only `spawn` has a poll
   (`Build5o.status`, Build5o.luau:215-230). The snippets below wrap each swap in `task.spawn` with a `pcall`, keep its
   state in `_G.R60.swap[kind]`, and poll it with a later short call.
2. **The Seoul backup name doesn't come from Build5o.** It is `SeoulNames.Root .. SeoulNames.BackupSuffix` =
   `DalbitSeoul_PreSeoul` (SeoulBuild.luau:133-137; SeoulNames.luau:14 and :78). The context and district backups are
   `<name>_Pre5o` (Build5o.luau:46, :304-307). `swap("seoul")` also refuses when Workspace holds more than one
   `DalbitSeoul` (SeoulBuild.luau:132).
3. **The context's kit count leaves out the garden.** `spawn("context")` builds no SkyGarden. The swap moves the live
   one across (Build5o.luau:309-320, 327-329), so `Build5o.counts(workspace.DalbitContext)` after the swap includes
   TestPlace2's garden. Use the spawn result (no garden) as a2's kit, and compare it with MOONLIGHT's live context
   minus its live garden (section 3).
4. **The locks gate never yields** (locks.luau:19-50). It is not a module in the tree, so paste it with
   `_G.gateRoots` set in front (locks.luau:12-13 reads and clears it). Run one root or one Seoul section per call.
   Towers, about 70k parts, is the longest; 5o measured it as fast on 147k (build.md "The build order in the place").
5. deploy.md's alternative: "if TestPlace2's DalbitSeoul is still a main-equal build, graft Towers and Roof instead".
   My finding, for b2 to confirm: TestPlace2's Seoul is **not** main-equal by part count. Towers has 70,548 parts
   against MOONLIGHT's 70,475 and Site 17,645 against 17,716 (deploy.md's baseline). The stamps alone don't prove it,
   since a constructor-only or Kit-only turn keeps a stamp (build.md step 2). So the snippets take the full-world spawn
   and swap. Choosing the path is b2's call.

## The API, verified (origin/b2-60-train b2727d207)

| Call | Signature, what it does | Cite |
|---|---|---|
| fresh tree | the header's recipe: `Folder`, clones of `ServerStorage.DalbitBuild` and `.DalbitContext`, `_G.B5tree`, `_G.B5 = require(tmp.DalbitContext.Build5o)` | Build5o.luau:6-10 |
| `Build5o.fresh()` | `(): Folder`, named `Build5oTree`, unparented | Build5o.luau:156-162 |
| `Build5o.kit()` | `(): string`. Must read `fresh clone ...` | Build5o.luau:166-169 |
| `Build5o.Kinds` | `context`, `district`, `garden`, `seoul` | Build5o.luau:49-55 |
| `Build5o.spawn(kind, folder)` | `(string, Instance): string`. Builds in `task.spawn`; the job is in `_G.Build5oJobs[kind]` | Build5o.luau:201-213 |
| `Build5o.status(kind)` | `(string): string`. `"<kind>: running N s, P parts so far"`, then `"<kind>: done in N s: <counts line>"` or `failed` | Build5o.luau:215-230 |
| `Build5o.swap(kind, built)` | `(string, Instance): string`, returns the new root's counts. `built` must be outside the DataModel (:294-297) | Build5o.luau:285-331 |
| swap "seoul" | `built` is the folder; it takes its child `DalbitSeoul` (`builtModel`, :243-250) and calls `SeoulBuild.swap` | Build5o.luau:253-257, SeoulBuild.luau:128-150 |
| swap "district" | the folder itself becomes `Workspace.DalbitDistrict`, whose name comes from `Kit.Lifts.Floors.G.lobby` | Build5o.luau:71-84, :264-265; Kit.luau:9798-9799 |
| swap "context" | the folder becomes `Workspace.DalbitContext` and carries the live `SkyGarden` across | Build5o.luau:44, :262-263, :309-320 |
| backups refused on | `DalbitContext_Pre5o`, `DalbitDistrict_Pre5o` (`name .. "_Pre5o"`); `DalbitSeoul_PreSeoul` | Build5o.luau:46, :304-307; SeoulBuild.luau:133-137; SeoulNames.luau:78 |
| `Build5o.counts(root)` | `(Instance): string`: `"<full name> parts P lights L structural S locked K unanchored U seats E models M scripts C audio players A"`; yields every 1000 descendants | Build5o.luau:100-152, :88-96 |
| `Build5o.settings()` | `(): string`. Sets `FallenPartsDestroyHeight` from `ContextPlan.FALL_Z` (-2085.0) and reads it back | Build5o.luau:337-355; ContextPlan.luau:7 |
| SeoulPlan version | `Root.version = "<hash>"` in `DalbitContext.SeoulPlan`'s Source | SeoulPlan.luau:27 |
| `Kit.world(x, y, z)` | plan to world: `Vector3.new(x, Kit.Y0 + z, -y)` (used in 1.5c) | Kit.luau:19-21 |
| locks gate | `_G.gateRoots` (a list of roots), cleared on use | studio/gates/locks.luau:12-13 |

## TestPlace2 today (one read-only check, 2026-11-10, before the train's checkout move)

- Workspace: README, Dalbit, DalbitContext, DalbitDistrict, Terrain, DalbitSeoul (Model), SpawnLocation, Camera. There
  is one DalbitSeoul.
- **No `DalbitSeoul_PreSeoul`, `DalbitDistrict_Pre5o` or `DalbitContext_Pre5o`** in ServerStorage, so the pre-check
  should pass as the place stands.
- ServerStorage also holds `SeoulGraft_sync053bfb12_{Stadium,Production,Roof,Below,Towers}` (old graft backups), plus
  `Gate_joints`, `Gate_locks`, a loose `Kit`, DalbitBuild, DalbitContext, DalbitAnims, DalbitFoodProto and
  `__Rojo_SessionLock`. No swap refuses on any of them. The SeoulGraft backups hold old Seoul units, which is worth
  knowing for memory.
- SeoulPlan's Source version: `f85c90af14d0` (main's and the train's, before the regeneration).
- BaseParts:

  | Root | Parts |
  |---|---|
  | Dalbit | 53,112 |
  | DalbitContext | 34,876 |
  | DalbitDistrict | 69,763 (MOONLIGHT's is 107,453, so TestPlace2's district is older) |
  | DalbitSeoul | 195,520 |
  | Workspace BaseParts in all | 353,273 |

  DalbitSeoul's sections:

  | Section | Parts |
  |---|---|
  | Production | 11,728 |
  | Below | 23,085 |
  | Site | 17,645 |
  | Stadium | 16,829 |
  | Roof | 55,685 |
  | Towers | 70,548 |
- DalbitSeoul's attributes:
  - `BuildVersion=bf189b50a5df`
  - `BuildVersion_Below=238d4862ad48`
  - `BuildVersion_Production=cb4fe4cd156b`
  - `BuildVersion_Roof=cb4fe4cd156b`
  - `BuildVersion_Stadium=f85c90af14d0`
  - `BuildVersion_Towers=cb4fe4cd156b`
  - **There is no `BuildVersion_Site`.** The swap brings the new root with all six (SeoulBuild.luau:9-11).

## Fill before running

- `EXPECTED_VERSION`: after the regeneration, `grep -m1 'version = ' studio/context/SeoulPlan.luau` on the train.
- Rows per page at the train sha: the deploy.md "Page rows per section" one-liner. Stadium and Roof are the two that
  must equal built parts.
- The studio id: `list_roblox_studios`, then pick `TestPlace2 (placeId: 72231162201649)` by placeId. Every call below
  uses `datamodel_type = "Edit"`.
- The director has moved TestPlace2's checkout to the post-regeneration sha, and Rojo has synced it.

## 0. Pre-check (read-only, one call)

```lua
-- R60 step 0: pre-check, read-only
local SS = game:GetService("ServerStorage")
local EXPECTED_VERSION = "<fill>"
local out = {}
-- each swap refuses on one of these (Build5o.luau:304-307, SeoulBuild.luau:133-137)
for _, b in { "DalbitSeoul_PreSeoul", "DalbitDistrict_Pre5o", "DalbitContext_Pre5o" } do
	table.insert(out, b .. (SS:FindFirstChild(b) and " PRESENT: STOP" or " absent"))
end
-- SeoulBuild.swap refuses >1 root (SeoulBuild.luau:132)
local roots = 0
for _, c in workspace:GetChildren() do if c.Name == "DalbitSeoul" then roots += 1 end end
table.insert(out, "DalbitSeoul roots in Workspace: " .. roots)
-- version from the Source text, never a cached require (deploy.md "Build fresh")
local v = string.match(SS.DalbitContext.SeoulPlan.Source, 'version = "(%w+)"')
table.insert(out, "SeoulPlan Source version " .. tostring(v) .. (v == EXPECTED_VERSION and " OK" or " MISMATCH: STOP"))
-- live parts per root, yielding
local function parts(root)
	local n = 0
	for i, d in root:GetDescendants() do
		if d:IsA("BasePart") then n += 1 end
		if i % 20000 == 0 then task.wait() end
	end
	return n
end
for _, name in { "Dalbit", "DalbitContext", "DalbitDistrict", "DalbitSeoul" } do
	local r = workspace:FindFirstChild(name)
	table.insert(out, name .. " " .. (r and tostring(parts(r)) or "absent"))
end
local g = workspace.DalbitContext:FindFirstChild("SkyGarden")
table.insert(out, "DalbitContext.SkyGarden " .. (g and tostring(parts(g)) or "absent"))
table.insert(out, "Workspace BaseParts " .. parts(workspace))
print("R60 REHEARSAL START")  -- a marker for the console check in step 2
return table.concat(out, "\n")
```

Expected: three `absent`, one root, version OK, and roughly today's counts (Workspace about 353,273). Stop on any
`STOP`. Each parts walk yields every 20,000 descendants, so this call takes a few seconds, as the read-only check
did.

## 1. Build and swap (each block is one short call; poll with a gap of about 20 to 30 s)

### 1.1 The fresh tree (Build5o.luau:6-10)

```lua
-- R60 1.1: fresh tree; nothing in the DataModel changes
local tmp = Instance.new("Folder")
game.ServerStorage.DalbitBuild:Clone().Parent = tmp
game.ServerStorage.DalbitContext:Clone().Parent = tmp
_G.B5tree = tmp
_G.B5 = require(tmp.DalbitContext.Build5o)
_G.R60 = { built = {}, swap = {} }
local v = string.match(tmp.DalbitContext.SeoulPlan.Source, 'version = "(%w+)"')
return _G.B5.kit() .. " | tree SeoulPlan " .. tostring(v)
```

Expected: `fresh clone Build5oTree.DalbitBuild | tree SeoulPlan <EXPECTED_VERSION>`. Anything starting `live` means stop.

### 1.2 The swap helper (define once; later calls use it)

```lua
-- R60 1.2: swap in task.spawn, polled (Build5o.swap blocks: Build5o.luau:285-331)
_G.R60swap = function(kind)
	local job = { state = "running", t0 = os.clock() }
	_G.R60.swap[kind] = job
	task.spawn(function()
		local ok, res = pcall(_G.B5.swap, kind, _G.R60.built[kind])
		job.state = ok and "done" or "failed"
		job.result = tostring(res)
		job.seconds = os.clock() - job.t0
	end)
	return kind .. " swap started"
end
_G.R60swapStatus = function(kind)
	local j = _G.R60.swap[kind]
	if not j then return kind .. ": no swap" end
	if j.state == "running" then return string.format("%s swap: running %.0f s", kind, os.clock() - j.t0) end
	return string.format("%s swap: %s in %.0f s: %s", kind, j.state, j.seconds, j.result)
end
-- Build5o.counts yields every 1000 descendants (Build5o.luau:88-96), so counting several big roots runs in a
-- spawned thread too; R60countStatus(key) polls it
_G.R60count = function(key, roots)
	local job = { state = "running", t0 = os.clock(), lines = {} }
	_G.R60[key] = job
	task.spawn(function()
		local ok, err = pcall(function()
			for _, r in roots do table.insert(job.lines, _G.B5.counts(r)) end
		end)
		job.state = ok and "done" or ("failed: " .. tostring(err))
		job.seconds = os.clock() - job.t0
	end)
	return key .. " counting started"
end
_G.R60countStatus = function(key)
	local j = _G.R60[key]
	if not j then return key .. ": no count" end
	if j.state == "running" then
		return string.format("%s: running %.0f s, %d lines so far", key, os.clock() - j.t0, #j.lines)
	end
	return string.format("%s: %s in %.0f s\n%s", key, j.state, j.seconds, table.concat(j.lines, "\n"))
end
return "ok"
```

### 1.3 Seoul

```lua
-- R60 1.3a: spawn seoul (Build5o.luau:201-213)
local f = Instance.new("Folder"); f.Name = "R60_seoul"
_G.R60.built.seoul = f
return _G.B5.spawn("seoul", f)
```
```lua
-- R60 1.3b: poll until "seoul: done ..." (Build5o.luau:215-230); stop on "failed"
return _G.B5.status("seoul")
```
```lua
-- R60 1.3c: the kit's per-section counts, unparented, before the swap (spawned; poll with 1.3c-poll)
local root = _G.R60.built.seoul:FindFirstChild("DalbitSeoul")
local a = {}
for k, val in root:GetAttributes() do table.insert(a, k .. "=" .. tostring(val)) end
table.sort(a)
_G.R60count("kitSeoul", root:GetChildren())
return "kit attrs: " .. table.concat(a, " ")
```
```lua
-- R60 1.3c-poll: until "kitSeoul: done"; these six lines are the Seoul kit counts
return _G.R60countStatus("kitSeoul")
```
```lua
-- R60 1.3d: swap seoul; the live root goes to ServerStorage.DalbitSeoul_PreSeoul
return _G.R60swap("seoul")
```
```lua
-- R60 1.3e: poll until "seoul swap: done"
return _G.R60swapStatus("seoul")
```

### 1.4 District

```lua
-- R60 1.4a
local f = Instance.new("Folder"); f.Name = "R60_district"
_G.R60.built.district = f
return _G.B5.spawn("district", f)
```
```lua
-- R60 1.4b: poll until done; the done line is the district's kit count (turn a1)
return _G.B5.status("district")
```
```lua
-- R60 1.4c: swap; live goes to ServerStorage.DalbitDistrict_Pre5o
return _G.R60swap("district")
```
```lua
-- R60 1.4d: poll
return _G.R60swapStatus("district")
```

### 1.5 Context (the prism)

```lua
-- R60 1.5a
local f = Instance.new("Folder"); f.Name = "R60_context"
_G.R60.built.context = f
return _G.B5.spawn("context", f)
```
```lua
-- R60 1.5b: poll until done; the done line is the context's kit count WITHOUT the garden (turn a2)
return _G.B5.status("context")
```
```lua
-- R60 1.5c: the prism slot in the kit, before the swap (ContextPlan.TOWERS "ESE-mid" at centre (910, -880))
local m = _G.R60.built.context:FindFirstChild("Skyline") and _G.R60.built.context.Skyline:FindFirstChild("ESE-mid")
if not m then return "no Skyline.ESE-mid in the kit" end
-- world-space part bounds (works whether ESE-mid is a Model or a Folder); compare with Kit.world(910, -880, z)
local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
for _, p in m:GetDescendants() do
	if p:IsA("BasePart") then lo = lo:Min(p.Position); hi = hi:Max(p.Position) end
end
local c = (lo + hi) / 2
local w = require(_G.B5tree.DalbitBuild.Kit).world(910, -880, 0)
return string.format("ESE-mid part centres mid %.1f %.1f %.1f | Kit.world(910,-880) %.1f %.1f", c.X, c.Y, c.Z, w.X, w.Z)
```
```lua
-- R60 1.5d: swap; live goes to ServerStorage.DalbitContext_Pre5o; the live SkyGarden moves across
return _G.R60swap("context")
```
```lua
-- R60 1.5e: poll
return _G.R60swapStatus("context")
```

### 1.6 Settings (Build5o.luau:337-355)

```lua
-- R60 1.6
return _G.B5.settings()
```

Expected: `FallenPartsDestroyHeight <y> (ContextPlan.FALL_Z -2085)`. A refusal line means it couldn't be written; record
it for the director.

## 2. The proofs

### 2.1 Counts per root (spawned, then polled; Build5o.counts yields)

```lua
-- R60 2.1: live counts after the swaps: the six Seoul sections, the district, the context and its garden
local roots = workspace.DalbitSeoul:GetChildren()
table.insert(roots, workspace.DalbitDistrict)
table.insert(roots, workspace.DalbitContext)
local g = workspace.DalbitContext:FindFirstChild("SkyGarden")
if g then table.insert(roots, g) end
local a = {}
for k, val in workspace.DalbitSeoul:GetAttributes() do table.insert(a, k .. "=" .. tostring(val)) end
table.sort(a)
_G.R60count("live", roots)
return "DalbitSeoul attrs: " .. table.concat(a, " ")
```
```lua
-- R60 2.1-poll: until "live: done"; then the sums
local s = _G.R60countStatus("live")
local j = _G.R60.live
if j and j.state == "done" then
	local seoul, unanch = 0, 0
	for i, line in j.lines do
		local p = tonumber(string.match(line, " parts (%d+)")) or 0
		if i <= #workspace.DalbitSeoul:GetChildren() then seoul += p end
		unanch += tonumber(string.match(line, "unanchored (%d+)")) or 0
	end
	s ..= "\nDalbitSeoul (sum of sections) " .. seoul .. " | unanchored over all lines " .. unanch
end
return s
```

Pass:
- Stadium's and Roof's `parts` equal their page rows at the train sha.
- `unanchored 0` on every line.
- Each section's count equals the matching kit line from 1.3c, the district's equals 1.4b's done line, and the context's
  equals 1.5b's line plus the garden.
- All seven BuildVersion attributes equal `EXPECTED_VERSION`.

### 2.2 Locks (one call per root; never yields, so one root each)

Make each call's code from the train's file, so it is the gate itself:

```bash
for r in 'workspace.DalbitSeoul.Site' 'workspace.DalbitSeoul.Stadium' 'workspace.DalbitSeoul.Production' \
         'workspace.DalbitSeoul.Towers' 'workspace.DalbitSeoul.Below' 'workspace.DalbitSeoul.Roof' \
         'workspace.DalbitDistrict' 'workspace.DalbitContext'; do
  { echo "_G.gateRoots = { $r }"; git show <train-sha>:studio/gates/locks.luau; } > <scratch>/locks_${r##*.}.luau
done
```

Pass: each root's last line reads `PASS`. A Seoul section whose kit counts in 1.3c show `structural 0` reads
`no structural parts` and `FAIL` as its build does (build.md step 6). Note that and don't treat it as a lock failure.
deploy.md's "locks PASS on DalbitSeoul" holds when every Seoul section with structural parts reads PASS and every other
section has neither a `locked, not structural` nor an `unanchored` line. Don't run the joints gate in Studio (offline
only).

### 2.3 The place total (one call)

```lua
-- R60 2.3: Workspace BaseParts against the cap (about 500,000; docs/ops/rules.md "The part cap")
local n = 0
for i, d in workspace:GetDescendants() do
	if d:IsA("BasePart") then n += 1 end
	if i % 20000 == 0 then task.wait() end
end
local stray = {}
for _, c in workspace:GetChildren() do table.insert(stray, c.Name) end
return "Workspace BaseParts " .. n .. (n < 500000 and " under the cap" or " OVER THE CAP")
	.. "\nWorkspace children: " .. table.concat(stray, ", ")
```

Pass: under the cap. Workspace children are only README, Dalbit, DalbitContext, DalbitDistrict, Terrain, DalbitSeoul,
SpawnLocation and Camera, with nothing named `R60_*` or `Build5oTree`.

### 2.4 Console

Call `get_console_output` for TestPlace2 and read from the `R60 REHEARSAL START` line on. Stop on any:

- **error:** `Error`, `error`, a stack `Script '` line, `Build5o:`, `SeoulBuild:`, `SwapMover`;
- **warning naming one of these:** `Seoul` (also `SeoulBuild ... skip`, SeoulBuild.luau:13-14), `roof`/`Roof`,
  `fork`, `tie`, `aim` (`show aim`), `span`.

These are a regex over the lines: `(?i)error|seoul|roof|fork|\btie\b|aim|span`. Read every hit; a match inside a
plain status line isn't a fail. The Rojo `WebSocket error: 400` line is transient (CLAUDE.md "Rojo quirks") and is
not a fail.

## 3. Results (fills deploy.md's turns table)

Kit counts come from section 2.1's lines (Seoul sections), 1.4b's done line (district) and 1.5b's done line (context
without the garden).

| Turn | Root | Kit parts | lights | structural | locked | unanchored | seats | Locks |
|---|---|---|---|---|---|---|---|---|
| a1 | DalbitDistrict | | | | | 0 | | |
| a2 | DalbitContext, no garden | | | | | 0 | | |
| b | Seoul Site | | | | | 0 | | |
| c | Seoul Below | | | | | 0 | | |
| d | Seoul Stadium (= Stadium rows `<n>`) | | | | | 0 | | |
| e | Seoul Towers | | | | | 0 | | |
| f | Seoul Roof (= Roof rows `<n>`) | | | | | 0 | | |
| g | Seoul Production | | | | | 0 | | |

- **a2's arithmetic.** a2's live (read at the turn's start) includes MOONLIGHT's SkyGarden, which the swap carries
  unchanged. So a2's after = a1's after + (kit without the garden - (live context - live garden)). At the turn, read
  the live garden with `Build5o.counts(workspace.DalbitContext.SkyGarden)`.
- **The prism:** ESE-mid's centre from 1.5c: `<x, y, z>`.
- **Times.** These are for the turns' slice planning.

  | Step | Time |
  |---|---|
  | Build: seoul | `<s>` |
  | Build: district | `<s>` |
  | Build: context | `<s>` |
  | Swap: seoul | `<s>` |
  | Swap: district | `<s>` |
  | Swap: context | `<s>` |
- **Settings:** `<1.6 line>`.
- **Totals.**
  - TestPlace2 Workspace BaseParts: before `<step 0>`, after `<2.3>`. The cap is about 500,000.
  - MOONLIGHT's projected total: 396,402 + Σ(kit - live) over a1 to g. Fill this at each turn, as deploy.md says.
- **Console:** clean, or the raw lines.
- **Backups now in TestPlace2's ServerStorage:** `DalbitSeoul_PreSeoul`, `DalbitDistrict_Pre5o`,
  `DalbitContext_Pre5o`. While they exist, the next rehearsal's pre-check fails. Whether to delete them after the
  proofs is b2's call.
  - If deleting, do it one child at a time in `task.spawn` with `task.wait()` between children, then destroy the
    emptied root. Never call one `:Destroy()` on a 195k-part tree.
  - The old `SeoulGraft_sync053bfb12_*` backups are not part of this rehearsal.
