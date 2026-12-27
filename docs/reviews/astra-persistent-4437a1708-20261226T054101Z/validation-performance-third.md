# Brief 90 performance plan validation

Reviewed plan-performance-third.md against DALBIT main 0e64a98745224568f92b8fd9eb7168905e522c72. Both designs pass source review. Prioritize the lift change for recurring work across all ordinary cars, even when empty.

## MOTION-01 / VP-19 — Pass

studio/lifts/LiftBodies.luau:167–175,188–201,206–235 invokes “workspace:GetPartBoundsInBox(cf, size, overlap)” twice on the same cab. Sharing the result keeps both direct root and ancestor rules intact. LiftGeometry.luau:456–460 returns true on touch and otherwise uses “h >= 0 and h <= reach”. One floor projection suffices for both the local point and height. LiftLoop.luau:194–229 and Dispatch.luau:884–900,955–969 show synchronous car processing before the final roster read. The proposed scan-local roster preserves fresh request checks. LiftState.luau:147–160 still overrides riding moving cars. LiftCars.luau:68–70 uses a separate doorway zone.

For six ordinary cars and twenty rooted noncontacts, source arithmetic confirms 12 to 6 cab queries, 7 to 1 roster reads and 240 to 120 projections per due scan, plus six unchanged doorway queries. The proposed fixture distinguishes those calls and checks rider identities. Character resolution still scales with cars times players.

## MOTION-49 — Pass for the empty case only

Under studio/services/ServerScriptService/DalbitSkyCar, SkyCarPilotServer.luau:320–352 builds “table.insert(cars, vec(car.root.Position))” before reverse iteration. This dense array supports the empty check. SkyCarPilotPlace.luau:255–285,300–312 samples the suffix before “for _, at in cars do” then returns true when empty. Skipping sampling removes all K pose calls for each valid airborne replacement with zero player cars. SkyCarFleet.luau:370–379 requires pause(false) to clear a hold and write corrected Start. The plan preserves this call and waiting and cleanup branches. With even one player car, full corridor construction remains. Keep that part open. The plan's 43-pose example remains attributed evidence.

## Evidence limits

I used git status --short --branch, git rev-parse HEAD, rg, sed and file reads from the repository root to trace the above calls, compare audit rows 187 and 425, and check existing test headers and luau_bundle.py git source support. Unrelated untracked review and capture files were present. No implementation, suites, timings, Studio or Play by assignment. Actual savings, fixture counts and live behavior remain unverified. The plan retains the owner's exclusion of a separate handoff workflow.
