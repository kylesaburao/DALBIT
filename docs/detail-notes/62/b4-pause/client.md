PAUSED (b4 client-only task), branch b4-62-client at 1845f9d06 (origin/main), worktree /Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b4-client, no code changed.
Findings so far (scratchpad b4r/client-scan.txt, client-onlypicks.txt, client-perfile-before.txt partial 166 files):
- 89 truly client-only commits of the last 400 client-touching: context/club picks only on club/client Show changes (closure, real reads) and on e0fd8cb3a (DalbitFood).
- e0fd8cb3a's over-pick: build_mock_test.py `os.path.join(repo,"studio","services","ReplicatedStorage","DalbitFood", name + ".luau")` over the FOOD_MODELS tuple becomes a folder read of DalbitFood, so every importer (context boutique, district_counts, seat_facing, seoul_graft_*, club prepared_freshness, gates and lifts py tests) is picked at folder tier for any DalbitFood file.
- Suspect coarse rules in reads.rs scan_py: `deep` (any recursive=True/os.walk/rglob/ls-files in a file makes all its join folders recursive) and `ls-files` adding ("studio", deep).
- Real read kept: seoul_below_* read studio/lifts/client/LiftNames.luau (seoul_below_lifts.py LIFT_NAMES_LUAU).
