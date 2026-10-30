# 5d test snippets

b3's pre-written Luau for the 5d Studio runs (the Lighting test window and the Play tests in `../runbook.md`,
`../sound-design.md`, `../bugs.md` and `../time-of-day.md`). None of these ship: Rojo doesn't map this folder and
nothing in the place requires them. Each file is one `execute_luau` call: paste the whole file, with
`datamodel_type` as below, after editing the parameters block at its top. Each returns one compact string, runs
for seconds (the longest are `clubrig_bursts` "run" and `sky_watch`, by their parameters), waits with `task.wait`
in every loop, and names whatever it makes `__b3...` and removes it at the end (or in its own restore/read mode).

Coordinates: plan (x, y, z) is world (x, z, -y); the lower floor is world Y 0, the dance pit's floor -2, the main
floor 20.

| Snippet | Datamodel | Parameters | Does |
|---|---|---|---|
| `dawn_noon_lighting.luau` | Edit | `DAWN`, `NOON` (from, to, step), `BISECT_TOL` | Records Lighting and its children (Atmosphere, Sky, effects), sweeps ClockTime 4.5 to 7.0 by 0.05 and 11.5 to 12.5 by 0.25, returns sun and moon bearing (atan2(x, -z)) and altitude (asin(y)), bisects the sunrise and the moonset, restores every value and reports any that didn't come back exactly |
| `dawn_light_switch.luau` | Edit | `MODE` set/restore, `CLOCK`, `SETTLE` | Sets ClockTime for a capture of the moon-to-sun light switch; the first set keeps the place's ClockTime on `ServerStorage.__b3DawnSwitch`; restore puts it back and removes it |
| `muffle_state.luau` | Client | `POINTS` (label, plan x, y, floor z), `WAIT`, `PROBE_UP`, `RETURN_HOME` | Stands the character at each point (anchored, feet on the floor a ray finds) and reads ClubMuffle's fader Volume, filter Frequency, BassFader Volume and the state they match |
| `club_level.luau` | Client | `POINTS` (label, world head position), `AVERAGE`, `SETTLE`, `MOVE_CHARACTER`, `HEAD_ABOVE_ROOT` | The audio-check method: other sounds muted locally, `__b3Listener` part with AudioListener -> AudioAnalyzer, normalised by an analyzer off `Sound_Eclipse.MusicEclipse`, 2.5 s mean per point, dB vs the first point; restores volumes, the character and its AudioCanCollide, destroys the __b3 instances |
| `inject_server_call.luau` | Server | `MODE` call/read, `TAG`, `MODULE`, `FUNCTION`, `ARGS`, `BODY`, `WAIT` | Makes `ServerScriptService.__b3Call_<TAG>`, a Script that requires the module (or runs `BODY`) in the game's own VM and writes Ok/Error/N/R1..Rn/Done as attributes; "call" returns the outcome if done within `WAIT`, "read" collects a pending one; both destroy the Script |
| `sky_watch.luau` | Client | `MODE` every/bracket, `EVERY`, `SAMPLES`, `LO`, `HI`, `MARGIN`, `STEP`, `MAX_WAIT`, `MAX_SAMPLES` | Samples ClockTime, Brightness, Exposure, StarCount, SunAngularSize, Atmosphere Density, sun/moon altitude; "bracket" samples every 0.25 s while ClockTime is inside the moonrise/moonset bracket, or says how many seconds until it gets there |
| `sky_request.luau` | Client | `REQUESTS` ({attribute, cue} list), `AFTER`, `GAP` | Fires `SkySync.Request` with each and returns Cue, RainCue, HoldAt before and 1 s after (and the player's SkyStaff) |
| `capture_camera.luau` | Edit (`MODE` "edit") or Client ("client", "restore") | `VIEW`, `WAIT`, `SUNRISE_BEARING`, `PARK_BACK`, `PARK_DOWN` | Aims the camera at a named view for 2 s and returns the `screen_capture` camera_position / look_at_position; the client mode also parks the character (anchored, hidden) by the eye so the Custom camera stays near it after the MCP's reset; "restore" undoes that |
| `clubrig_bursts.luau` | Client | `MODE` run/start/read, `SECONDS`, `MOVE_TO_CLUB`, `PIT` | Counts rising edges of the Rig model's Burst attribute over the window: bursts a minute (5c1's gate about 5), on-time, drops, the club Track and TimePosition at both ends |

Views in `capture_camera.luau` (world camera -> look-at): portal_north (172,27,-196) -> (172,22,-240); west_glass
(14,27,-112) -> (-890,80,108); north_dining (70,30,-165) -> (70,22,-215); east_glass (228,27,-130) ->
(1000,40,-120); east_sunrise, the same eye toward `SUNRISE_BEARING` (set it from `dawn_noon_lighting`'s sunrise
bearing; the Jade Pagoda covers about 89 to 111 degrees from the plate's centre).

Typical sequences:
- Dawn light switch (Edit): `capture_camera` (edit, east_glass or east_sunrise), then `dawn_light_switch` set at
  4.70, 4.76, 4.78, 4.80, 4.85 (the moonset bracket) and around the sunrise `dawn_noon_lighting` finds, a
  `screen_capture` with the returned arguments after each, then `dawn_light_switch` restore.
- Bug 1 and the bass path (Play): `muffle_state` with the portal, east wing, HWA and UMBRA points (doors as set),
  then `club_level` for the levels.
- Bug 2 (Play): `club_level` with the pit centre first and the SW corner's three points: each within 4 dB.
- A track change (Play, Server): `inject_server_call` `skip` with `{ "Eclipse" }`, then `current`; then
  `clubrig_bursts` on the client for the new track.

Not known until a run (say what a run shows when it's settled):
- **`Script.Source` from execute_luau.** It is a PluginSecurity property and execute_luau runs at a restricted
  capability, so `inject_server_call` may be refused; it then returns "Source not writable at this capability".
  The fallback needs a place change outside this folder, for b3 to decide: a generic caller Script kept in the
  place (disabled, under ServerStorage) that reads `Module`, `Function` and `Args` (a JSON string) attributes off
  itself and writes the same Ok/Error/N/R1..Rn/Done attributes; the snippet would clone it, set the attributes,
  parent it to ServerScriptService and enable it.
- **execute_luau's time limit.** Unknown: the blocking modes (`clubrig_bursts` "run", `sky_watch`, `club_level`
  with many points) default short; lengthen once a run shows the limit.
- **A thread spawned from execute_luau** (`clubrig_bursts` "start"): whether it keeps running after the call
  returns is unknown; "read" shows it (Elapsed not rising means it stopped), and "run" is the fallback.
- **Streaming.** `club_level` mutes again after every move (new sound chunks stream in near each point);
  `muffle_state` asks for the area round each point (`RequestStreamAroundAsync`, pcall'd) and reports
  "no floor hit" when the floor hasn't arrived.

Checked offline: every file parses and analyzes clean with `luau-analyze` (only "Unknown global" for Roblox
globals); `inject_server_call`'s generated Script source compiles for both a module call and a `BODY`;
`dawn_noon_lighting`'s sweep, bisection and restore ran against a mock Lighting. Nothing here has run in Studio.
