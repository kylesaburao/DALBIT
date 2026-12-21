# Brief 88 transit Play checklist

Use a fresh test place Play, with the assigned desktop or phone setup. Act through player controls. Walk to each location and wait for the live doors, pads or seats to stream in. Record the action, visible result, input and viewport for each check. Report missing access, routes or riders as untested. Use the displayed server countdown and actual door, seat or touchdown changes for timing. Do not set attributes, send remotes, load runtime modules or make purchases.

| Step | Owner and player path | Evidence |
|---|---|---|
| 1 | LiftClient and LiftPrompts via a lobby CALL LIFT prompt and the indicated car | On entering the open car, the hall prompts disappear and the LiftTravel sheet shows served stops highest first. Check a passenger bank and a service bank if reachable. The service car omits G. |
| 2 | LiftTravel via floor buttons, OPEN and CLOSE | While stationary, try OPEN then queue two stops and press CLOSE. Each requested stop stays marked until served. Watch the floor and direction, LOADING if streaming holds the doors, and the doors opening. Leave and approach the call panel again. The sheet disappears and the prompt returns. |
| 3 | SkyCarClient and SkyCarRide via the scheduled bay RIDE prompt | Sit, check that world prompts disappear and the destination is correct. Use RIDE NOW with E, gamepad X or touch. Check that a quick second press does not skip. Inspect the clock, route, any pad wait and touchdown. At LANDED, jump or gamepad A stands the rider up. The ride sheet clears and the nearby prompt returns. |
| 4 | SkyCarHud and SkyCarRiderLock via a second ride | While the ride action is available, type E in chat without sending and verify the ride is unchanged. Leave chat, use SKIP in flight and verify the rider can move and see prompts at the destination. If a refusal occurs, observe the result and retry after it clears. |
| 5 | SkyCarTravel via RIDE with multiple destinations, where available | The picker takes focus for keyboard or pad. Move between destinations. B returns from a picker opened on the landed sheet. Choose a destination. A refused choice replaces only its own row, then restores it. Single-destination routes go directly to the ride. |
| 6 | MoonTabs and SkyCarVipFlow via MOON then VIP | A player without access sees VIP ONLY, unavailable summon and GET VIP with the configured pass price. Stop before pressing GET VIP. An eligible VIP or staff player may summon at an open spot. Confirm cooldown, immediate SEND AWAY and its result. If refused, check that the reason and retry action are separate. |
| 7 | SkyCarPilotInput and PilotTravel via an eligible player's summoned car and pilot seat | Use L or LOCK. Hold UP, DOWN and BOOST with E, Q and Shift or touch. Release a touch outside the button and check the hold ends. Check speed, altitude and clearance near a surface. EXIT up high should read TOO HIGH. Descend and exit low. Check jump, run and nearby prompts return. |
| 8 | SkyCarSeatWatch via another player's open passenger seat | Confirm the pilot name and live instruments without pilot controls. Leave the seat and check that the passenger sheet disappears. |

During transitions check that at most one of the LiftTravel, SkyCarTravel and PilotTravel sheets is visible. Watch the top edge while contents change at the same viewport. On a short screen scroll to the last action and verify it remains reachable without touching movement controls. Where a notice is active during a transition, check that it and the travel controls stay apart. Record any console error with the step that triggered it.

## Service startup and indoor marker

SkyCarVip and SkyCarMarker follow the server's bay availability. On a fresh join open MOON and inspect the live console. In a place without bays, the rest of the menu should remain usable and the console should have no infinite-yield warning for the cars folder or pilot event. On a place with bays, repeat step 6 after the service becomes available. Check for a single VIP entry. If the service was present at join, mark late arrival untested.

From indoors, use SUMMON as an eligible player. When the car waits outside, walk toward the SKY CAR marker and check its displayed distance decreases. Send the car away through VIP and confirm its marker disappears. After the displayed cooldown ends, repeat and check there is only one marker.

## Lift eligibility and transfers

Repeat steps 1–2 using each available bank. Compare the car's buttons with the bank named on the directory. For two-stop cars, select the other stop and ride back. Record absent or inaccessible banks separately.

- At GUST use the house lifts. Check passenger travel between 150 and 151 and check G and 181 only where served. There is no separate GUST tower bank. Try the service bank as a guest and check it omits G.
- Where the park lift is live, change cars at 151. Ride the separate park car to PARK on J’s court and back.
- At NEEDLE and SKY GATE start at L LOBBY. Select TERRACE where served, then the SkyFloor destination. Check SKY DECK at NEEDLE and SKY GARDEN at SKY GATE. Walk across the park to each SKY GATE leg bank, check that only that leg's terraces and park stop are offered, then ride to a terrace and return.
- Enter each accessible below-street lift. Verify that the car offers its published stops and excludes the staff teleport destination B1 PIT.

On 844×390 landscape and 390×844 portrait, open and close chat inside a car. Scroll to OPEN and CLOSE and tap each without moving or jumping. Where VIP is available, scroll MOON to the last VIP action and back to the top. Keep GET VIP unpressed.

## Deferred flight coverage

TestPlace lacks the SkyCar pads and template. In that place record the absent-service startup check only for SkyCar. Defer steps 3–8 and the indoor marker check until a place with the required assets and an eligible player is available.
