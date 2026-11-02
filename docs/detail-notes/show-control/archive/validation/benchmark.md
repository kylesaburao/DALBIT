# Scoped reference benchmark

One scalar target/IK evaluation per logical fixture; no engine/rendering/network/particles.

**Not a Roblox, GPU, networking or device-capacity benchmark.** This is an execution measurement in the artifact-building environment, not a frame-rate prediction. Nine samples per size are too few for a useful tail-latency claim; the report therefore shows median and observed maximum, not a misleading P99.

| Logical fixtures | Median milliseconds | Observed maximum milliseconds |
|---|---|---|
| 12 | 0.064 | 0.298 |
| 256 | 1.808 | 1.951 |
| 1,024 | 9.563 | 13.142 |
| 4,096 | 27.391 | 41.385 |

Compilation should pre-resolve IK branches and trajectories; repeated brute evaluation is only a reference workload.

Raw samples and environment are in [benchmark.json](benchmark.json).
