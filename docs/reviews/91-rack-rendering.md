# NARAE rack rendering review

**Brief 91 item 43, `ac750af48` — Offline verdict**

The two optical groups pass the focused comparison checks. Keep the Play comparison confined to those fittings. For both Edit and Play, using six segments instead of seven at each optical plug would remove 1,694 packed parts. It changes close geometry, so the offline counts alone do not establish visual equivalence or a rendering gain.

## What the comparison reaches

`studio/build/Build/DataCentreRacks.luau:299–303` builds a common cabinet and adds each family face to `base:Clone()`. I replayed the family order at lines 252–259 and the row counts in `DataCentreLayout.luau:85`. The 123 runs contain 1,368 Compute, 160 Network and 166 Storage cabinets. Each has 22 common parts and three family parts before legends. Together these represent 42,350 packed parts and 6,146,798 drawing pieces weighted by copies. Templates undergo CSG once and the build clones the results.

Tracing each piece through `DataCentreKitRacks.luau:155–179` gave two independent unions of 80 cylinders per cabinet. At full residency, this is **3,388 fitting unions** representing 271,040 sleeves and boots. This is an inventory ceiling. Many can already be outside the camera or behind a wall.

`studio/services/ReplicatedStorage/DalbitShared/DataCentreRackController.luau:19,39–52,163–171` selects `FibreIDs` and `StrainRelief`, writes `part.LocalTransparencyModifier = 1` and restores each saved value. The module exports `start`. I found no automatic caller at this revision. Starting it in Play leaves Edit geometry, saved instances and the underlying camera-independent part count unchanged.

## Risks of extending Play visibility

1. **Medium — whole hoses disappear and nearby detail can return late.** `studio/build/Build/DataCentreKitRacks.luau:281–301` builds each `"ThermalLoop" .. i` from ten complete hoses. Adding both groups to the same distance policy hides all twenty hoses on a distant cabinet. In both simulated sweeps up to nine groups were still hidden inside 15 m at a sample, including up to five of the original fittings. Keep the hose paths out of this rule.

2. **Medium — group names conceal unrelated parts.** `studio/build/Build/DataCentreKitRacks.luau:171–177` names a bucket with `batch(packed, g.name, g.finish)` and appends later same-finish stock. I traced `RearPilots` to the diffusers and the first 240 ivory cable segments as well as the rear lights. `RearTabs` includes number plates, `RearDoor` includes bus plugs, `Riser` includes the ladder, and both `Seals` groups include overhead hardware. Hiding these by name can remove a label backing or break a visible service. Keep eligibility tied to verified group contents. The robot follows the comb positions in `studio/npc/DataCentreRobot.luau:56–58`, independently of visibility.

3. **Low — the same grille name means different equipment.** `studio/build/Build/DataCentreKitRacks.luau:475–515` puts Compute intake slots, 260 fine fins and eight rear vents in `"Grilles"`. The Network group includes port faces and the Storage group includes drive recesses. Even Compute alone would expose bright carriers where the dark fins were. Its 1,368 separate unions represent 476,064 boxes. This is the narrower Play candidate if further groups are warranted, with a visible contrast risk and extra scheduler work.

### Simulated cost with the current policy

I ran the original `DalbitShared/tests/data_centre_rack_detail.luau:92–219` and two in-memory variants. Each variant added one candidate set using mean stock centres as union position proxies. I counted any hidden near groups on each step. The original policy, camera path and admission rate stayed fixed. The first 300 updates simulate arrivals and the reverse 300 start resident.

| Groups | Targets | Checks during arrivals / resident | Writes during arrivals / resident | Peak hidden inside near radius, moving | Longest near recovery after a jump |
| --- | ---: | ---: | ---: | ---: | ---: |
| Current optical pair | 3,388 | 51,893 / 48,251 | 4,440 / 1,328 | 0 | 3 updates |
| Pair plus Compute grilles | 4,756 | 78,982 / 74,229 | 6,223 / 1,870 | 0 | 4 updates |
| Pair plus both hose groups | 6,776 | 107,979 / 100,241 | 8,386 / 2,656 | 9 | 6 updates |

The current pair hid 3,116–3,279 groups after settling at 12 simulated inspection stops. The two sweeps also visited 46,886 and 49,335 grid cells. `DataCentreRackDetail.luau:11–16,116–155` limits a step to 384 distance checks and 96 changes. Cell visits, sorting and cleanup are separate work. The mock controller needed 62 Heartbeats to discover and hide all far fittings. The pure policy needed 36 updates when all were admitted in advance. These are distinct startup cases.

## Geometry options affecting Edit and Play

**Terminal bend.** `studio/build/Build/DataCentreKitRacks.luau:221–234` emits 20 square segments per lead. The last curved approach ends with `end, 7)`. I varied only that subdivision count in memory. All 80 leads retained their endpoints and both optical fitting unions retained 80 pieces each. The existing rack test passed for all four cases, including stock preservation, pull clearance and the equipment envelope.

| Segments on last bend | Packed cabinet parts before legends | Fewer square segments across all copies | Largest centreline shift from current |
| --- | ---: | ---: | ---: |
| 7, current | 42,350 | 0 | 0 |
| 6 | 40,656 | 135,520 | 1.03 mm |
| 5 | 40,656 | 271,040 | 1.56 mm |
| 4 | 38,962 | 406,560 | 2.58 mm |

I compared corresponding positions along each pair of polylines at all subdivision boundaries. Between boundaries their difference is linear, so the maximum displacement occurs at a boundary. Six is the smallest change that removes a union per cabinet. Five saves more input stock at the same part count. The actual jackets have square ends and changing the bend can alter glints, gaps and separation at the plug. The test does not certify those surfaces.

**Other tradeoffs.** Passing common and family groups together through the existing packer gave 38,796 parts, down 3,554 with the same input stock. It also merged status windows into `Accent9` and carriers into `Hinges`, reducing shared template reuse. Separately, the 24 straight tray strands and two low mains at `DataCentreKitRacks.luau:272,350–355` span exactly one pitch each. Carrying these continuously over each run would cut their cylinder inputs from 44,044 to 3,198. The remaining common stock still needs 22 groups. Three separate finishes per run would add 369 unions, some spanning 48.6 m. Neither count alone supports changing the build.

**Leave fixtures and labels alone.** `studio/build/Build/DataCentreLightLayout.luau:63–64` gives both rack lenses `true, false` for cool and shadowed. I reproduced 50 RackFace and 99 RackCable lights with shadows off. All 39 shadowed spots among the 238 layout spots serve routes. Cabinet decoration already uses `CastShadow = false` at `DataCentreRacks.luau:9`. Comb and type labels already have a 5 m limit from lines 76, 229 and 248–249. End signs have their own longer range.

## Verification limits

I used `git grep`, `git diff`, `luau studio/build/tests/data_centre_racks.luau` and focused Luau probes of the drawing and packer. I ran both rack comparison tests and `studio/build/tests/data_centre_light.luau` with their header fixtures using `luau_bundle.bundle_text` in memory and `luau -O2 --codegen`, resolving linked modules to their source files. All original tests passed, including stream removal, replacement, cleanup and restart.

I had no Studio or Play assignment. I measured no live frame times, draw calls, returned CSG triangles, actual streamed populations or visible change. The [earlier Edit comparison](91-edit-camera.md#temporary-rack-comparison--62c13b5b4) used a different build. Its face split added 12,018 instances and barely changed the reverse view. It supplies no timing for the current comparison. No broad suites or phase gates ran.
