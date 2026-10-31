# 6b2 survey notes (builder4's subagents, 2026-10-31)

## ECLIPSE booth and a guest DJ (HEXA, decisions 56, 72)

- Roster: ClubLife's local `djs` (ClubLife.server.luau:833-837), Hina always `djs[1]`;
  B2B DJs appended at their waiting spot (:1225-1236), removed on leaving (:1271-1279).
  Rotation is index arithmetic in studio/club/B2B.luau (nextPrimary :247, primaryAt :251,
  primaryFor :255, upcoming :269, eventOff :276), index 1 hard-coded as Hina.
- Rotation runs only in the event (`b2bLoop` :1393-1475); outside it :1460-1468 forces Hina
  primary every tick (the guest needs an exception there).
- `trip(look, side)` (:1187-1305) is the whole walk-in, booth and walk-out lifecycle from in
  front of the lower service lift door; `look` is a parameter; `wanted()` (:1190) keys on
  eventOn and early[look]: a guest needs its own condition.
- The booth has three spots (B.Deck and two B.Wait, Kit:5770; clearance asserts
  Kit:5812-5856); B.Djs = 3 (Kit:5713). A fourth body needs new spots and asserts.
- Early-DJ lounging on the VIP tiles (:1239-1265, EarlyDjs.mayLounge, VipMax Kit:5357) is a
  template for bodies on the VIP floor; no VIP-rail standing code exists.
- Tests: studio/club/tests/b2b.luau, early.luau, djplan.luau, djgear.luau, cueclock.luau.
