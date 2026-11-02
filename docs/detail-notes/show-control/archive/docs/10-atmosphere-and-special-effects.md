# Atmosphere, jets, confetti and virtual sparks

## Separate persistent field from transient plume

Haze is persistent concentration/visibility state. Fog blasts and CO₂-like jets are transient emitters. Confetti and spark fountains are particle families. None should be represented by a single “energy→particle rate” rule. Haze may rise during a quiet breakdown specifically to reveal sparse beams; a loud section may use less haze for contrast and performance.

Roblox ParticleEmitter emission rate affects future particles, while emitted particles have lifetimes and appearance properties [S09](22-sources-and-evidence.md#s09). The portable model therefore distinguishes source rate from visible residual state. Global atmosphere rendering is adapter/world-level policy; a reusable local venue must not overwrite a whole game's Lighting/Atmosphere to create one room's fog.

## Single-zone density

An art-directed concentration satisfies

\[
\dot\rho=s(t)-\lambda\rho.
\]

For constant source over interval Δ:

\[
\rho(t+\Delta)=\rho(t)e^{-\lambda\Delta}+\frac{s}{\lambda}(1-e^{-\lambda\Delta}),
\]

and `rho+source×Δ` when λ=0. This analytic update composes exactly across intervals and supports seeking. To reach desired density `rho*` after Δ, solve

\[
s=\lambda\frac{\rho^* - \rho_0e^{-\lambda\Delta}}{1-e^{-\lambda\Delta}},
\]

then clamp to `[0,sourceCap]` and recompute the achievable density. A negative solution means desired clearing requires time/greater loss, not negative fog emission. `preparation_source` implements this bounded feed-forward calculation.

## Interconnected zones

Let concentration vector ρ, volumes V, losses λ and symmetric nonnegative conductance `g_ij`. Exchange mass, not raw density:

\[
V_i\dot\rho_i=V_i s_i-V_i\lambda_i\rho_i+\sum_jg_{ij}(\rho_j-\rho_i).
\]

With no sources/losses, total mass `Σ V_i ρ_i` is conserved. A backward-Euler update solves `(I−ΔA)ρ_next=ρ+Δs`. For this nonnegative mixing system the M-matrix structure supports nonnegative results; the dense reference is intended only for small zone graphs. Use sparse factorization/cached operators for larger graphs. Backward Euler is stable but numerically diffusive and first-order accurate; it is not an exact fluid simulation.

A real-time PDE with advection/diffusion is optional and unnecessary for the first release. If introduced, state units, grid, CFL/implicit scheme, boundary conditions and checkpoints. Do not choose a voxel simulation merely because the venue is large.

## Spatial density field and rendering

Use a low-order field `rho(x,t)=Σ_z w_z(x)rho_z(t)+Σ_l patch_l(x,t)`, with nonnegative partition-of-unity weights where zones overlap. Drifting patches use stateless analytic noise/trajectories or checkpointed state. Avoid doubling density where two zone volumes overlap unintentionally.

Beer–Lambert transmittance is `T=exp(−∫κ rho ds)`. `1−T` is a useful *artistic* visibility proxy, not full camera-dependent scattering. Real appearance includes view direction, light phase function, shadows and multiple scattering; the proposal deliberately uses cheaper approximations. Map density to emitter rate, patch opacity and beam visibility through calibrated adapter curves. Do not independently raise all three without an aggregate contrast/overdraw budget.

## Atmospheric presets

| Preset | Parameters and dynamics |
|---|---|
| Clear | Low target rho, source off/low; residual decays naturally. |
| Veil | Moderate stable target rho, uniform field, low drift. |
| Velvet | Broad low-frequency patches, low contrast, long response time. |
| Billow | Higher patch drift/amplitude without necessarily increasing average rho. |
| Silhouette | Spatial weights favor back/side zones behind focal performers. |
| Moon mist | Low-level local mist, palette-approved tint, low source. |
| Pressure | Feed-forward preparation for target density at a known future reveal. |
| Pulse clouds | Sparse event-driven plumes; independent of baseline haze. |
| Impact plume | Selected jet/plume burst at an eligible impact, with cooldown. |
| Residual | Stop extra sources; leave density/particles to decay. |
| Fade out | Smooth source reduction and deliberate return to baseline. |

Expose density multiplier, pit/zone bias, diffusion/falloff width, drift speed, mist share, accent strength, burst strength and transition seconds. Validate each against the renderer's tested range. A multiplier is relative to a venue calibration, not a universal particles-per-second setting. Smooth emission, not arbitrary deletion of active particles.

## Event scheduling and particle mathematics

An event identifies family, emitter/group IDs, start time, duration, intensity, seed, lifetime, replay/late policy, quality cost and cooldown key. Each nozzle can be independently scheduled for left-right, mirrored, radial or converging sequences. A group burst remains one coherent event even if quality mode reduces particle count.

For gravity/acceleration a and linear drag k:

\[
v(t)=a/k+(v_0-a/k)e^{-kt},\quad
p(t)=p_0+(a/k)t+(v_0-a/k)(1-e^{-kt})/k.
\]

For k=0 use `p=p0+v0t+.5at²`. These analytic trajectories support age-based reconstruction of illustrative jets/confetti/sparks. Engine-native particles may not reproduce identical seeds/poses; semantic timing, not pixel identity, is the guarantee. Only reconstruct particles younger than their finite lifetime and within a bounded budget; never replay an unlimited old burst log.

Confetti may add angular spin `θ=θ0+ωt` and a bounded flutter field. Virtual spark fountains use emissive particles and ballistic trajectories with appearance decay. These are game effects only; there is no interface to real combustion or stage hardware. Per-nozzle count, velocity distribution, source duration and lifespan are bounded configuration, not instructions for physical effects.

## Scarcity, pause and interruption

Use per-family, per-zone and per-song budgets. Jets can have short visual cooldowns; confetti and large fountains use longer rarity intervals. The operator can arm a peak but cannot exceed hard rendering/accessibility limits. A seek skips transient bursts by default. A blackout caps light/shaft visibility while residual haze may remain; turning every particle off instantaneously is a separate emergency local visual-suppression setting.

Pause behavior must be explicit: a theatrical freeze can stop analytic particles; natural residual mode can let them decay in a separate visual clock. Choose one per event/preset. The default reference is song-time evaluation; a production adapter documents any engine-particle discrepancy.
