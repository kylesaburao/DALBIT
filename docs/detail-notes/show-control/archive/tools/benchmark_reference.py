#!/usr/bin/env python3
"""Scoped CPU math timing only. These results do NOT predict Roblox frame rate."""
from __future__ import annotations
import json
import math
from pathlib import Path
import platform
import statistics
import sys
import time
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'reference'))
from psc.geometry import inverse_aim
from psc.clock import keyed_u32


def evaluate(count: int, song_time: float) -> float:
    checksum = 0.0
    for index in range(count):
        phase = 2 * math.pi * index / count
        angle = song_time * 0.2 + phase
        direction = (10 * math.cos(angle), -12.0, 8 * math.sin(angle))
        pose = inverse_aim(direction, (0.0, -0.6), (-1.5 * math.pi, 1.5 * math.pi), (-math.pi / 2, math.pi / 2))
        if pose is None:
            raise RuntimeError('Unexpected unreachable benchmark target')
        checksum += pose[0] + pose[1]
    return checksum


def main() -> None:
    rows = []
    for count in (12, 256, 1024, 4096):
        evaluate(count, 7.0)  # warmup
        times = []
        checksum = 0.0
        for repeat in range(9):
            before = time.perf_counter()
            checksum += evaluate(count, 8.0 + repeat / 60)
            times.append((time.perf_counter() - before) * 1000)
        rows.append({'fixtures': count, 'repeats': len(times), 'median_ms': statistics.median(times),
                     'sample_max_ms': max(times), 'raw_ms': times, 'checksum': checksum})
    result = {
        'benchmark': 'Python target trig + normalization + nearest equivalent local inverse-aim enumeration',
        'scope': 'One scalar target/IK evaluation per logical fixture; no engine/rendering/network/particles',
        'not_a_game_performance_claim': True,
        'environment': {'python': sys.version, 'platform': platform.platform(), 'processor': platform.processor()},
        'clock': 'time.perf_counter', 'results': rows,
        'interpretation': 'Compilation should pre-resolve IK branches and trajectories; repeated brute evaluation is only a reference workload.',
    }
    target = ROOT / 'validation' / 'benchmark.json'
    target.write_text(json.dumps(result, indent=2) + '\n')
    text = ['# Scoped reference benchmark', '', result['scope'] + '.', '',
            '**Not a Roblox, GPU, networking or device-capacity benchmark.** This is an execution measurement in the artifact-building environment, not a frame-rate prediction. Nine samples per size are too few for a useful tail-latency claim; the report therefore shows median and observed maximum, not a misleading P99.', '',
            '| Logical fixtures | Median milliseconds | Observed maximum milliseconds |', '|---|---|---|']
    text += [f"| {r['fixtures']:,} | {r['median_ms']:.3f} | {r['sample_max_ms']:.3f} |" for r in rows]
    text += ['', result['interpretation'], '', 'Raw samples and environment are in [benchmark.json](benchmark.json).']
    (ROOT / 'validation' / 'benchmark.md').write_text('\n'.join(text) + '\n')
    print('\n'.join(text))

if __name__ == '__main__':
    main()
