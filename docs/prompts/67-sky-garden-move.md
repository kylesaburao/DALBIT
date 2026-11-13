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
