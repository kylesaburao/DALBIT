# Synthetic, inspectable examples

Every venue is synthetic. `venue-club.json` is a generic small rig, not an export of exact ECLIPSE geometry. The stadium example is a scale fixture, not a measured performance claim. `venue-odd-seven.json` contains seven moving heads and one seven-ray projector, therefore eight device records. `venue-irregular.json` deliberately perturbs geometry. The empty venue remains valid and should produce a no-op or baseline rather than a crash.

`track-synthetic.json` is a 160-second, 120-BPM demonstration. Its energy, fluidity and tension are invented curves; valence is explicitly unknown. The show score includes a brief Supernova followed by Bloom, not a continuous maximum-intensity scene. Preset durations are default authoring preferences; cue durations are explicit score decisions and must still satisfy compiler policies.

`bound-plan-draft.json` demonstrates the output contract only. Its hashes are explanatory placeholders, and motion feasibility is not claimed. `transport.json` and quality profiles are illustrative messages/limits. `presets.json` contains the 16 scene definitions described in [the catalogue](../docs/12-presets-and-configuration.md). `hash-golden-vectors.json` is actual deterministic output from the Python reference and can serve as a cross-language oracle.
