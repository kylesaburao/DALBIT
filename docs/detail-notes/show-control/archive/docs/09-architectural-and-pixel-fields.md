# Halo, pixel, screen and architectural lighting

## Generalize rings into sampled fields

A halo is a 1D closed path of emitters. An LED fascia is an open path or cylinder. A wall is a 2D surface. A stadium facade is a graph of panels. Treat all as domains sampled by a scalar/color field `F(coordinate,time)`; do not create a separate planner for each physical strip.

A panel fixture may contain many cells, and its renderer can draw a texture/mesh field instead of one light Instance per pixel. The semantic output is the field, not an engine-object count. The manifest retains logical coordinates even when a lower-quality renderer merges cells.

For a ring `u∈[0,1)`, circular distance is `d_c(u,v)=min(|u−v| mod1,1−(|u−v| mod1))`. A smooth lobe is `G=exp(−d_c(u,φ)²/(2σ²))`. Two rings can use separate radius coordinates and opposite phases. A surface wave uses `sin(2π(k_u u+k_v v−b/P))`; graph ripple uses distance from a source.

## Existing and expanded vocabulary

| Pattern | Field recipe |
|---|---|
| Chase | Moving narrow lobe or rectangular window with softened edges. |
| Counter | Sum/max of counter-rotating lobes with bounded combined brightness. |
| Spiral | Ring index/height shifts phase continuously, `φ=b/P+κr`. |
| Comet | Bright head and asymmetric exponential trail along path. |
| Ripple | Radial/graph-distance wave envelope centered on an event. |
| Scanner | Ping-pong phase with smooth reversal. |
| Barfill | Monotone threshold along open path, edge softened over one or more cells. |
| Halves/quarters | Region masks, optionally rotating only on musical boundaries. |
| Alternate | Even/odd logical banks, not current visible child indices. |
| Rings | Entire ring envelopes with inter-ring delay or hierarchy. |
| Sparkle | Sparse keyed cell-time impulses; no frame-random flicker. |
| Strobe | Whole/partial mask with centrally budgeted pulse times. |
| Lunar drift | One broad low-contrast lobe over a long period. |
| Counter-rotation | Ring-dependent sign of phase, shared section anchor. |
| Breathing halo | Uniform envelope `I0+A(1−cosψ)/2`. |
| Radial ripple | Corona/inner/outer domains sample a single expanding radius. |
| Clockwork | Quantized phase steps followed by short controlled interpolation. |
| Broken orbit | Moving lobe multiplied by a static or slowly evolving gap mask. |
| Phase lock | Phase derives from the primary formation, e.g. fan angle or orbit phase. |
| Falling embers | Spatially staggered decay impulses or analytic particles if supported. |
| Concentric impact | Event envelope across all rings with inward/outward delays. |
| Eclipse | Low ambient plus one small illuminated region; deliberate negative space. |
| Aurora | Sum of broad slowly drifting lobes, normalized to preserve brightness cap. |
| Hold/release | Freeze phase at anchor, resume with continuity correction. |

## Color handling

A palette is a venue constraint with named roles: base, accent A/B, impact white and ambient. ECLIPSE's approved colors belong in its adapter/profile, not portable core defaults. Another game can define a different palette. Mood modifies role balance, contrast and movement; it cannot escape a locked palette without a permitted profile change.

For interpolating RGB colors, decode display-referred sRGB to linear light, blend, then encode for the target adapter. Alternatively use a documented perceptual space with gamut mapping; it is a distinct policy, not interchangeable with linear-light mixing. For scalar intensity, `I_out=I_max g^γ` is an optional artistic response curve, with γ calibrated per renderer. Never call it physical luminance without measurement.

## Role hierarchy and exposure

Architectural lights usually support spatial orientation and mood while primary beams/lasers carry attention. Let ambient fields evolve over phrases, not every percussion transient. VIP floor/booth/facade accents may use slower subdivisions, or a call-response window. Required gameplay visibility, navigation UI and accessibility overlays are outside the show's blackout authority.

LED wall content can expose semantic parameters to an independently owned renderer: energy, palette roles, scene, beat phase and impact envelope. Video textures and authored media must be versioned; arbitrary user-supplied shader/code expressions are not allowed. A future media module can synchronize clip time to the same transport, including pauses and seeks.

## Stadium mapping

Use the same low-resolution logical field for distant panels, then sample more densely nearby. A phase-preserving proxy can reduce 64 cells to 8 without changing the whole ring's direction or tempo. Avoid recalculating u from the subset that survived culling. Graph or panel-coordinate aliases need an authored orientation so adjacent panels do not rotate/mirror textures inconsistently.
