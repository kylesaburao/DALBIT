# Networking, transport and session authority

## Do not stream fixture frames

The server owns permission, transport anchors, plan identity, context and scoped control leases. Clients own cosmetic evaluation and rendering. Publish compact immutable plans ahead of playback or distribute bounded plan revisions. Ordinary runtime network cost is driven by snapshots/commands, not fixture count times framerate.

For comparison, 4,096 fixtures × 30 updates/s × 24 payload bytes is about **2.95 MB/s per receiving client**, before message/protocol overhead, if individual poses/intensities are sent. A design that needs that stream for cosmetic effects is the wrong default. Compact anchor/lease messages scale much more favorably; plan distribution still has a real cold-load cost.

## Messages

| Message | Authority | Semantics |
|---|---|---|
| BundleOffer | Server | IDs, hashes, schema/compiler versions, byte size and preload deadline. |
| BundleReady | Client | Readiness report only, not authority to start a different show. |
| SessionSnapshot | Server | Epoch, revision, anchors, track/plan/manifest, context and active leases. |
| ControlRequest | Authorized client | Requested operation with command ID and expected revision. |
| ControlAccepted/Rejected | Server | Effective boundary/revision or a stable reason code. |
| SessionDelta | Server | Sequenced change to transport/policy/lease. |
| ResyncRequest | Client | Last known revision/hash; bounded rate. |
| HealthReport | Client | Aggregated timing/quality counters; not trusted for permissions. |

Reliable control channels carry accepted commands and snapshots. High-rate cosmetic telemetry can be lossy or sampled. Do not use unreliable messages as the only record of a blackout or seek. Transport is a state machine, not an unordered list of RemoteEvents that each client interprets differently.

## Snapshot races and ordering

Subscribe first, buffer deltas, request a snapshot, verify its revision, apply only newer buffered revisions in order, then enter live evaluation. Duplicate command/event messages are idempotent. Missing revisions trigger resnapshot rather than guessing. Use stable command IDs for retries. A retransmitted `arm_climax` cannot consume two rarity tokens.

A snapshot is atomic in meaning: its anchor, paused flag, plan hash and epoch must agree. Several independently replicated attributes can temporarily represent mixed revisions. An adapter may carry a versioned serialized snapshot or a commit revision that is accepted only when all fields are present and consistent.

## Timeline operations

Start preloads content and schedules a future authoritative anchor. Pause publishes the exact held song time. Resume reanchors that time to a future/current server timestamp. Seek increments epoch and marks discontinuity. Playback-rate change preserves position and publishes a new segment. Loop increments epoch at wrap. Track end either enters an outro/baseline or switches to an already preloaded next plan.

A reconnect or late join never starts the song from zero merely because an audio asset finished loading late. It joins the current transport subject to readiness and explicit fallback. If audio cannot load, suppress confusing beat-critical effects or show a calm baseline; do not pretend a silent client hears the intended show.

## Audio versus visual agreement

Network-synchronized start is not sample-perfect audible synchronization across all devices. Device buffers, load delays and resampling need measured correction. Use mixer scheduling where available and a transport-to-mixer mapping, then track residual error. Keep the musical timeline invariant and adjust the local clock/representation, not the analysis data. Test with prerecorded calibration events and camera/audio capture when available.

## Multiple servers and stadium instances

A normal game server is the session authority for its players. Cross-server synchronized concerts need an additional authenticated event schedule, show/track version agreement and robust wall-clock mapping. That is an optional coordinator, not required for a reusable local stadium package. Do not make every client depend on an external service every frame. A server can operate with cached plans during coordinator outages under a defined policy.

## Dynamic topology and edits

Publish a complete new manifest/plan revision, not individual fixture moves that arrive in arbitrary order. The change has an effective boundary and transition. Until ready, clients retain the prior revision or a safe baseline. Local streaming is never broadcast as a topology edit. A destroyed game object can be marked unavailable by the host adapter, but role reallocation happens at a deliberate boundary rather than an unbounded cascade.

## Security

Validate the type, size, finite range, allowed operation, venue scope, ownership, expected revision and rate of every control request on the server. Limit uploaded bundles, decompression size, recursion, number of fixtures/events and allowed generator names. Plans cannot contain source code. Client-provided timestamps cannot authorize backdated events or bypass cooldowns. Roblox's server-boundary guidance emphasizes server validation of client requests [S11](22-sources-and-evidence.md#s11).

Audit high-impact commands with actor, reason, accepted payload, revision and result. Local accessibility is not a command permission and should remain available without staff approval. An attacker modifying their own cosmetic renderer must not affect server gameplay, other players' settings or authoritative show state.
