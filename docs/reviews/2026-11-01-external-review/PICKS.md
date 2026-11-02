# The user's picks from the external review (2026-11-01)

The review read main at a30ef274. Main gained only docs commits after it, so every finding below still applies to the
code. The user triaged the director's grouped list (AskUserQuestion, 2026-11-01). Each picked group is fixed this
session.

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
