# Prompt 13: atmosphere prep (phase 5d, offline stage)

Written by the director session (`k-bbq-roblox-5c2-bf`) for b3. The user chose this work for b3 on 2026-10-30 (rec).

````text
This session prepares phase 5d of docs/ROADMAP.md (atmosphere: sound, time of day, weather) while other builders hold the place. The 5d scope is the ROADMAP's 5d row, in full: read it first. This stage is the interview, the design and offline code. The place work comes after 5c3.

Read first, in full: docs/HANDOFF.md, docs/BUILDER.md (the "Process rules" section at the top overrides the rest), the ROADMAP 5d row, docs/lighting-sound-notes.md (the 5b sound build), studio/Workspace.README.lua (§9 lighting, the sound sections), the sound code in studio/build (zoned sound, the club muffle, the music-driven strips) and studio/club (6e's runtime scripts, which read the music).

## 1. Who holds what
- b1 holds the place for 5c2; then b2 holds it for 5j and 5c3. You make no place writes, no Play mode and no captures. Read-only Studio calls only when the holder confirms it is between writes: ask b1 [8c45f3] (or b2 [3a19c0] once it holds) directly.
- Work in your own worktree, `git worktree add ../k-bbq-roblox-5d -b 5d origin/main`. Commit and push only on `5d`. Rojo is the director's and always serves main: never start, stop or repoint it, and don't merge into main until you hold the place.
- Don't edit render_plan.py, Kit.Palette, Kit.Finish or Lighting values. Changes to the frozen Lighting (the time-of-day cycle) are proposals for the user, through the director.

## 2. Work
1. **The three bugs the user found**, diagnosed from the code (and read-only Studio reads when allowed): the club music heard in the "outdoor hallway" (the user's correction, 2026-10-30: "outdoor hallway" means the main BBQ floor's exterior section open to the outside, the open-air wind portal and terrace, on the floor above the club); ECLIPSE's silent south-west corner; the music muting when the camera is placed against the floor. For each: the cause with file and line, the proposed fix, and how it will be tested once you hold the place.
2. **The sound design**: zone playlists (3–5 library tracks each, server-timed so every player hears the same moment, built so a later player DJ can skip and pick in the hall and ECLIPSE), grill sizzle, crowd walla, door and object sounds, material footsteps, kitchen bustle, the city at the portal, ECLIPSE's bass felt in HWA and UMBRA, UMBRA's fire and record crackle. Survey the Roblox audio library candidates by asset id where you can.
3. **Time of day and weather**: a slow dusk-to-night cycle (golden hour → blue hour → night over about 30–45 minutes, then a short skip back), server-shared with a staff override; the city's lights coming on through dusk; interior lights, exposure, ambient and haze following the time; clouds below the junction and occasional rain on the glass. Propose the Lighting keyframes as values.
4. Write the code you can offline on `5d` (new runtime scripts mapped by Rojo like 6e's, values in Kit), with `luau-analyze` clean.

## 3. Questions
Send the director the design decisions as numbered questions (options, a recommendation, the reasoning), blocking items first, in rounds of up to four. Don't ask about part locks or performance (the process rules).

## 4. Report
Notes in docs/detail-notes/5d/ on your branch. Report to the director: the bug diagnoses, the design proposals, the code written, and the branch hash.
````
