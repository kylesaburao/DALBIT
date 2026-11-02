# Show direction, scene selection and transition planning

## Separate operating state from artistic context

Operating state is `auto`, `baseline`, `manual_lease`, `hold`, `blackout`, `calibration` or `fault`. Artistic context is `normal`, `club`, `rave` or `event`; creative profile is `ambient`, `melodic`, `progressive`, `hypnotic`, `industrial`, `hardstyle`, `breakbeat` or `cinematic`. Reduced motion and reduced flash are **orthogonal local constraints**, not a global genre or operating state. Event expands eligible effect budgets; it does not bypass constraints.

A cue has four independent layers: formation/aim, intensity envelope, color role and atmosphere/impact scheduling. This composition avoids a new hardcoded animation for every combination. Holding a fan while pulsing is different from scanning while steadily lit; either can use the same target geometry.

## Musical feature-to-control mapping

Use normalized feature vector `f=(E, arousal, valence, tension, percussiveness, aggression, atmosphericity, timbralBrightness)` plus valid/confidence masks. The director derives controls `c=(fluidity,symmetry,spread,contrast,rhythmicEmphasis,complexity,density,anticipation,reserve)`. A linear or monotone piecewise mapping is initially easier to audit than a learned director. Example proposals:

`rhythmicEmphasis=clip(.6*percussiveness+.3*aggression+.1*E)`;
`fluidity=clip(.6*atmosphericity+.3*(1-aggression)+.1*(1-percussiveness))`;
`spread=baseSpread + releaseGain*(recentTension−currentTension)_+`.

These are tunable artistic rules, not scientific laws. Mood does not directly select an RGB value; venue palette constraints mediate color. Energy budgets and spectacle reserves are separate: an intense passage can remain visually restrained to preserve contrast.

## Scene utility and sequence objective

For phrase `k`, score scene `p` by feature fit, profile preference, motif continuity and uncertainty:

\[
U(p,k)= -\sum_d w_d c_d(f_{k,d}-\mu_{p,d})^2 + P(p,profile)+M(p,history)-R(p,history).
\]

Unavailable capabilities and infeasible transitions are hard exclusions. Optimize a phrase sequence:

\[
\max_{p_1\ldots p_K}\sum_k U(p_k,k)-\sum_{k>1}C(p_{k-1},p_k,k)
\]

subject to minimum dwell, repeat limits, rare-effect budgets, cooldowns and reserved peaks. A small dynamic program can include previous scene, consecutive repeat count and rare count; the reference implements exactly that subset. Longer cooldowns, multiple resource reserves and motifs expand the state; bound the horizon or use beam search, documenting approximation. Do not advertise a greedy per-phrase pick as globally optimal.

Use a deterministic tie-break or stored seeded variation. Do not let tiny noisy energy fluctuations switch the scene every frame. Choose at section/phrase boundaries, ordinarily dwelling 4–16 bars where musically appropriate, with shorter transitions for fills or sudden breaks. Meter-aware phrases override guessed bar counts.

## Composition roles

Each zone or super-zone designates primary performance, secondary accompaniment, ambient foundation and impact accents. Usually one primary family, optionally two when their geometry intentionally complements. The same family can play different roles in different zones. A stadium-wide impact may temporarily unify zones, followed by a return to independent accompaniment.

Follow shares phase/expansion. Counterpoint uses distinct periods or direction while retaining one musical anchor. Call-response alternates bounded spans. Reveal prepares one family while another dims. Isolation suppresses competitors. Escalation adds coherent zones/groups, not random individual fixtures. All relationships are declared, so local render degradation can preserve the dominant structure.

## Planning lookahead

Reserve a known peak before choosing preceding scenes. For each candidate transition, compute required time from current/boundary pose and fixture limits. The lookahead must cover the largest feasible transition plus fade/preparation margins, not a fixed one-beat gap. Haze preparation can start many seconds before mechanical dark travel. A single “lead” value cannot represent both.

If a peak is in `Δ` seconds and the required head move is longer, options are: choose a closer formation, begin the transition earlier, reduce participating heads, or reveal after the beat with an explicitly designed follow-on accent. Never teleport a visible head because the drop arrived.

## Transition catalogue

| Transition | Mathematical/control definition | Preconditions and fallback |
|---|---|---|
| Morph | `q(t)=blend(q_A,q_B,w(t))` in selected continuous joint branches; or a compiled target-space morph followed by IK. | Validate the whole path; incompatible topology uses crossfade. |
| Crossfade | Family envelopes `g_A=1−w`, `g_B=w`; linear light or perceptual exposure policy is explicit. | A final aggregate brightness/flash guard remains active. |
| Relay | Group `i` starts at `t0+iδ`, with `δ` in beats or seconds. | Total relay must fit cue span. |
| Dark travel | Fade out, run feasible trajectory, hold/reveal when aligned. | If dark gap insufficient, extend or reduce travel. |
| Collapse | Target radius/spread `r=r0(1−w)+r1w`, `r1<r0`. | Avoid near-fixture singularities and crowded focus points. |
| Expansion | Same as collapse with `r1>r0`. | Check range and visual-density budget. |
| Freeze | Decelerate into a pose with zero velocity; do not abruptly stop a moving evaluator. | General boundary-value trajectory required. |
| Acceleration | Change period through a smooth phase integral, `φ(t)=φ0+∫ω(s)ds`. | Never reset phase when the period changes. |
| Layer removal | Schedule masks by family/zone on explicit boundaries. | Ambient/egress gameplay requirements stay outside show blackout. |
| Blackout reveal | Cap selected show intensity at zero, preposition, release on exact event. | Does not alter unrelated game UI or required visibility. |

A transition is a first-class object with start/end, affected channels, boundary state, solver version, validated limits and interruption policy. Named presets can declare preferred entry/exit transitions without hardcoding where they occur in every song.

## Hold, override and release

`hold` has two variants: hold the resolved pose/intensity, or hold scene selection while time continues. They must be different commands. Manual blackout is a cap, not a scene that can be overwritten by a later additive burst. A staff lease expires or releases back to the *current* automatic plan, not the old cue from before the override. Re-entry may require a dark catch-up or crossfade.

For exclusive manual aim, capture pose/velocity and suppress automatic aim output while still evaluating the auto plan in the background locally. On release, compute a feasible transition from actual pose to current auto trajectory. This is synchronous runtime evaluation, not an offline task promise.

## Rarity and perceived contrast

Budget rare accents by event identity and musical importance. Examples: a maximum one `supernova` scene per four-minute synthetic demo, no adjacent large confetti bursts, and a minimum visual-rest interval before a finale. These are artistic policy examples, not fixed universal numbers. A later drop need not be brighter than an earlier one; it may shift the primary family, geometry or covered zones. The compiler emits a per-track effect ledger explaining why each rare effect was selected or withheld.
