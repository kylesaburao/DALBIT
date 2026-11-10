# Brief 59: the stadium queue (director-1, 2026-11-10)

The user, 2026-11-10, picked all four queued items: the crowd fill, the fork foot, the laser clean-up and the roof
mouth. Then: "Dispatch the other work first, then interview me on the roof redesign." The roof mouth (item 4) waits
for that interview; its answers are recorded below as they come.

Every builder: never change `HttpEnabled`, never load code over HTTP. The usual rules apply (`docs/BUILDER.md`,
`docs/ops/rules.md`): focused suites while iterating, the full suite and the gate once per candidate, merge on focused
tests and the gate, one Play per batch through the director.

## Builders and places

| Builder | Test place (port) | Items | Starts from |
|---|---|---|---|
| b1 | TestPlace (34874) | 1, 2 | `docs/builders/b1.md`, `docs/builders/b3-stadium-crowd.md` |
| b2 | TestPlace2 (34873) | 4 (roof half) | `docs/builders/b2.md` (after the interview) |
| b3 | TestPlace3 (34875) | 3, then 4 (wall half) | `docs/builders/w1.md` |

## Items

1. **The stadium crowd fills fast and stands like a crowd** (brief 56 item 70; the user: "Yes, queue it"). Brief 58's
   playtest saw 48 in the stadium after about 17 minutes against 120 at Full, spread thinly over the floor. Find why
   the fill is slow and the spread thin, and fix both so the crowd reaches the Full count promptly and gathers densest
   toward the stage. ECLIPSE's crowd stays identical.
2. **The laser clean-up** (b1's open items in `docs/builders/b1.md`): split LaserPlan and the large Seoul production
   files before adding to them; the Edge posts and bar units (brief 51 items 48, 49); the flash gaps outside
   `FlashGuard.emitter`; the dead LaserGroups and rapid_fire code. No visible change except items 48 and 49.
3. **The fork's foot connector makes physical sense** (brief 56 item 68, its spec as written there): a bronze knuckle
   shoe with a socket on the branch's own axis, on a bearing plate wholly on the pier's head within the ring beam's top,
   bolt caps in a regular pattern; the top shoes under the edge beam checked and fixed the same way.
4. **The roof's arrival mouth is symmetric about 270** (brief 56 items 66 and 67). The roof half is b2's, the wall's arch
   re-centring and the forks' re-landing are b3's. Design by interview below; nothing starts before it.

## The roof interview (2026-11-10)

(answers recorded here as the user gives them)
