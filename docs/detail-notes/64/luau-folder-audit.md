# DalbitSeoul as Folders, elements as Models: audit summary (read-only, 2026-11-11)

b5's audit, copied by b6 for brief 64 (the Folders and Models package moved to b6). Line refs are as b5 read them on 2026-11-11; reconfirm each before use.

- Creators: SeoulBuild.luau:62,67 (root and sections, Instance.new("Model")) -> Folder. Types Model->Instance: SeoulParts.luau:39,179; SeoulRows.luau:149,167,405,418-422; section constructors SeoulStadium:26, SeoulProduction:144, SeoulTowers:382, SeoulBelow:22, SeoulRoof:15, SeoulSite:146-160; SeoulBuild.swap 128-150.
- Behaviour: Build5o.luau:254-256 assert(root:IsA("Model")) -> Folder. Build5o counts `models` (188-189,100-146): expected diffs change.
- Element Models = SeoulRows.buildModels (112-128, Models rows parent 0). Pages must put every part in a Models row (no model 0) or a loose part sits in the section Folder.
- Class-agnostic already: SeoulGraft, SeoulPatch, SeoulTree (pairs by Class+Name+content: element names must be stable, sourceId-derived), SeoulFingerprint (units become per element; more yields), SwapMover, SeoulRewire, CityLights, SeatPrompts, DjScreens.
- First deploy must be a whole SeoulBuild.swap (SeoulGraft refuses when the section's class changes).
- Snapshot.rows(DalbitSeoul,false): keys become section names; with modelRows, element names must avoid / | newline and a leading "(".
- Runtime name/depth readers that must keep nesting and names: lifts LiftBanks.luau:111-143, 322, 410-420 walk DalbitSeoul.Towers.<Key>.<Floor>.LiftLobby and Below.<id>.<landing> (paths from seoul_towers_lift.py:55-70,368-389; seoul_towers_layout.py:146 PATH_ROOT; seoul_below_lifts.py:579); tests liftfields.luau:324,528-529,732,825. Stadium client: StadiumStrips.luau:313-346,389, StadiumRings.luau:334-339, StadiumFixtures.luau:238-243 need rig, Frame, Sensors, reveal Models as exactly named direct children of Production/Stadium. RaveRig needs the rig to be a Model with its tag.
- Chunk Models: Kit.chunk (Kit.luau:5599) via SeoulParts.chunker (Site Pieces_n; Towers Shaft/Detail in SeoulTowersFacade).
- Placement strings (Meta col 4, PlacementGroup attr) are read only by Python generators/checks, not runtime Luau.
- Tests to update: seoul_core.luau:40-61,190-198; seoul_build5o.luau:78-95,203; seoul_graft.luau:43,80; seoul_fingerprint.luau:550; seoul_swap.luau:44; seoul_production_real.luau:167; StadiumRenderKit.luau:438-442; venuestage.luau:442; README mirror lines ~7031, 7166.
