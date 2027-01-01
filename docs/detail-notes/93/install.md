# Brief 93 residence installation

Use only in the director's released MOONLIGHT **Edit** turn, after the checked
commit has landed, synced and been verified. Follow [place access](../../ops/place.md)
and [the direct residence procedure](../../builders/b1.md). Keep the lift turn
separate. No Play, second apartment, test place, HTTP change, save or publication.
Stop on a mismatch. Report the affected owner, actual and expected values to
the director and retain the evidence.

## Which counts apply

The procedure and checks below describe the initial installation on an
unfitted residence. For a subsequent revision, keep the existing fit-out
in place during the survey and use the director's released change list.
Compare the detached preview with the current world rows before a swap.

Item 45 closes the walnut wall beside the piano, leaving 51 tagged portals
and 83 leaves. Item 52 opens the breakfast crossing, leaving **50 portals
and 79 leaves**. Both revisions keep four sound sensors. Check the route
from the piano arch around the bar screen and the flush transition from
breakfast parquet to garden stone. The saved shell, hall and stairs stay
in place. `Fitout.Architecture` carries the trim and roof junctions.

## Read the saved apartment first

Target `Workspace.Dalbit.Residence` only. Confirm one target, no `Fitout`, no
installed lift rig in the residence and no prior backup using this turn's name.
Read world-space rows with **no frame**. Preserve the complete output across
calls. Use a fresh detached clone of the **code folder only**, refreshing
the shared Kit sections per [Build](../../ops/build.md). The writer can use
these calls in order. Keep one writer and one invocation in flight. For long
calls use the director's bounded Edit job procedure and retrieve the result
before continuing. Never start a second job after a tool timeout.

```lua
assert(_G.R93 == nil)
local ss = game:GetService("ServerStorage")
local root = workspace.Dalbit.Residence
local c = ss.DalbitBuild:Clone()
local snapshot = require(c.Snapshot)
local rows = snapshot.rows(root, false)
local first = assert(rows:match("(%(total%) count 38940 checksum %d+)\n$"))
local shared = game:GetService("ReplicatedStorage").DalbitShared
for _, old in c:GetChildren() do
    if old:IsA("ModuleScript") and old.Name:match("^Kit%u") and old.Name ~= "KitForward" then
        local src = assert(shared:FindFirstChild(old.Name), old.Name)
        old:Destroy()
        src:Clone().Parent = c
    end
end
local api = require(c.Build.Residence93Fitout)
assert(api.preflight(root) == rows)
_G.R93 = {root = root, code = c, api = api, rows = rows, first = first}
return first
```

Inspect the retained `_G.R93.rows` in bounded pages. The total includes
38,363 anchored parts, of which 5,567 are locked and 222 are seats, plus
577 lights. `Residence93FitoutSurvey.signature` compares all 30 disjoint
saved world counts and checksums. Its table is the source for the measured
group sums. `inspect` checks each owner, joint use of structural tags and
locks, the 75 portal models and 184 leaves, hall cassettes, protected west
bearing courses and nested groups.

| Saved owner | Parts | Locked |
|---|---:|---:|
| Frame | 310 | 310 |
| Core | 454 | 417 |
| Steps | 368 | 368 |
| Shell | 1,396 | 1,396 |
| Art | 5,918 | 48 |
| Private | 3,134 | 127 |
| Social | 2,681 | 0 |
| Services | 1,086 | 2 |
| Detail | 11,682 | 2,659 |
| Doors | 2,143 | 0 |
| Facade | 240 | 240 |
| Joinery | 8,951 | 0 |

## Prepare the detached changes

```lua
local t = assert(_G.R93)
assert(t.prepared == nil)
t.prepared = t.api.prepare(t.root, t.first)
return t.prepared.rows, t.prepared.after
```

Preparation builds only the replacement floor members, ceiling and interior.
It applies the building frame once to these detached changes. Never transform
the installed residence. Compare every row of the prepared changes to the
released commit's `studio/build/tests/residence93.luau` assembly report and
the director's expected counts. Each row includes its owner's lights.
The detached root row has 101 pieces. The eight `Fitout` owners are
Architecture, Doors, Structure, Finishes, Suites, South, East and Wellness.
Use the combined assembly report to sum subrows such as `Finishes/Floors`.
The predicted `after` count must include the detached total plus 8,497
retained world lines. Record its checksum before installing.

The expected changes are as follows.

- Under `Frame.Floor`, keep the three west infill pieces at (−11.4, −4.2)
  by identity. Exchange the other 37 for 54 new pieces. The ground plate
  accommodates the lap pool, hot tub and plunge. Preserve the columns,
  GrandHall, Steps, Core, balcony, six landing pairs and their seams.
- Under `Shell.Envelope`, keep all RevealFloor and RoofPlate pieces.
  Replace local soffits with one 47-part GalleryCeiling model, opening the
  garden, library and retreat below the intact roof. Retain ViewFrames and
  Facade. Archive Partitions and SleepingChamber.
- Under `Art.Promenade`, archive only Housing, Silk, Slot, SlotCorner,
  OakSpine and OakSpineCorner. Keep the four seasonal niches, benches,
  portraits and trees. Preserve both Services.H01 groups, HallCoffers,
  Arrival, Balcony and GrandHall lighting, and both the frames and editions
  of Dawn, Nightfall, Equinox, Balance, Spindle and Spool.
- Move Private, Social, Joinery and Doors intact, plus the other superseded
  service and detail groups. Leave 381 original members in the journal,
  with 29,929 parts, 3,873 locks, 210 seats and 514 lights. The retained
  apartment and new floor and ceiling together contribute 8,535 parts,
  1,795 locks, 12 seats and 63 lights to the final owner counts.

## Install once

After comparing the prepared rows and receiving the director's release,
choose the unique turn label supplied by the director in place of `TURN`.
Keep the resulting journal in ServerStorage.

```lua
local t = assert(_G.R93)
local ss = game:GetService("ServerStorage")
local label = "Residence93_PreFitout_TURN"
assert(not t.backup and not ss:FindFirstChild(label))
local backup = Instance.new("Folder")
backup.Name = label
backup.Parent = ss
t.backup = backup
t.result = t.prepared.install(backup)
assert(t.result:match("(%(total%) count %d+ checksum %d+)\n$") == t.prepared.after)
return backup:GetAttribute("State"), t.prepared.after
```

The install rechecks the original rows and member identities before moving
anything. The journal's `Original` and `Replacement` entries identify each
destination parent and each member. A failed move or postcheck triggers
restoration. A successful swap returns `Installed` and a complete set of
rows in `t.result`. Compare these rows with a fresh world read and the
approved predictions. For this initial installation verify the count and
structural lock report, zero unanchored parts, 52 tagged portals with
85 leaves and four sound sensors,
the retained survey groups, the three wet openings, three upper openings,
the circulation paths and the hall and service interfaces. Check Studio
output and report unexpected changes immediately. Preserve the journal for
the director. Camera review and corrections use separate releases.

## Abort or restore

Before the journal enters `Installing`, a failed preparation leaves the
installed apartment alone. Discard only detached preparation references.
After a failure inspect the journal state before acting. For `Restored`
compare a fresh preflight to the original rows. For a confirmed interrupted
`Installing` or `Restoring`, or a rejected `Installed` result, use the
same journal to restore. Never race a running install or restore twice.

```lua
local t = assert(_G.R93)
local state = t.backup:GetAttribute("State")
local rows = if state == "Restored" then t.api.preflight(t.root)
    else t.api.restore(t.root, t.backup)
assert(rows == t.rows)
return t.backup:GetAttribute("State"), t.first
```

If the detached session state is lost, recover the same named journal and
its `Target.Value` using the released code from a new detached code tree.
Use `backup:GetAttribute("Baseline")` and the recorded original rows for
verification. Leave a failed journal in place, stop and report if identities
or sums differ. On completion preserve the returned evidence, release the
detached references with `_G.R93 = nil` and return the turn to the director.
Record interactions, sound, camera motion, mirrors and performance as
unverified in Play.
