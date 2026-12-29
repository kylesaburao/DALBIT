# Brief 91 operations suspension review at 655e0ab3c

Two material omissions under docs/prompts/91-data-centre.md:96 “Restore missing physical details”. File references below are under studio/build/Build at the reviewed commit. Measurements are Blender world U,V,H metres above the machine floor.

1. **High — missing overhead forks and reduced hanger assemblies.** DataCentreRooms.luau:515–530 emits “Hanger”, “Sleeve”, “LockRing” and shoe bolts. DataCentreKitRooms.luau:34 sets “HangerRadius = 0.09”. DataCentreFrame.luau:420–430 supplies trusses and “HangerSeat”. Looking up from the hall, the eight diagonals from room to pickups disappear, leaving four thin stainless cylinders with three small sleeves each. Restore the forked assemblies and connection details around the existing axes, respecting the approach clearance.
2. **Medium — underside loses both direct girder lines.** DataCentreDecks.luau:200–285 places “Chord” at “r[1] + D.Bearing / 2, r[3] - D.Bearing / 2” and “CrossHead” at hanger V. With DataCentreKitDecks.luau:16–24 and DataCentreLayout.luau room bounds, these are side trusses at U ±6.751 and 17 joists spanning 13.252 at H 5.03–5.28. From the engineering tables the two flanged girders and their luminous strips joining the feet at U ±4.32 are absent. The single stone pan and low “OakLip” also omit the layered curved steel, cove and oak floor edge. Restore the visible bearing lines and edge layers while retaining the separate room floor.

## Measured reference

The four hanger axes match DataCentreLayout.luau:245–259 and docs/detail-notes/narae-data-centre-design.md:447. For each V = −25.79 or −9.13 and sign s = ±1, U = s × 4.32. Sizes follow U × V × H. Heights below indicate centres unless given as ranges.

- Four blackened upright sections 0.5184 × 0.32 × 10.18, H 4.18–14.36. The source plan allows 14.37.
- Eight pewter braces in constant V planes, two per upright from (U,H) = (s × 4.32, 9.50). Outer ends (s × 7.99, 14.20), section 0.35 × 0.27. Inner ends (s × 1.99, 14.20), section 0.35 × 0.25. Second section dimension runs along V.
- Four half headers each 4.752 × 0.56 × 0.57 at H 14.10 from U 0 to s × 4.752. These join across the centre under each transverse truss. The full 28 m pickup axes are present in DataCentreLayout.luau:512–515.
- Sixteen stainless collars 0.8208 × 0.53 × 0.54 at H 4.63, 5.35, 9.40 and 13.98. Thirty-two black bands 0.864 × 0.55 × 0.034 at ±0.20 from those heights. Four brackets 0.648 × 0.92 × 0.36 at H 9.18. Sixteen U-axis pins length 0.8928 at V ±0.15 from centre and H 9.25 and 9.55.
- Two pewter girders 0.5472 × 17 × 0.48 at H 4.54, two stainless flanges 0.8208 × 17 × 0.052 at H 4.295 and two diffusers 0.1267 × 16 × 0.02 at H 4.261. All at U ±4.32, V −17.46.
- Two transverse heads at V −25.19 and −9.73 measuring 8.64 × 0.29 × 0.43 at H 4.57 plus two flanges 8.9136 × 0.48 × 0.04 at H 4.34. Fifteen U joists at V −24.46 through −10.46 on 1 m centres, web 12.024 × 0.14 × 0.14 at H 4.565 and flange 12.024 × 0.26 × 0.036 at H 4.484.
- Two portal beds 3.6432 × 1.02 × 0.49 at H 5.02 with two cap plates 3.6432 × 0.58 × 0.15 at H 5.323. Nine rounded shell layers include floor oak H 5.35 and cove H 5.284, roof oak H 8.882 and cove H 8.982.

## Evidence and limits

Compared git hash-object docs/narae-captures/hall/GUST.blend with git rev-parse 655e0ab3c:docs/narae-captures/hall/GUST.blend, both d49e6ccf90b32bf6516efd41dcc75a058e295271. Blender 5.3.0 --background --factory-startup --disable-autoexec with a read-only --python-expr grouped mesh vertices by connected edges, applied matrix_world and measured bounds and brace end-face centres. “Cradle | oak rim, steel bed and suspension” has 2,440 vertices in 137 components including trim. The transform is U = −1.44y, V = x − 17.46, H = z. Collection 28's separate upper grid mesh is present in the file outside the active scene object list. Cross-checked construction using git show and git grep. No Studio inspection, build, gameplay or structural engineering verification was requested in this comparison.
