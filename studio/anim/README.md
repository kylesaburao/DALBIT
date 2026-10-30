# ECLIPSE animations

The 13 keyframed animations for the club (phase 6e): 8 dances shared by the club's NPCs and
the player's dance picker, and Hina's DJ set. Each file in `out/` is one `KeyframeSequence`
for an R15 rig, named after the file. All are Priority **Action**, so the character's idle
and walk animations play underneath.

| File | Kind | Loop | Length | What it is |
| --- | --- | --- | --- | --- |
| `Bounce.rbxmx` | dance, easy | yes | 1.0 s | knee dips with rocking shoulders, arms bobbing bent |
| `TwoStep.rbxmx` | dance, easy | yes | 2.0 s | step right and close, step left and close, dipping as each foot lands |
| `ArmSway.rbxmx` | dance, easy | yes | 2.0 s | hips and chest sway side to side, arms floating in front at chest height |
| `FistPump.rbxmx` | dance, energetic | yes | 1.0 s | right fist punches up twice, body drops on each hit |
| `Shuffle.rbxmx` | dance, energetic | yes | 1.0 s | running-man shuffle in place, arms pumping |
| `Jump.rbxmx` | dance, energetic | yes | 1.0 s | crouch, jump with arms thrown up, land soft |
| `Spin.rbxmx` | dance, showy | yes | 2.0 s | full turn with arms out, dip, ta-da with arms up |
| `HandsUpWave.rbxmx` | dance, showy | yes | 2.0 s | both arms up, whole body sweeping left and right |
| `DjDecks.rbxmx` | Hina loop | yes | 1.0 s | hands on the decks, head nod, jog wheel and fader nudges |
| `DjHeadphone.rbxmx` | Hina loop | yes | 2.0 s | right hand presses the headphone cup to her ear, left hand on the deck |
| `DjHandsUp.rbxmx` | Hina loop | yes | 2.0 s | both hands up in a V, two bounces, back to the decks |
| `DjPoint.rbxmx` | Hina reaction | no | 1.5 s | points at the crowd, pulses twice, back to the decks |
| `DjWave.rbxmx` | Hina reaction | no | 2.0 s | waves to the crowd three times, back to the decks |

Every loop ends exactly where it starts. Hina's reactions start and end in her decks pose,
so they blend in and out of her loops. Dancers stay on their spot: the body's sideways and
forward offset returns to its start each loop. Jump lifts the body a stud and brings it
back down; the character's HumanoidRootPart itself does not move.

## Source

`build_anims.py` holds all the pose data and writes `out/`. Never edit the `.rbxmx` files by
hand; change the data and run:

    python3 studio/anim/build_anims.py

It prints one line per animation and exits non-zero if a check fails. The checks: keyframe
times on 60 fps frames, last keyframe equal to the first, no joint past its natural range
(elbows and knees only bend one way), forearms and hands kept clear of the torso and head
along the whole path between keyframes, knees never crossing, feet on their targets and
never below the floor, no body rise except in Jump, no drift over a loop, and Hina's hand on
the headphone cup. The rig model behind the checks and the leg IK is Roblox's default block
R15; avatars with other proportions play the same joint angles, so their planted feet may
slide by a few hundredths of a stud on the deepest dips.

To check the files parse, build them with Rojo (writes nothing into the repo):

    rojo build studio/anim/rojo-check.project.json -o /tmp/dalbit-anims.rbxm

## Uploading (the user)

Roblox only plays an animation in DALBIT if the place's owner owns it, so publish each one
from the account or group that owns DALBIT. For each of the 13 files:

1. In Studio, add an R15 rig if the place has none to animate with: **Avatar > Rig Builder >
   R15**, any block rig.
2. Open the **Animation Editor** (Avatar tab; the import guide says Plugins tab) with that
   rig selected, and save any placeholder animation once. That creates the saves folder:
   **AnimSaves** under the rig, or **ServerStorage > RBX_ANIMSAVES > <rig name>** in current
   Studio. Use whichever one appeared.
3. In the Explorer, right-click that saves folder and choose **Insert from File**, then pick
   the `.rbxmx` file from `studio/anim/out/`. It appears as a KeyframeSequence named after
   the file. (The guide names `.rbxm` files; if the dialog will not take `.rbxmx`, build all
   13 into one `.rbxm` with the Rojo command above, insert that once, and drag each
   KeyframeSequence into the saves folder.)
4. In the Animation Editor, click **⋯ > Load** and pick that name. It should play on the
   rig.
5. Click **⋯ > Publish to Roblox**. Give it the same name. If DALBIT is group-owned, pick
   the group in the **Creator** field. Click **Submit**.
6. When the upload finishes, copy the animation's asset id from the Toolbox (your
   animations).

Send the 13 ids, each with its name, to the integrator. They go into `Kit.ClubLife` as the
animation entries; the club publishes each as the attribute `Anim_<Name>`.

Steps 3 and 4 follow Roblox's "Export and Import Animations" guide; step 5 follows the
Animation Editor guide (`⋯ > Publish to Roblox`, the Creator field for group games):

- https://create.roblox.com/docs/en-us/education/build-it-play-it-island-of-move/sharing-animations
- https://create.roblox.com/docs/animation/editor
