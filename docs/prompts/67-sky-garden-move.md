# Brief 67: the Sky Garden's move to SKY GATE's park (brief 66 step 2)

## The user's words

- Brief 64 item 21 (`docs/prompts/64-tower-facades.md`, around line 72): "Move to SKY GATE": the park in item 13 is the
  Sky Garden of MOONLIGHT's own tower; SKY GATE's park and painting are built now as geometry, and "the follow-on brief
  moves the runtime".
- Brief 66 answer 4: "Move to SKY GATE's park": its runtime moves to SKY GATE's park first, in its own brief; floor
  181 retires.
- Brief 66 answer 14: "Proceed with the moonlight building swap".

## Scope

1. **Owner:** skygate-sky (Opus builder; `docs/builders/skygate-sky.md`). Fine physical design goes to Fable
   subagents; code to Opus implementers.
2. **Planning first.** Survey every runtime system that reads the Sky Garden on floor 181 (scripts, Kit values,
   context, NPCs, sound, sky, the bars' tray route, README section 24) and every geometry it needs at SKY GATE's park;
   write the move plan with one proposed answer for each open point and bring the questions to the director. Nothing
   is built or moved until the user accepts the plan.
3. **Boundaries:** the house lifts losing floor 181 and the service lift its GARDEN stop are gust-sky's (brief 66);
   the park's geometry and planting are b6's and b7's (brief 64); skygate-sky's fit-out is unchanged by this brief
   except where the runtime needs room.
4. **Turn 2** in MOONLIGHT, before brief 66 step 4's move.

## The user's answers on skygate-sky's plan (2026-11-12; `docs/detail-notes/67/sky-garden-move.md` section 10, aed1b627e)

1. **The park's tea:** "Park tea attendant": a tea attendant stays in the park and serves the pavilion; no restaurant
   staff come up (not the plan's recommendation).
2. **The stop name:** "하늘정원 SKY GARDEN": SKY GATE's three park stops read 하늘정원 SKY GARDEN; the visit, its night
   goal and the menu title keep their words, so saved progress carries over.
3. **The painting's glow:** "Hidden tinted lights": nine hidden low lights in the park, tinted with the painting's
   colours, give its spill on the ground (not the plan's recommendation).
4. **The old storey:** "Like its lower sky storey": a glass rail, a lawn with trees and a glass room with a lit ceiling,
   seen from outside only.

**The director's calls** (2026-11-12): the plan's invisible decisions (section "director's calls") are accepted. The area
file is the plan's record (no separate HANDOFF.md). skygate-sky builds offline now; the additive landing, turn 2 and the
removal landing each wait for the director's release.

## Resumed (2026-11-13)

The user, asked whether to start brief 67 now beside brief 66's post-move fixes: "Start brief 67 now". The director's
calls: skygate-sky builds offline from `docs/detail-notes/67/sky-garden-move.md` and its area file. Turn 2's order (item
4: before brief 66 step 4's move) is overtaken: turn 3 is live with Kit.Lifts.Closed = { GARDEN }, so brief 67's MOONLIGHT
turn comes after turn 3. Before gust-sky's held commit 0cdc4e917 (`gust-sky-g`, retiring floor 181 and the GARDEN
stop) can land, skygate-sky fixes its readers: SkyGarden.luau:408, seat_facing, the build mock and the sky ceiling. The
jeongja's stable names are in `docs/builders/b7-tower-detail.md` "Next" item 3. Answer 21's interior hall and park and
MOONLIGHT's walls as a room belong to dir1's builders (gust-hall, gust-room), not to this brief.

**The director's calls on skygate-sky's landing order** (2026-11-13):
- L1, the reader fix (`Kit.SkyGarden`, the five readers incl. `Build5o.rootNames`): a Kit value a context constructor
  reads, so it rides turn A with L2 (`docs/ops/rules.md` "When studio/build merges"), not landed early.
- Two turns. Turn A: L1 + L2 (gust-sky's 0cdc4e917 + 5b: the garden kind out, floor 181 as the closed storey,
  `Kit.Lifts.Closed = {}`). The garden is closed and unreachable since turn 3, so it leaves before the park's runtime.
  Turn B: L3 (the park runtime) + L4 (the Rust park page, b6's hooks).
- b7's "Next" item 3 (stable names TeaTable, TeaCushion1-4 in garden_fit): skygate-sky's implementer, to b7's spec,
  telling b6 (b7 is not running).
- b6's four park asks start after its set_back and ridge-roll items, for turn B.

**Turn A released** (the user, 2026-11-13, shown the candidate `turnA-67` b0e6e2d3c: the old Sky Garden out and floor
181 the closed storey, the trench sizzle, ECLIPSE about 16 dB down with its door spill, the Bamboo Prism's skyline slot
from brief 60's 2026-11-10 roads work, the turn-3 backups deleted: "Release it"). Holder skygate-sky; the director
lands with `land.sh --director`, then the moonlight-writer applies it.

**Turn B released** (the user, 2026-11-13, shown candidate `skygate-sky-67-turnB-cand` 57baac971: SKY GATE's park live,
the tea kiosk of 194 parts with its attendant, the stops reading 하늘정원 SKY GARDEN, the painting's seams Neon at night
with nine spill lights, the park's day/night sound, the updraft at the park's guards; GUST, NEEDLE and the Building
unchanged): "Release it". The kiosk's four unnamed finishes (fridge glass, glow strips, stainless ware, ceramic jars)
on the house P:Glass, P:Glow, P:Stainless and P:Ceramic: "Keep house palette". The tablet pad, napkin box and utensil
box are a next pass. Holder skygate-sky; the director lands with `land.sh --director` after b6 OKs the mock fix.
