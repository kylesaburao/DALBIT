# The user's picks from the external review (2026-11-01)

The review read main at 9b0b363f. Main gained only docs commits after it, so every finding below still applies to the
code. The user triaged the director's grouped list (AskUserQuestion, 2026-11-01). Each picked group is fixed this
session. **Status at the close (main 10bda64b): every picked group is fixed and merged.**

## Picked

**Food and ordering**
- Cheating holes: F1-04 (the legacy Act remote bypasses the hand's access rules), F1-02 (gifts have no per-target
  limit).
- Table switch bugs: F1-01 (SWITCH leaves the hand spots behind), F4-03 (a switched ticket breaks its kitchen batch),
  F1-05 (a placeless diner shares an away diner's held seat).
- Staff jobs that never end: F1-03 (drinks jobs never finish: string vs number job id), F4-04 (an unreachable job is
  retried forever).
- Ordering dead ends: F1-09 (ordering after CHECK leaves the meal checked), F1-08 (a standing diner's tablet MENU can
  never order).

**MOON and server safety**
- MOON saves that fail: F3-01 (one-shot leave and shutdown saves), X17-01 (meal MOON lost when the diner quits).
- Double-spend lock: F3-03. The fix the user picked: do the spend check inside the save (the UpdateAsync transform
  `datastore-sketch.md` planned), keeping DECISIONS b25-15's floor at 0 for failed loads (review question 2).
- Rate limits on remotes: the shared limiter on every remote (theme 1): F3-02 (profile Request), F4-01 (the Party
  throttle keyed by the client's action), F6-04 (GustRequest, Playing/Sticks, Tool equips).
- Toast MOON farming: F3-04. The user's answer to review question 9: the toast's +5 MOON pays only during a meal.

**Client and engine**
- Leaks and stalls: F10-01 (Footsteps' weak table keeps every model), F7-01 (removing the deck DJ kills the B2B
  controller), F13-04 (the Sky Garden ceiling's recolour queue drops tiles).
- Grill strip stranded: F1-11.
- Gate misses crashes: F14-03. **The user approved this change to the code-quality gate** (2026-11-01): a crashed or
  failed luau-lsp or selene run must fail the gate, not count as zero diagnostics. This is the only gate change
  approved; thresholds, the file list and the baseline stay as they are (CLAUDE.md "Gate tampering is forbidden").

## Not picked

- F2-01 (phone taps act about one topbar height above the finger): not this session.
- Every other finding: not this session unless the user asks.

## Answers to the review's questions

- Question 1, the staff group: joining group 802018614 is closed (the user), so any member at any rank stays staff.
- Question 2: as under Double-spend lock above.
- Question 9: as under Toast MOON farming above.

## Design answers given while fixing (the user, 2026-11-01)

- F6-04, the gust: the server plays a gust only after it saw that player set down at an edge, plus the shared limiter.
- F1-02, gifts: a table holds at most 4 unfinished gifts (in flight, delivered and not finished; a Kit.Food value); a
  gift past that is refused with a short panel reason; gift entries no longer count toward the recipient's TABLE FULL.
- F1-05, a held seat: the sit still works; the sitter gets no place there until the hold ends or the owner clears it,
  with a one-row note on their screen that it is someone's place.
- F4-04, an unreachable job: after 3 failed walks (a Kit.Npc value) the next staff member is set at the job's stand
  point and finishes it, with one warning per job.
- The bottle tool's drop: brief 37 answer 153.

The director's calls within the picked fixes: F1-09, an order on a checked meal reopens it (a second CHECK brings a
second bill); F1-08, a standing member's tablet order goes to their place's seat and their held place counts for the
TABLE cap, including a host-desk lead who has not sat yet (the led table's first free seat); every remote, food ones
included, goes onto DalbitShared.Limiter, SettingsChange excepted (it coalesces). F7-01: when the deck DJ is removed
mid-set the deck goes to the DJ being handed to, else Hina.
- F3-03, a refused spend (the user, 2026-11-01): a shop purchase the stored balance can't cover is refused with a
  one-row NOT ENOUGH MOON toast in the house look; a gift whose payment is refused is cancelled too (no payment, no
  item for the recipient), with the same toast to the giver.
