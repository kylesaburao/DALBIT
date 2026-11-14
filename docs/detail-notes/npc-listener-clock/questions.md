# NPC animation on each client's clock: design questions

For the director to ask the user (ROADMAP "Queued": "NPC animation on each client's clock"; brief 61 items 220, 221
and 224). Nothing is built yet. Prepared 2026-11-14.

## How it works today and what changes

Every listener's music runs 0.2 s behind the DJ through one clock, `ListenerClock.now()`
(`studio/services/ReplicatedStorage/DalbitMix/ListenerClock.luau`), and the lights, lasers, rig, blasts, DJ gear
layer, DANCE HUD and the players' own dances already read it (`studio/club/client/ClubLightsRig.client.luau`,
`StadiumLasers.luau`, `DjGear.client.luau`, `DanceHud.client.luau:155`). The NPCs do not. The server picks every club
dancer's move and plays it on the body's Animator: `DanceCrowd.perform` (`studio/club/DanceCrowd.luau:353`) plays the
track, sets its speed with `AdjustSpeed` and its start with `TimePosition`, and `crowd:lock()` re-sets each playing
move's speed every 0.2 s (`Kit.ClubLife.Tick`) to hold it on the beat while hyped. The DJs' loops and drop moves run the
same way (`ClubLifeMusic.djStart`, lines 280-291 and 365-367; `ClubLifeDj.luau`), the stadium's crowd and DJs through
`VenueDance.luau` and `VenueStageSwaps.luau`, all on `NpcBody` (`studio/npc/NpcBody.luau`, shared by every NPC in the
game). Those tracks replicate to every client on server time, so no client can delay them alone (mb2's finding,
item 224): the NPC dancers and crowd moments move 0.2 s ahead of what a listener hears. Only the per-beat bounce
(`studio/club/client/DanceBounce.client.luau`) is client-side. The change (item 224): the server stops playing and
steering the dance tracks and publishes each dancer's dance, start stamp and speed; each client loads and plays those
tracks on its own `ListenerClock` and runs the beat lock itself.

## Already settled (not asked)

- The buffer is 0.2 s, one runtime Kit value, and 0 on the DJ's own client (item 220: "0.2 seconds (Rec)"), so a DJ
  sees the crowd on their own undelayed audio with no extra rule.
- The club dancers and the server-run effects follow the listener's audio (item 221: "Delay them too (Rec)").
- Clients play the tracks; the server publishes dance, start stamp and speed and steers no played track; ECLIPSE's
  and the stadium's dancers and DJs are both in scope, by the file list (item 224: "Rebuild NPC animation system").
- Until then the NPCs stay on server time (item 224: "Leave them as-is in the interim").
- The beat lock nudges speed and never jumps a track's position; the bounce is off with reduce motion on
  (DECISIONS 16-12).
- A dancer's lag behind the beat in a crowd moment is seeded from the track, the drop's time and the dancer's name
  (`ClubDance.lag`), so every client can work out the same lag with nothing extra sent.
- Players' own dances already run on the listener clock (`DanceHud.client.luau:155`).
- No new parts: this moves who plays existing animations, so the part count is unchanged.

## Questions

1. **How far does the rebuild reach?** The words were "rebuild NPC animation system", but only the club's dancing
   follows the music. The body code is shared by every NPC in the game (restaurant guests, staff, street walkers).
   - **Only the dancing moves to each player's computer (Recommended).** Dances, DJ loops, drop moves, crowd moments
     and pairs play on each player's clock; walking, standing and sitting stay on the server as now. This is
     everything that follows the beat, and the smallest job. Cost: a dancer's walk and its dance come from two
     places, so the hand-over from a walk into a dance has to be checked in Play.
   - **All of a club NPC's animation moves.** Walks, idles and sits of the club's dancers and DJs too, so one place
     plays every club body. Cost: a larger rebuild for motion that doesn't follow the music.
   - **Every NPC in the game moves.** One system for every body: least server and network load, the biggest job.
     Cost: touches the restaurant's guests and staff and the streets, none of which follow the music.

2. **What stays live on the server?** Bodies' positions (drifting between spots, shuffling back, turning to face a
   partner, the stadium DJs' walks between counter and green room) are moved by the server and reach players with
   no delay.
   - **Positions stay on server time (Recommended).** None of it is on the beat, and 0.2 s on a walk or a turn
     doesn't show. Cost: a pair turns to face each other 0.2 s before its move starts on a listener's screen.
   - **Delay beat-timed position changes too.** The server waits the buffer before starting a pair's turn or a
     DJ's walk that is timed to a track change. Cost: the DJ on the decks sees these 0.2 s late, and every such
     timer needs the extra wait.

3. **Glowstick throws and the hype DJ's shout on a drop.** On a peak, some dancers throw a glowstick: a real object
   the server launches as the throw animation's release point passes. A hype DJ's speech bubble pops as its drop
   move starts. With the animations on each player's clock, both would land 0.2 s before the drop a listener
   hears.
   - **The server holds both by the buffer (Recommended).** The throw and the shout wait 0.2 s, so they land on the
     drop listeners hear, matching the dancers. Cost: the DJ on the decks sees them 0.2 s late, as one person
     against the whole room.
   - **Leave them on server time.** Simplest. Cost: the stick leaves the hand 0.2 s before the throw animation
     reaches its release, and the shout comes before the drop, on every listener's screen.
   - **The stick's flight moves to each player's computer too.** Every player sees the throw on their own clock,
     the DJ included. Cost: the thrown stick is no longer one shared object (a player can't catch or bump the same
     stick another player sees), and a new client system to build.

4. **A player arriving mid-dance.** A player who joins, or walks close enough that a dancer streams in, meets a body
   already partway through a move.
   - **Join mid-move, on the beat (Recommended).** The body picks up the move at the point the start stamp gives, so
     it matches everyone else's view from the first frame. Cost: none beyond the stamp item 224 already sends; the
     body stands for the moment its animation takes to load the first time.
   - **Start fresh on the next beat.** The move begins from its top at the next beat. Cost: for one loop that
     dancer is out of step with the others near it; a moment or pair in progress shows wrong until it ends.
   - **Stand until the next move change.** The body idles until its next move (8 to 20 s at ECLIPSE). Cost: a
     player walking into the stadium sees a standing crowd that wakes up dancer by dancer.

5. **Reduce motion and the NPC dancers.** Today reduce motion only removes the per-beat bounce; the dances
   themselves are untouched. Playing them on each player's computer lets that player's setting reach them.
   - **Leave the dances as they are (Recommended).** Reduce motion stays about flashes, shaking and the bounce;
     crowd dancing is the room's life, not a hazard. Cost: none.
   - **Calmer moves under reduce motion.** That player sees the crowd at the track's own tempo, never double time,
     and no crowd moments. Cost: their view of the room differs from everyone else's, and another rule to test.
   - **The crowd sways in place under reduce motion.** One slow sway for every dancer. Cost: the club reads as
     empty of energy for that player.

6. **Crowd moments and pairs.** A drop's crowd moment and a pair dance need every player to see the same dancers do
   the same thing on the same beat. A good blend on a player DJ's decks also sets off a cheer.
   - **The server picks who joins and sends one record per moment or pair; each player's computer times it on the
     music it hears (Recommended).** Same dancers on every screen, each one's ripple behind the beat worked out
     identically everywhere. The good-blend cheer is stamped at the music time of the blend, so listeners see the
     crowd cheer as they hear it. Cost: one short record per moment, sent to every player.
   - **Each player's computer picks who joins, from a shared seed.** Nothing sent per moment. Cost: every computer
     must hold exactly the same view of who is free at that instant; a dancer streamed out or mid-walk on one
     computer makes the crowds differ between players.
   - **Cheers react at once.** As the first option, but a good blend's cheer plays the moment the server hears it.
     Cost: listeners see the crowd cheer 0.2 s before they hear the blend that earned it.

7. **The network and computer cost.** No parts are added. Today, while hyped, the server re-sets every dancer's
   speed every 0.2 s and each change goes to every player. After the change the server sends a dancer's record only
   when its move changes (every 8 to 20 s at ECLIPSE): about 9 records a second for the stadium's 120 dancers at
   Full, if the stadium changes moves as often (to be checked). Each player's computer then runs the beat lock for the dancers it has. The cost on a low-end phone is to be
   measured in Play.
   - **Every dancer a player has streamed in animates and locks to the beat (Recommended).** Full detail wherever a
     dancer is in view, ECLIPSE seen from outside included. Cost: the most client work, highest at the stadium at
     Full.
   - **Full detail near the player, plain playback farther off.** Dancers beyond a set distance keep their move but
     skip the beat lock and the bounce. Cost: a distant crowd can drift a fraction of a beat off; a player at the
     back of the stadium may notice.
   - **Only the player's own venue animates.** Dancers in any other venue stand still on that player's screen.
     Cost: ECLIPSE's crowd seen through glass from outside would look frozen.

8. **Switching over.** The server playback is the safe fallback until the client playback is seen working.
   - **Both venues at once behind a switch, the old path kept until a Play passes, then deleted (Recommended).** One
     rebuild, one Play with listener and DJ views compared, and a quick way back if it misbehaves. Cost: the two
     paths live side by side for a short while.
   - **ECLIPSE first, the stadium after.** Smaller first step. Cost: two rounds of Play and release, and the
     stadium's crowd stays 0.2 s early in between.
   - **Straight swap, no switch.** Least code. Cost: no way back short of reverting if the first Play shows a problem.

## The user's answers (2026-11-14, session b10)

1. **Reach:** "Every NPC in the game". One client-played animation system for every NPC body: club dancers and DJs,
   restaurant guests and staff, and street walkers.
2. **Positions:** "In general I want every player to see it timed correctly on their client". Beat-timed position
   changes (pair turns, DJ walks timed to a track change) are timed on each client's own ListenerClock, so a listener
   sees them on the music it hears and the DJ, whose buffer is 0, sees them undelayed. Positions not tied to the beat
   stay on server time.
3. **Glowstick throws and the hype DJ's shout:** "In general I want every player to see the correct timing on their
   client". Each client shows the throw and the shout on its own clock: the stick's flight and the speech bubble are
   played on each player's computer. Whether a thrown stick stays one shared object is left to the build; a client-only
   stick costs the shared catch and bump.
4. **Late join:** "Join mid-move, on the beat (Recommended)".
5. **Reduce motion:** "Leave the dances as they are (Recommended)".
6. **Crowd moments and pairs:** "Server picks, each client times it (Recommended)". The good-blend cheer is stamped at
   the blend's music time.
7. **Detail:** "Every streamed-in dancer, full detail (Recommended)". The low-end phone cost is measured in Play.
8. **Switch-over:** "All at once behind a switch (Recommended)". The old path is kept until a Play passes, then
   deleted.
