# Brief 91 item 43 — NARAE rack distance detail

I reviewed `434a113c8..d54df3344` offline in the isolated client and integration trees. I found one low-severity maintenance issue and no high or medium findings. The code is suitable for the planned comparison. This review cannot establish a net frame-time gain.

## Finding

1. **Low — cabinet names can drift without failing the fixture.** In `studio/services/ReplicatedStorage/DalbitShared/DataCentreRackController.luau:15–19`, the controller defines `Cabinet = "^(%a+)_%d%d$"` and repeats the rack folder, families and fitting names. The writer in `studio/build/Build/DataCentreRacks.luau:279` uses `item.Name = string.format("%s_%02d", kind, i)`. The test in `studio/services/ReplicatedStorage/DalbitShared/tests/data_centre_rack_controller.luau:120–121` independently uses `string.format("%s_%02d", family, index)`. It loads the real folder and packer but never the writer of that cabinet name. A change to three digits in the builder alone would leave the fixture green and silently disable the optimization. I reproduced the rejection by changing only the simulated cabinet format in memory. The far-hide assertion failed on `A01.Compute_001.FibreIDs`. The current two-digit names pass. Use one shared build/runtime naming contract, including the format used by the fixture, as described in `studio/build/BuildNames.luau:2–4` and architecture pattern P2.

## Cost and recovery

The 96-write and 384-fitting limits govern each distance update. They do not cap every callback or the cell scan and sort. `DataCentreRackController.luau:88–99,122–127` calls `Detail.remove(state, inst)` on a matching removal and `Detail.clear(state)` on teardown. Both immediately restore saved modifiers. In the existing full mock burst, I observed 3,388 hidden before removal and zero afterward, with no intervening Heartbeat. I observed the same on stop. The rack-wide descendant subscriptions also receive unrelated arrivals and removals. Keep that work separate from steady movement when interpreting the comparison. This is a cost exposure, with no observed live stall.

## Independent checks

- `git diff --check 434a113c8..d54df3344` passed. Six additions, 855 lines. The comparison revision `0dea27a34` has only the modules and tests. The last commit adds only the entry and its metadata. No changes to construction, robot rig, plans, snapshots, world lighting or gameplay. `rojo sourcemap default.project.json` showed one Script and two ModuleScripts in DalbitShared and excluded both tests. Metadata selects Client and enables the entry.
- `stylua --check` and `selene` passed on all five Luau files. Selene reported zero errors, warnings or parse errors.
- I ran both test bodies using `luau -O2 --codegen` with `luau_bundle.bundle_text` and the header fixtures in memory. I resolved the three symlinked requires to their actual files to avoid writing a temporary tree. Both passed in the frozen integration tree. The packing check isolated two optical unions in each family and excluded unrelated cabinet stock, plant, Operations and a wrong-class part. The current build keeps combs, labels, raised services and robot targets separate. The mock covered late camera, camera replacement, individual re-entry, pending removal, tree replacement, stop, restoration of a non-default modifier and restart.
- Discovery took 62 mock Heartbeats for 3,388 fittings. With every point already admitted the separate distance test took 36 updates to hide them from above. Across 12 synthetic inspection jumps 3,116–3,279 were hidden after settling. Nearby detail returned within three updates and all work settled within eleven. The two 300-update sweeps reported 51,893 and 48,251 fitting checks, 46,886 and 49,335 cell visits, and 4,440 and 1,328 writes respectively.
- In an additional in-memory sweep between successive inspection stations, no fitting within 15 metres stayed hidden over 6,619, 2,369 and 1,187 samples at up to 0.267, 0.747 and 1.493 studs per update respectively. The fastest of these three sweeps had at most two overdue far hides. These synthetic paths use the fixture's proxy centres and cross through the layout.

## Limits

No Studio or Play access, broad suites or gate in this assignment. I did not run a separate type analysis. There was no geometry change to validate against regenerated plans or live build gates. The client affects Play only. Actual rendered quality, stream timing, engine callback ordering, draw work and frame times remain unverified. Fitting counts are not triangle counts or evidence of an Edit improvement.
