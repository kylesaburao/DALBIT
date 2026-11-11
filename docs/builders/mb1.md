# mb1: monetization and player shifts (brief 61)

**Area:** brief 61 items 25 to 38 (`docs/prompts/61-monetization.md`): the store core and every Robux purchase, MOON
packs and gifts, VIP and Double MOON, the premium line and the VIP set, the MOON panel's STORE tab, server moments,
VIP booths first, photo mode extras, player shifts (the 6c2 port) and the role locks. Reports to m1 (the monetization
director), never to the user or director-1. Every helper runs on Sonnet. No test place: offline only.

**Files owned:**
- `studio/services/ServerScriptService/DalbitProfile/` and `studio/services/ReplicatedStorage/DalbitProfile/`: the
  profile, MOON and the shop, and the store (the one MarketplaceService owner).
- `Kit.Store` and `Kit.Profile` (not `Kit.Profile.Display`, which Build reads) in `studio/build/Kit.luau`; the items
  in `studio/build/Catalogue.luau` (not `Slots` or `PartSlots`, which `district_plan.py` parses). No constructor reads
  these, so they merge with their scripts.
- The MOON panel's tabs in `studio/player/client/Moon*.luau`, photo mode's extras in `studio/player`.
- The moment entries in `studio/sky` and `studio/club`, the VIP booth hold in `studio/npc`'s seat claims.
- Player shifts: `studio/services/ReplicatedStorage/DalbitWork`, `studio/services/ServerScriptService/DalbitWork`
  (new folders), the WORK and DECKS clients in `studio/player/client`, StaffBus seams in `studio/npc`.
- `studio/anim/out/premium`: SKY STEP, FLOAT, FIREWORK CHEERS (the user uploads them).

**Decisions (m1, on mb1's survey, brief 61 "m1's decisions on mb1's survey"):**
- Multipliers round each grant to the nearest whole, halves up.
- GIFT for Robux items and Gift MOON hides when either player's IsPaidItemTradingAllowed is false.
- Gift intents are saved in the buyer's profile before the prompt.
- Paid consumables are never refused after the charge, and an owed moment re-queues on rejoin.
- `Kit.Work` lives in `DalbitWork`'s own `WorkConfig`.
- The ECLIPSE and stadium player DJ is not built; the hall DJ's DECKS ports.

**Worktrees and branches** (session scratchpad `mb1/`):
- `wt` on `mb1-61` (integration);
- `core` on `mb1-core`;
- `parts` on `mb1-parts`;
- `photo` on `mb1-photo`;
- `work` on `mb1-work`;
- `anim` on `mb1-anim`.

**Live:** nothing yet.

**In flight:**
- the store core (with the Profile.server split);
- the premium and VIP parts;
- photo extras;
- the shift pure rules;
- the premium animations.

**On hold:**
- item 35 (role locks) and the role-specific parts of item 34, until the user answers mb2's proposal (item 39);
- item 37 (icon renders and the Play run), until a test place opens.

**Open items:** none yet.
