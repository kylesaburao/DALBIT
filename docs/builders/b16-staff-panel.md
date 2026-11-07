# b16: the STAFF panel's pending outline (brief 49)

**Area:** a STAFF panel button shows when it's waiting on the server (`docs/prompts/49-staff-pending.md`).

**Files:**
- `studio/sky/client/PendingRules.luau`: the pure rule, tested by `studio/sky/tests/pendingrules.luau`.
- `studio/sky/client/PanelPending.luau`: the runtime over it, `ui.pending`.
- `studio/player/client/HudPulse.luau`: the pulse. `HudChips.pending`, `HudTracks.pendingTab` and `pendingOption` draw with it.
- Kit values: `Kit.Display.PendingPulsePeriod`, `Kit.Display.PendingRingLowTransparency`, `Kit.Atmosphere.Panel.PendingSeconds`.

**What each button waits on:**
- TIME: Cue. RAIN: RainCue. DRONES: DronesStart and DronesEnd.
- MUSIC, per zone: SKIP and a row wait on Track_<zone> and Paused_<zone>; PAUSE on Paused_<zone>.
- CROWD: the level, Event and the lock. A venue's row: Setting_<id>; its EVENT: Event_<id>.
- LIGHTS: the server's At on every venue's Configuration; FOG BLAST FogAt; CONFETTI ConfettiAt.
- VISIT: Visiting and Waiting.

**Worktree and branch:** `b16-49-pending`, in the session scratchpad's `b16`.

**Open items:**
- A SKIP on a one-track list keeps the same Track_<zone>, so it runs the full 5 s.
- A refused VISIT press pulses for the 5 s beside its reason line (the director's checklist); ending it on the answer is a small change if wanted.
- REDUCE MOTION is read at the press.
- Tabs and list rows get a new outline only while pending (the spec otherwise has none).
- Seen in Play (`docs/DIRECTOR-HANDOFF.md` "Seen in Play", brief 49 close-up): the pending pulse works. Not seen: a real refused VISIT press and REDUCE MOTION's 5 s pulse end. LIGHTS' pulse once took 3.8 s, unexplained, under its 5 s cap.
