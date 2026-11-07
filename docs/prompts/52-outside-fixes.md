# Brief 52: gaps at the stadium towers' feet, and seats facing backwards

The user, 2026-11-07: "Also fix in additional pass: there are gaps in the interface between the stadium towers and the ground, where players can fall through the void. That should be filled in, and there are in general seats outside of the moonlight tower that are facing the wrong way 180 degrees. Some are benches by stadium tower, and others throughout the outside map".

1. **Tower feet.** Every gap where a stadium tower meets the ground (the Site, the plaza, the stadium's ground ring) through which a player can fall into the void is closed with ground in the surrounding finish. Proof: an offline check over the plan data that every tower's footprint edge meets walkable ground with no gap a player fits through, run with the suites, and a Play walk round each tower's foot.
2. **Seats facing backwards.** Every seat outside the Moonlight tower (benches by the stadium towers, and seats across the outside map: streets, plazas, the Sky Garden and the rest of the context) faces the way a sitter would expect: its back against its back, the sitter looking away from the backrest. Proof: an offline check over every seat in the context plans that the seat's facing agrees with its backrest side, and a Play read of a sample per kind.
3. Both checks are kept as tests so the faults can't come back. The fixes go live with the next context rebuild in MOONLIGHT, batched with the roof's turn where ready.

Owner: b3 (the Seoul context area), surveying now through helpers while the roof finishes; the director's call, for the user to overrule.
