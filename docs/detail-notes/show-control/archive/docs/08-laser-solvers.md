# Variable projector arrays and laser choreography

## Logical model

A laser fixture is a projector with `ray_count=K`, a mount transform, angular domain, per-ray intensity/color support and a rendering capability. K may be zero, one or any budgeted count; different projectors may have different K. The system does not assume two mirrored seven-ray units. Subchannel coordinate is `u_k=k/(K−1)` for K>1 and `u=.5` for K=1. Projector coordinate `v_j` comes from venue topology, not enumeration of currently loaded models.

A virtual laser ray is a straight line from a single emitter toward a direction or target. A tunnel is a bundle of rays arranged on a cone/target ring; it is not a physically curved beam or a guaranteed solid tunnel with a few emitters. Arbitrary projections/gobos or scan-traced artwork require additional renderer capabilities and are optional extensions.

## Angular field

Let normalized spread coordinate `x=2u−1`, beat phase `ψ=2π(b−b0)/P`, and base pan/tilt `(p0,t0)`. Each pattern returns `(p,t,I,colorRole)`. Direction follows the same optical convention as moving heads. Angular spread, intensity mask and color are independent fields. Clamp only normalized artistic parameters; a forbidden ray direction is disabled/replaced, not silently redirected into a different formation.

| Pattern | Field construction | Main parameters |
|---|---|---|
| Fan | `p=p0+A x`, `t=t0`; opening modulates A. | spread, opening curve, ray density |
| Cross / scissors | Opposed projector banks use `p=p0+sign(v)A sinψ+B x`. | bank sign, spread, period |
| Alternate | Geometry held; group intensity on when `floor(b/step) mod G=group`. | group count, gate width |
| Scan | `p=p0+A sin(ψ+φ_group)+B x`. | scan amplitude/phase, supporting static group |
| Stabs / rhythmic gate | Fixed or slow geometry, pulses on selected onset/beat events. | event mask, attack/decay, cluster cap |
| Chase | Moving active window around ray/group coordinate. | path order, width, period, wrap |
| Curtain | Nearly parallel or coplanar rays with slow common translation. | small spread, planar tilt, drift |
| Counter-sweep | Projector groups use opposite temporal signs. | direction groups, relative period |
| Tunnel | Target ring `P=c+r(cosα e1+sinα e2)`, ray=`normalize(P−L_j)`. | radius, ring plane, α phase, range |
| Lattice | Two or more planes/fans with deliberately different slopes/phases. | crossing angle, angular spacing |
| Pendulum | Common eased/sinusoidal sweep, long period. | amplitude, period, reversal softness |
| Wavefront | `p=p0+B x+A sin(ψ−κx−φ_projector)`. | spatial wavelength, propagation speed |
| Heartbeat | Two finite pulses at offsets 0 and δ, then a longer rest. | doublet spacing, width, group-safe schedule |
| Progressive stack | Visible when `u≤progress(b)`, with softened edge. | growth curve, start/end density |
| Collapse/bloom | `A=A_start+(A_end−A_start)s(progress)`. | width endpoints, reveal phase |
| Negative space | Sparse mask of stable spatial representatives; remaining rays dark. | count cap, center/edge preference |
| Call-response | One projector/zone window active, another answers later. | phrase windows, response delay |
| Frozen geometry | Pose evaluated at an anchor time; only I/color evolve. | frozen anchor, pulse role |
| Fragmented chase | Keyed permutation of small groups, quantized to allowed events. | seed, rhythm mask, sparsity |

A “triangular” motion waveform has velocity jumps at reversals. Use rounded corners or sinusoidal easing when the renderer represents a physical mechanism. A virtual shader-only scan may allow different motion semantics, but still needs visual comfort constraints.

## Independent projector roles

Relationships include identical, mirrored, inverted, counterphase and independent. Mirroring reflects world geometry about a declared plane; it is not always `yaw=-yaw`, because mounts may be rotated. One projector can hold a curtain while others answer kicks. Roles scale to many projectors by zone/bank phase, with a cap on simultaneous dominant formations.

A global active share is applied to stable coherent bundles. For a 64-projector stadium, using all rays at 40% each is not necessarily acceptable. Apply both per-projector and aggregate beam-count/coverage budgets. Select representative groups spatially so degradation retains a curtain or fan instead of random holes.

## Endpoints and occlusion

Ray `r(s)=L+s d`, `0≤s≤Rmax`. End at the nearest permitted scene hit or maximum length. The reference provides slab-based ray/AABB intersection. An engine adapter uses the game's raycasting with filters for fixture geometry, characters and intended occluders. A projector inside an occluder needs a deliberate origin/exit policy. Cached endpoints can update less often than intensity, with invalidation on direction change or moving occluders.

For virtual composition, angular halfspaces or forbidden focus volumes can restrict aim. These are art/gameplay constraints, not evidence that the system is suitable for physical audience laser exposure. A sweep between allowed endpoints may cross a forbidden volume; validate the trajectory, not just endpoints.

## Appearance versus illumination

Roblox Beam is a visible segment/curve renderer with width, transparency and other appearance controls [S08](22-sources-and-evidence.md#s08). A visible shaft and a real light that illuminates surfaces are different components. Use straight beams for laser realism unless the chosen preset deliberately calls for a stylized effect. Haze-derived opacity is an artistic mapping. Do not assume a ParticleEmitter physically scatters a Beam or that a bright beam lights surrounding geometry.

A simple beam appearance proxy is `alpha=clip(gain×I×(1−exp(−κρL)),0,alpha_max)`. Distance thinning, bloom and exposure modify perception, so the same configured gain is not a calibrated luminance. Limit screen coverage and saturated red flashes through the final compositor and capture tests.
