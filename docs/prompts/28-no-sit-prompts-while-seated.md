# 28: no Sit prompts while seated

A fix request from the user (2026-10-31: "when seated, sit down prompt for other seats should not
appear. It looks cluttered and doesn't make sense"). Builder: builder3 (TestPlace3, port 34875),
scripts only. Directed by `k-bbq-roblox-93`.

```text
You are builder3 (director: k-bbq-roblox-93). Read the README's "Sit on any seat (phase 5q)"
section and Kit.Seats.

1. While the local player's character is seated (Humanoid.SeatPart set, any Seat or VehicleSeat,
   including a lift or the cart if it seats them), no SitPrompt shows for that player. Every
   other player's prompts are unchanged. Once the player stands up (jumps out or is unseated),
   the prompts show again under the existing rules: a free seat, line of sight, Distance.
2. Do it on the client (prompts hidden locally for that player only), keyed off the prompt's
   name from Kit.Seats.Name with no literal. Keep SeatPrompts.server as the one owner of the
   prompts themselves. As a guard, the server press check also refuses a press from a player
   who is already seated.
3. Other prompts a seated player uses (the table's menu, the grill, the bill) are untouched.
Offline test for the rule if the code has a seam for it; one short Play check in TestPlace3
(sit, see no Sit prompts on the neighbouring seats, stand, see them return); one capture to the
director. Merge to main as scripts (no Building change); README section updated; DECISIONS.
```
