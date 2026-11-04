# Part budget for brief 42's MOONLIGHT delivery (2026-11-03)

Cap: about 500,000 parts with streaming (the user; brief 42 item 2).

## 1. MOONLIGHT now (measured, read-only)
Studio `MOONLIGHT (placeId: 104997607967276)`, Edit DataModel, read-only execute_luau, BaseParts per Workspace child:

| Workspace child | BaseParts |
|---|---|
| Dalbit (all in Building) | 54,707 |
| DalbitContext (Skyline 20,228, SkyGarden 16,538, OwnTower 1,723, Taxis 136) | 38,625 |
| DalbitDistrict (139 children, 111,693 descendants) | 103,561 |
| README, Terrain (no child parts), Camera | 0 |
| **Workspace** | **196,893** |

This matches brief 42 item 6's "MOONLIGHT (196,893 parts)" and b6.md's part-cap gate exactly.
Fixed base without the district: 54,707 + 38,625 = **93,332**.

## 2. The rebuilt district
- s1.md: offline mock on site3 5c109b11, 104,463 parts become 108,712 (+4,249).
- The offline mock counts 902 more than the live district (104,463 vs 103,561 measured).
- Live + delta: 103,561 + 4,249 = **107,810** (low). The offline absolute is **108,712** (high).
- TestPlace5 build 4 measured an earlier variant at 107,543. The range is tight; this is a firm figure.

## 3. Seoul sections (Workspace.DalbitSeoul)
| Section | Low | High | Sources |
|---|---|---|---|
| Site | 17,761 | 20,852 | Low: site3 gen.log, "5901 in rows + about 11860 in 327 pieces = about 17761", where the pieces are estimated. High: TestPlace5 build 4 measured, an older layout from before the towers-against-drum adaptation. |
| Stadium | 9,344 | 9,344 | The same in gen.log, TestPlace5 build 4 and TestPlace (s2.md/s3.md). |
| Production | 10,266 | 10,747 | Low: site3 gen.log ("10266 Production parts"). High: TestPlace measured (b1-tp-cand, seoul-s3-main, the newest s3 build). TestPlace5's 9,986 is older. |
| Towers | 56,482 | 56,482 | s4.md: s4-fold 4cdb1032 (v2 with lobbies and sky floors), "Towers 56,482 parts". gen.log's 41,115 is iteration 1 and superseded, so it is not a low bound. A single figure with no upper bracket. |
| Below | 20,951 | 21,300 | Low: TestPlace2 measured (s5.md, before the fix pass). High: s5.md item 5, "about 21,300". Answer 39 sets 25,000 to 60,000 as the cap, and s5 grows detail only if the user asks (sensitivity row below). |
| Roof | 30,000 | 45,000 | Brief 42 answer 130 ("about 30,000 to 45,000"). Nothing has been built or generated. |
| **Seoul total** | **144,804** | **163,725** | |

## 4. Sum against 500,000
| Case | Base | District | Seoul | Total | Headroom |
|---|---|---|---|---|---|
| Low | 93,332 | 107,810 | 144,804 | **345,946** | **154,054** |
| High | 93,332 | 108,712 | 163,725 | **365,769** | **134,231** |
| High, Below at answer 39's 60,000 cap | 93,332 | 108,712 | 202,425 | 404,469 | 95,531 |

The total stays inside the cap in every case. The net growth over today is +149,053 (low) to +168,876 (high).

## 5. Weakest estimates (weakest first)
1. **Roof**: a pure estimate with nothing generated, a 15,000 spread, and the largest single unknown.
2. **Towers**: one figure from a fold regenerated with FAILs still open (b4's SKY GATE lobby vs portal_column.003, a
   glazing overlap). The v2 re-layout under b4's heads is still pending, so the figure has no upper bound.
3. **Site**: a plan estimate with "about" for its 327 pieces. The measured 20,852 is from an older layout, and the T
   conflict in s1.md is open, so the site may still move.
Stadium, Production, Below (at its current detail) and the district are firm.

## Notes
- Brief 42 item 6 estimated the towers at about 16,500 (megaframes 9,000, lobbies 3,000, sky floors 4,500); v2 is
  56,482, about 3.4 times that. Item 6's whole-addition range was 75,000 to 130,000. Without the roof the latest
  figures (114,804 to 118,725) sit inside it; the roof (answer 130, added later) takes the total past it.
- Assumption: the delivery leaves DalbitContext unchanged (it adds DalbitSeoul and rebuilds DalbitDistrict only).
- These are Edit-time counts. Runtime parts (characters, NPCs, food models, effects) come on top.
