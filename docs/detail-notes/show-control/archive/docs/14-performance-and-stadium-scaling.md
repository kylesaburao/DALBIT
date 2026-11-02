# Performance architecture and stadium-scale deployment

![Scaling](../diagrams/07-stadium-scaling.svg)

## Scale along several axes

Track logical devices N, laser subrays R, pixel samples P, atmosphere zones Z, active particles A, visible render bundles V and simultaneously relevant scenes C. “Number of lights” alone is not a useful capacity metric. A logical head can be represented by emissive geometry without a shadow-casting light. A pixel panel can have thousands of logical cells sampled by one renderer. A projector can have many logical rays but only a coherent subset rendered.

The synthetic stadium manifest contains 4,096 devices: 2,048 moving heads, 64 projectors, 512 strobes, 128 haze emitters, 64 jets, 1,024 pixel panels and 256 fixed lights. Laser ray counts vary; pixel panels have 64 cells each. **This is a schema and algorithm scale fixture, not evidence that all devices can render at full quality at 60 FPS in Roblox.**

## Complexity budget

| Work | Expected complexity | Frequency |
|---|---|---|
| Manifest validation / ID index | O(N+R+P) for explicit samples | Import/load |
| Spatial sorting / index build | O(N log N) typical | Manifest change |
| Global all-pairs matrix | O(N²) memory | Avoid at stadium scale |
| Bounded cluster assignment | O(Σ n_cluster² m_cluster) | Bind/major formation change |
| Beat/cue random lookup | O(log B), O(log C) | Seek; cursors during playback |
| Shared pattern evaluation | O(active field count) | Evaluation tick |
| Per-visible fixture sample | O(V) | Quality-dependent rate |
| Pixel field proxy | O(rendered samples), not logical P | Render evaluation |
| Atmosphere dense reference | O(Z³) | Small offline/reference graphs only |
| Atmosphere production | Sparse/factorized graph solve | Fixed low rate / checkpoints |
| Occlusion raycasts | O(budgeted queries) | Independent lower rate |
| Network control | O(accepted changes+snapshots) | Not proportional to FPS×N |

Cache shared sin/cos and curve samples where mathematically valid; don't trade clarity for micro-optimization before profiling. Store hot numeric arrays in structure-of-arrays style where useful. Preallocate transient output buffers. Avoid per-frame hierarchy scans, allocation of Instances, table rebuilding or parsing of JSON.

## Multi-rate evaluation

A starting policy: transport resolution per frame; shared continuous fields 30–60 Hz; nearby pose presentation every render frame; distant pose update 5–15 Hz with interpolation; quality allocation 2–5 Hz; background density 5–10 Hz or analytic sampling; endpoint raycasts within a separate fixed budget. These are design starting points to profile, not measured settings.

Important impacts and intensity envelopes evaluate at the actual presentation timestamp even if geometry updates more slowly. A low-rate controller must not miss a narrow pulse entirely. Compute event-aware envelopes or integrate pulse exposure into the presentation interval when appropriate. Lowering update rate should not change the apparent musical tempo.

## Culling and representation

Frustum cull fixtures, but retain beams whose segment/bounds intersect the view even if their source is outside it. A source-only visibility test can wrongly hide a stadium beam crossing the camera. Evaluate approximate beam bounding volumes and zone relevance. Cache results with invalidation for large camera/target changes.

Quality levels: full mesh/shaft/selected real light, simplified shaft with no shadow, distant emissive/proxy field, or disabled secondary output. Use whole coherent groups where possible. Do not stream out or downgrade musical state. The renderer registry can contain unavailable handles without altering the logical manifest.

Shadow cost, transparency overdraw, bloom and particles often dominate before mathematical sinusoids do. Benchmark the full rendered scene, not just head-angle calculations. Roblox recommends profiling and moving nonessential visual effects to clients [S12](22-sources-and-evidence.md#s12). Streaming dynamically loads/unloads Workspace content, requiring scripts to tolerate missing instances [S13](22-sources-and-evidence.md#s13).

## Initial quality policies

The supplied low/balanced/high JSON files are **illustrative budget examples**, not platform limits. Each specifies true-light count, shadowed-light count, rendered beam segments, particle rate, raycasts/s and pose writes/s. Do not enable the high policy by device name alone; use profiling and runtime pressure signals. Quality shifts use hysteresis, minimum dwell and coherent fades.

A server does not need to simulate every head's cosmetic pan. For gameplay collision or physical interactions, retain server-authored mounts/geometry as needed, with the cosmetic mechanism decoupled. A giant club can keep architectural structures on the server while representing most effects client-side.

## Performance acceptance process

Define target devices and scenes before claiming capacity. Record CPU frame-time percentiles, GPU time where available, draw/transparent workload, memory, Lua allocation/GC, network bandwidth, active lights/shadows, beam segments, particle live count and timing error. Test a worst-case camera position inside the beams, not only a flattering distant view.

Proposed acceptance: on each agreed target device, the show stays inside an explicitly assigned CPU/GPU/memory budget while audio/visual sync remains within the chosen tolerance and semantic scene identity matches. Those budgets are project inputs. A “16.7 ms total frame” target for 60 FPS leaves only a fraction for this subsystem; it is not a 16.7 ms show budget.

## Runtime pressure and failure behavior

If budget is exceeded, lower shadow/real-light count, reduce secondary beams/particles, merge distant pixel fields and reduce distant pose rates. Preserve primary rhythm and group phase. If an adapter cannot keep up, enter a coherent low-intensity scene instead of accumulating stale work. Hard-cap queue size; discard obsolete cosmetic updates rather than replaying them late.

The bundled Python timing experiment measures reference math only on the present container. It is useful for identifying algorithmic scaling, not predicting Roblox framerate or GPU limits. See `validation/` for its scope and results.
