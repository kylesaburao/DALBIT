# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-10-30 evening, before the director's second compaction.

## Live state (2026-10-30 evening): read this first

- **Sessions:** director `k-bbq-roblox-5c2-bf` [c9b8f6] (cwd the 5c2 worktree; director docs committed in the main checkout /Users/kyle/Desktop/k-bbq-roblox). Builders **b1** [8c45f3], **b2** [3a19c0], **b3** [fdc998], **b4** [ebb58d]. Re-subscribe idle notices for all four on resume (SendMessage notify_when_idle).
- **Done and director-reviewed (ROADMAP):** 5s, 5c2, 5j, 5c3 (items 22–32), 5d (brief 13 items 1–19), 6a (brief 14 items 1–7), 5o (brief 15 items 1–18; reviewed through b3's release-check §0). Building 51566 / 5952460; parts 147,590 of the ~250k cap (Building 50,588, Context 27,088, District 69,914).
- **Published (the user, 2026-10-30)** from main 0c91c79 after b3's release check passed (lift fixes, sprint, STAFF label). Post-publish work started: b2 the Sky Garden ceiling art (brief 16, previews to the user first, DALBIT slot first); b1 5g offline (brief 17, DALBIT slot after b2); b4 logs the ECLIPSE cues for b3's cue maps; b4 also runs a subagent code review and optimisation of the NPC code and pathing (the user, 2026-10-30).
- **Second publish (the user, 2026-10-30 evening)** from main 6107d29: the ECLIPSE cue maps (the user's ear check passed), the stainless lift cars with LED displays and black-glass buttons, the staff panel with TELEPORT, the lift HUD on the left, the NPC fixes (waypoint chaining, walk gait, path caches) and the 1.3x NPC counts, and the Rojo directory mappings. Not yet in: the ceiling art (b2), 5g (b1), the Korean modern lift halls and VIP inlay (b3), the lift door bundle and cab-stall fix (b4), and 5q.
- **After the publish (5g, ROADMAP row and queue):**
  - **Priority 1, the Sky Garden ceiling art** (b2, brief 16): Jeong Seon's Geumgang jeondo medallion as a parts mosaic on the soffit at 760 over the garden; research done by five Sonnet agents; lighting answers in §1a; previews at 2-stud (≈3–5k parts) and 1-stud (≈12–20k) tiles, day and night, come to the user to choose before building.
  - **Ground polish** (b1, brief 17): rounds 1–2 answered (everything ≈+32k; house trees with maple accents; recessed shop strips; busy street life; G hall a busy concourse; the moon ring in the plaza pool; a pojangmacha market; slim lamps with seokdeung accents). b1 builds offline across parallel agents; its slot follows the ceiling art.
  - **ECLIPSE light lag** (b3 designs, b4 logs cues in TestPlace on eclipse-cues-data): the approved fix is per-track cue maps (or b3's look-ahead if muted analyzers report levels); the user checks the times by ear before merging.
  - Optional: b2's exit-sign questions; the pool basin finish; the landing doors' 0.1 joint.
- **Studio windows:** DALBIT placeId 104997607967276 ("MOONLIGHT"); TestPlace 135283198056591 (b4); TestPlace2 72231162201649 (b1, finished, may be closed). Always pick by placeId.
- **Rojo (the director's):** 34872 serves the main checkout to DALBIT, plus the 15 s auto fast-forward loop (`while true; do git fetch -q origin main && git merge -q --ff-only origin/main; sleep 15; done`); 34873 serves /Users/kyle/Desktop/k-bbq-roblox-5o/testplace2.project.json; 34874 serves /Users/kyle/Desktop/k-bbq-roblox-6a/testplace.project.json (both untracked copies pinned by servePlaceIds; regenerate from the worktree's default.project.json when mappings change). Never stop or repoint 34872 for a builder. Check them on resume and restart any that are down.
- **How the user works now:** saves only between Play runs (builders stop at an Edit save point and the director asks); lean gates and short estimates (memory lean-gates-and-estimates); builders delegate, Play tests always on Sonnet; questions route through the director, with the trivial ones decided by the director; the docs are restructured for progressive disclosure (docs/ops/).

## Where the rest is

- How to take the role, the loop and the rules: [`DIRECTOR.md`](DIRECTOR.md).
- Procedures by topic (Rojo, the place, reviews, compaction, pause): [`ops/README.md`](ops/README.md).
- Earlier live states, the 2026-10-29 pause, the phase-by-phase log and past
  reviews: [`DIRECTOR-HANDOFF-history.md`](DIRECTOR-HANDOFF-history.md).
