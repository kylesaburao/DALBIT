# Offline musical analysis and uncertainty

![Audio pipeline](../diagrams/03-audio-analysis.svg)

## Source and reproducibility

Use an authorized source file matching the exact game asset edit. Decode once to PCM; pin decoder version, sample rate, channel policy, encoder-delay handling, model weights and preprocessing. Hash source bytes and normalized PCM separately. Raw MP3 encoding delay, leading silence and different edits are reasons to verify alignment, not a universal fixed offset. Do not assume platform playback gives unrestricted access to original PCM.

Roblox's AudioAnalyzer exposes live RMS/peak/spectrum measurements [S01](22-sources-and-evidence.md#s01). AudioPlayer also documents waveform analysis and mixer-time scheduled actions [S02](22-sources-and-evidence.md#s02). A waveform summary is not a full spectral or harmonic signal and does not replace an authorized full-audio analysis input. Use the existing in-game feature logger as a limited fallback when only runtime audio is available.

## Low-level descriptors

For PCM `x[n]`, window `w[n]`, FFT size `N`, hop `H`:

\[
X[m,k]=\sum_{n=0}^{N-1} x[n+mH]w[n]e^{-j2\pi kn/N}.
\]

A Hann window reduces boundary discontinuity. Candidate starting values are a 2,048-sample FFT and 256/512 hop at 44.1 kHz; lower frequencies may need longer windows. Store timestamp convention explicitly: start or center. A centered 2,048-sample frame spans about 46.4 ms at 44.1 kHz; treating its center as its start introduces about 23.2 ms of bias.

\[
R_m=\sqrt{N^{-1}\sum_n x[n+mH]^2},\quad
P_{m,b}=\sum_{k:f_k\in b}|X[m,k]|^2,
\]
\[
C_m=\frac{\sum_k f_k|X[m,k]|}{\epsilon+\sum_k|X[m,k]|},\quad
F_m=\sum_k\max(0,\log(1+|X[m,k]|)-\log(1+|X[m-1,k]|))^2.
\]

`R` is RMS, `P` is band power, `C` is spectral centroid, `F` is one positive log-spectral-flux definition. Scale and window normalization must be consistent across a corpus. A band example is 20–150 Hz, 150–2,000 Hz, 2,000 Hz–Nyquist, but bass cutoff is a configuration, not a kick classifier. Sustained sub-bass can have high power without drum onsets.

Compute short/medium/long envelopes, crest factor, spectral rolloff/flatness, onset activity, tonal/chroma features and harmonic/percussive estimates. Preserve stereo features when useful while maintaining a deliberate mono analysis channel; naïve averaging can cancel anti-phase content. LUFS is not interchangeable with RMS; use a standards-compliant loudness implementation if claiming LUFS. The bundled RMS reference does not implement LUFS.

## Energy

Retain absolute calibrated loudness and within-track relative energy. Robust relative normalization is

\[
\hat f(t)=\operatorname{clip}\left(\frac{f(t)-Q_{0.1}}{Q_{0.9}-Q_{0.1}+\epsilon},0,1\right).
\]

Only estimate percentiles over valid nonsilent material. A constant or nearly silent input must not become “full energy.” A proposed composite is `E=gate(L_abs)×sigmoid(wᵀf+b)` or a bounded weighted sum of loudness, bass activity, onset density and spectral occupation. Weights are artistic/calibration choices, not objective truth. Preserve `energy_absolute`, `energy_relative` and confidence separately so a quiet ambient track is not forced into a stadium finale merely because it reaches its own maximum.

Use asymmetric attack/release smoothing `y←x+(y−x)e^(−Δt/τ)` with shorter attack than release for intensity. Offline smoothing can be zero phase, but avoid smearing a drop backward into an accidental early reveal. Mood smoothing should stop or weaken at genuine section boundaries. Transients remain separate event data.

## Beat, meter and phrase

Beat estimation can combine onset autocorrelation/tempogram candidates with dynamic programming [S03](22-sources-and-evidence.md#s03). A simplified score over beat sequence `t_i` is `Σ O(t_i)−λΣ(log((t_i−t_{i−1})/T))²`. This is a conceptual model, not a substitute for validating tempo changes. Learn or annotate downbeats separately; grouping every four detected beats does not prove a 4/4 bar. Store meter segments, pickup beats, variable tempo, confidence and hand corrections.

Find phrases using structural boundaries and repetition, not a universal “16 beats.” For uncertain rubato music, use free-time envelopes and slow trajectories rather than precise flashes on guessed beats. Genre may guide priors, not overrule evidence.

## Structure and event interpretation

Beat-synchronous vectors `z_i` can combine chroma, timbre and activity. A self-similarity kernel `S_ij=exp(−||z_i−z_j||²/σ²)` reveals repetitions. Novelty can convolve a checkerboard kernel near the diagonal; changes in instrumentation, harmony and activity reinforce boundaries. Recurrence matrices are available in librosa [S04](22-sources-and-evidence.md#s04). For long tracks avoid a huge frame-level dense `T²` matrix: aggregate per beat and use sparse nearest-neighbor recurrence or bounded windows.

A structural boundary is not automatically a drop. A drop candidate may combine preceding low-frequency withdrawal, rising onset density/brightness, short silence, new bass onset and section novelty. Distinguish `build`, `breakdown`, `drop`, `impact`, `fill`, `outro` and `unknown`; a learned model or hand annotation may assign semantics. Tension can remain high in a quiet passage and release when energy rises. Do not equate tension with volume or define it as `1−energy`.

## Mood and musical character

Use a fixed pretrained music model for valence/arousal and optional mood labels; Essentia provides relevant model families [S05](22-sources-and-evidence.md#s05). Treat aggression, atmosphericity and softness as separate derived or learned channels. Model-specific output ranges need explicit conversion, e.g. `(v−5)/4` for a documented 1–9 valence scale, not an assumed sigmoid.

Evaluate 3–10 second overlapping windows as a starting point, then pool/smooth within sections. Shorter windows gain localization at the cost of context; longer windows can blur transitions. Confidence should reflect calibration, disagreement, out-of-domain behavior, feature validity and annotation quality. High classifier probability is not proof that people will experience a passage similarly. Lyrics, irony and cultural context may defeat audio-only interpretation.

Use `f_used=c×f_predicted+(1−c)×f_neutral` for optional creative controls, with thresholding for strong scene changes. Neutral fallback must not imply a false emotional label. Confidence and correction provenance travel with the data. Model licenses and training/data limitations need review before distribution; no weights are bundled here.

Source separation is optional: drum/bass/vocal/other stems can improve role assignment, but artifacts and model cost must be measured. A stem transient is not guaranteed a correctly identified kick. Full-band onsets are a valid first release.

## Playback calibration

Find offset by normalized cross-correlation of comparable onset/energy envelopes. If `observed[i+lag]≈reference[i]`, positive `lag` means the playback timeline's feature occurs later. Record the convention. With several landmarks fit `t_game=a×t_analysis+b`; residuals expose edit mismatch or clock drift. A bounded piecewise monotone warp can represent known edits; never use a loose warp to conceal the wrong song.

The reference `correlation_offset` returns sample lag and correlation, not an automatic acceptance decision. Validate several landmarks across the track. Proposed initial timing target: median cue residual ≤20 ms and 95th percentile ≤40 ms for curated percussive tracks, subject to actual engine measurements. These are project acceptance targets, not achieved results or universal perceptual limits.

## Publishing and manual corrections

Store corrections as overlays: beat inserted/deleted, section relabeled, event retimed, mood confidence reduced. Never mutate generated files manually without provenance. Validation rejects non-monotone beat times, overlapping incompatible section spans, out-of-duration events, mismatched source hashes and invalid numeric ranges. Publish an analysis quality report. A live/no-lookahead mode uses fewer effect classes and cannot promise anticipation or reliable rare climaxes.
