# Sources, evidence and attribution

External material was checked on 2026-11-02. These sources support specific API/algorithm statements, not a claim that the proposed complete system already exists. Equations, architecture, presets, schemas and reference examples are proposed design unless explicitly identified as a standard algorithm. No external paper/model/engine is bundled or required to read this archive.

<a id="s01"></a>
## S01 — Roblox AudioAnalyzer

Official API: https://create.roblox.com/docs/reference/engine/classes/AudioAnalyzer

Supports discussion of live RMS/peak/spectrum measurement and its configuration. It does not provide the proposed semantic mood/structure pipeline by itself.

<a id="s02"></a>
## S02 — Roblox AudioPlayer and audio mixer

Official APIs: https://create.roblox.com/docs/reference/engine/classes/AudioPlayer and https://create.roblox.com/docs/reference/engine/classes/SoundService

Supports audio readiness/playback and documented waveform/scheduled-action interfaces. Exact target-engine behavior must be tested; audio mixer time is not assumed identical to a shared server timestamp. Source integration uses documented current APIs, not invented method names from earlier discussion.

<a id="s03"></a>
## S03 — librosa beat tracking

Pinned documentation reference: https://librosa.org/doc/0.11.0/generated/librosa.beat.beat_track.html

Supports beat-tracking availability and dynamic-programming approach. This documentation version is a stable reference, not a claim that it is the newest release or that it solves meter/phrase interpretation automatically.

<a id="s04"></a>
## S04 — librosa recurrence matrices

https://librosa.org/doc/0.11.0/generated/librosa.segment.recurrence_matrix.html

Supports recurrence/self-similarity features used in structural analysis. The proposed semantic section and drop interpretation remains a separate design/model task.

<a id="s05"></a>
## S05 — Essentia model catalogue

https://essentia.upf.edu/models.html

Supports availability of mood and arousal/valence model families and model-specific output conventions. Models may have distinct licenses and calibration requirements; no model weights are distributed here. Model choice, exact weights and preprocessing remain deployment decisions.

<a id="s06"></a>
## S06 — Roblox shared server clock

https://create.roblox.com/docs/reference/engine/classes/Workspace

Documents GetServerTimeNow as a client's approximation of server time, useful for synchronization. It is not a guarantee of sample-perfect audible synchronization or identical raster output.

<a id="s07"></a>
## S07 — Linear assignment

https://docs.scipy.org/doc/scipy/reference/generated/scipy.optimize.linear_sum_assignment.html

Documents rectangular linear sum assignment and the distinction between that objective and more complex coupled costs. SciPy's implementation is a modified Jonker–Volgenant method; the archive's small standard-library implementation uses a Hungarian-style potential/augmenting-path algorithm. They are not claimed to be identical code or implementation.

<a id="s08"></a>
## S08 — Roblox Beam

https://create.roblox.com/docs/reference/engine/classes/Beam

Supports visible shaft/segment appearance controls. The proposed renderer's photometric behavior, haze interaction and performance still require calibration; a visible Beam is not automatically an environmental light.

<a id="s09"></a>
## S09 — Roblox particles and atmosphere

https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter

https://create.roblox.com/docs/reference/engine/classes/Atmosphere

Supports particle emission/lifetime and appearance distinction. The local density graph and analytical particle formulas in this artifact are proposed approximations, not an assertion that Roblox exposes a fluid simulator or deterministic native particle playback.

<a id="s10"></a>
## S10 — W3C flash guidance

https://www.w3.org/WAI/WCAG22/Understanding/three-flashes-or-below-threshold.html

Supports aggregate flash/area/luminance/color considerations and the warning that a per-fixture rate cap is not a complete assessment. This plan does not claim formal game accessibility certification or medical safety.

<a id="s11"></a>
## S11 — Roblox client/server security

https://create.roblox.com/docs/scripting/security/client-server-boundary

Supports server-side validation of client-originated operations. The specific lease/command protocol is proposed architecture.

<a id="s12"></a>
## S12 — Roblox performance and profiling

https://create.roblox.com/docs/performance-optimization/improve

https://create.roblox.com/docs/performance-optimization/microprofiler/use-microprofiler

Supports profiling and appropriate client-side visual work. No device capacity or stadium frame-rate result is inferred from these pages.

<a id="s13"></a>
## S13 — Roblox instance streaming

https://create.roblox.com/docs/workspace/streaming

Supports handling runtime content availability. Stable logical fixture identity and manifest separation are proposed solutions to that integration concern.

## Repository evidence

See [source excerpts](../evidence/source-excerpts.md) and [source index](../evidence/source-index.json). These contain exact paths/lines and SHA-256 identities for targeted source observations. The original `CLAUDE.md` directs readers toward `docs/HANDOFF.md`, the architecture map, strict APIs, single ownership and unchanged quality gates. The design preserves those boundaries without copying the whole project.

## Research boundaries

No external diagrams or images were copied. Diagram sources are original Graphviz files. No MP3 was analyzed for this deliverable; the music example is explicitly synthetic. No production mood classifier, full-audio ingestion toolchain or Roblox Studio integration was run. Source URLs are included for inspection, but all core proposal content, synthetic fixtures, diagrams and reference solvers are available locally.
