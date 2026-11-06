#!/usr/bin/env python3
"""Profile original VenueTrack.compile once in an immutable git scratch snapshot.

python3 docs/detail-notes/45-precomputed-shows/tools/profile_prepare.py --output /private/tmp/moonlight-profile-45
Use --prepare-only to inspect the instrumented snapshot before the single measured run.
No planning outputs, Studio, served checkouts, or generated oracle artifacts are mutated.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import io
import json
from pathlib import Path
import re
import subprocess
import tarfile
import time

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[3]
ORIGINAL = "f3c5a13d32e2599be2252ca4166aa0ba8d689989"
VIRTUAL = "studio/club/tests/ProfilePrepare.luau"
PREFIX = "PROFILE "
# Function wrappers are deliberately coarse. No aiming, evaluation, PathRate sample, or per-frame calls are wrapped.
EXPORTS = {
    "VenueTrack": ["compile", "compileRoom", "forcedRoom"],
    "Show/ShowCore": ["new"],
    "Show/ShowCompile": ["compile", "forced"],
    "Show/Transitions": ["compile"],
    "Show/RoomShow": ["compile"],
    "Show/RoomEvents": ["compile"],
    "Show/HeadOnsets": ["fromCompiled"],
    "Show/FlashGuard": ["compile"],
    "Show/Semantic": ["build"],
    "Show/Atmosphere": ["compile"],
    "Show/ScenePlan": ["compile"],
    "Show/Energy": ["build"],
}
LOCALS = {"Show/ShowCompile": ["fixturePlans", "specScenes", "cuePlans"], "Show/RoomShow": ["compileParts"], "VenueTrack": ["headsConfig"]}


def git(*args: str) -> bytes:
    return subprocess.check_output(["git", *args], cwd=REPO)


def inject(path: Path, module: str) -> None:
    source = path.read_text()
    require = './ProfilePrepare' if module.startswith('Show/') else './Show/ProfilePrepare'
    source = source.replace('--!strict\n', '--!strict\nlocal ProfilePrepare = require(' + json.dumps(require) + ')\n', 1)
    name = module.split('/')[-1]
    for function in LOCALS.get(module, []):
        needle = 'local function ' + function + '('
        assert source.count(needle) == 1, (module, function, 'local declaration missing')
        renamed = '_profileOriginal' + function[0].upper() + function[1:]
        source = source.replace(needle, 'local function ' + renamed + '(', 1)
        start = source.index('local function ' + renamed + '(')
        boundary = re.search(r'\n(?:local function |function ' + re.escape(name) + r'\.)', source[start + 1:])
        assert boundary is not None, (module, function, 'next boundary missing')
        offset = start + 1 + boundary.start()
        source = source[:offset] + '\nlocal ' + function + ' = ProfilePrepare.wrap(' + json.dumps(module + '.' + function) + ', ' + renamed + ')\n' + source[offset:]
    wrappers = ''.join(name + '.' + f + ' = ProfilePrepare.wrap(' + json.dumps(module + '.' + f) + ', ' + name + '.' + f + ')\n' for f in EXPORTS.get(module, []))
    end = 'return table.freeze(' + name + ')'
    if end not in source:
        end = 'return ' + name
    assert source.count(end) == 1, (module, 'final return missing')
    source = source.replace(end, wrappers + end)
    path.write_text(source)


def prepare(output: Path) -> tuple[Path, dict]:
    snapshot = output / 'original'
    snapshot.mkdir(parents=True, exist_ok=False)
    archive = git('archive', ORIGINAL, 'studio')
    with tarfile.open(fileobj=io.BytesIO(archive)) as tar:
        assert all(not m.name.startswith('/') and '..' not in Path(m.name).parts for m in tar.getmembers())
        tar.extractall(snapshot)
    # Resolve source symlinks just as luau_bundle.mirror does; Luau CLI cannot require through them.
    for path in sorted((snapshot / 'studio').rglob('*')):
        if path.is_symlink():
            text = path.read_bytes()
            path.unlink()
            path.write_bytes(text)
    before = {str(p.relative_to(snapshot)): hashlib.sha256(p.read_bytes()).hexdigest() for p in (snapshot / 'studio').rglob('*.luau')}
    for module in sorted(set(EXPORTS) | set(LOCALS)):
        inject(snapshot / 'studio/club/client' / (module + '.luau'), module)
    for path in sorted((snapshot / 'studio/club/client/Show').glob('*Family.luau')):
        name = path.stem
        source = path.read_text().replace('--!strict\n', '--!strict\nlocal ProfilePrepare = require("./ProfilePrepare")\n', 1)
        end = 'return ' + name
        assert source.count(end) == 1, name
        source = source.replace(end, 'return ProfilePrepare.family(' + json.dumps(name) + ', ' + name + ')')
        path.write_text(source)
    (snapshot / 'studio/club/client/Show/ProfilePrepare.luau').write_text((TOOLS / 'profile_prepare_meter.luau').read_text())
    spec = importlib.util.spec_from_file_location('profile_kit_source', REPO / 'studio/gates/kit_source.py')
    kit_source = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(kit_source)
    def long(value: str) -> str:
        eq = ''
        while ']' + eq + ']' in value:
            eq += '='
        return '[' + eq + '[\n' + value + ']' + eq + ']'
    driver = (TOOLS / 'profile_prepare.luau').read_text()
    sources = [kit_source.kit_chunk(str(REPO), ORIGINAL), (snapshot / 'studio/npc/tests/kit.luau').read_text()]
    bundle = 'return (function(...) ' + driver + '\nend)(\n' + ',\n'.join(map(long, sources)) + '\n)\n'
    runner = snapshot / VIRTUAL
    runner.write_text(bundle)
    metadata = {'sourceCommit': ORIGINAL, 'sourceFilesBeforeInstrumentation': before, 'instrumentedExports': EXPORTS, 'instrumentedLocals': LOCALS,
                'familyWrappers': ['prepare', 'prepared.compile'], 'timing': 'os.clock elapsed seconds; nested exclusive = inclusive - immediate child inclusive',
                'scope': 'Original normal VenueTrack.compile once/key; no forcedRoom or evaluateForced requests; baseline source dark; normal actual caps via VenueBeams',
                'snapshot': str(snapshot), 'numericSourcesChangedFromPreExperiment': git('diff', '--name-only', ORIGINAL, 'b61ef84d', '--', 'studio').decode().splitlines()}
    (output / 'profile-inputs.json').write_text(json.dumps(metadata, indent=2, sort_keys=True) + '\n')
    return runner, metadata


def report(output: Path, records: list[dict], wall: float) -> None:
    setup = next(r for r in records if r['kind'] == 'setup')
    tracks = [r for r in records if r['kind'] == 'track']
    assert len(tracks) == 34 and len({r['key'] for r in tracks}) == 34, 'incomplete or repeated track profile'
    totals = {}
    for track in tracks:
        stages = track['stages']
        root = stages['VenueTrack.compile']['inclusive']
        exclusive_sum = sum(s['exclusive'] for s in stages.values())
        assert abs(root - exclusive_sum) < 1e-6, 'exclusive stage accounting differs from root'
        for label, stat in stages.items():
            total = totals.setdefault(label, {'count': 0, 'inclusive': 0, 'exclusive': 0})
            for key in total:
                total[key] += stat[key]
    result = {'sourceCommit': ORIGINAL, 'scope': 'original unbaked normal34 Hanmadang, no forced request', 'setup': setup, 'tracks': tracks,
              'totals': totals, 'processWallSeconds': wall, 'sumTrackElapsedSeconds': sum(t['elapsed'] for t in tracks)}
    (output / 'profile-results.json').write_text(json.dumps(result, indent=2, sort_keys=True) + '\n')
    lines = ['# Original Hanmadang preparation profile', '', 'Source: `' + ORIGINAL + '`; exact original34 repertoire and168-head manifest; normal actual-cap policy; no forced request.',
             'All `studio/` files at f3 and pre-experiment b61 are identical (see input manifest). Offline elapsed os.clock seconds; not a live startup or OS CPU measurement.',
             f"Cold require+Kit: {setup['coldRequireAndKitSeconds']:.6f}s; venue construction: {setup['venueSetupSeconds']:.6f}s; track elapsed sum: {result['sumTrackElapsedSeconds']:.6f}s.", '', '| Stage | Calls | Exclusive seconds | Inclusive seconds |', '|---|---:|---:|---:|']
    for label, stat in sorted(totals.items(), key=lambda item: -item[1]['exclusive']):
        lines.append(f"| {label} | {stat['count']} | {stat['exclusive']:.6f} | {stat['inclusive']:.6f} |")
    first = next(t for t in tracks if t['key'] == 'StadiumBigRoomHouseD')
    lines += ['', 'Requested first song: `StadiumBigRoomHouseD`, elapsed ' + str(first['elapsed']) + ' seconds.', '', '| Stage | Calls | Exclusive seconds | Inclusive seconds |', '|---|---:|---:|---:|']
    for label, stat in sorted(first['stages'].items(), key=lambda item: -item[1]['exclusive']):
        lines.append(f"| {label} | {stat['count']} | {stat['exclusive']:.6f} | {stat['inclusive']:.6f} |")
    lines += ['', 'Exclusive accounting: every wrapper adds its inclusive elapsed to its immediate parent child accumulator. Sum of all exclusive stages matches each root interval within1e-6s; root exclusive is the measured remainder.',
              'Wrappers instrument coarse construction calls only. Source formulas/seeds/sampling/caps are unchanged. Uninstrumented cold-loading cost and Python process wall time are reported separately; results include small wrapper/clock/pack overhead.',
              'Original f3 sources and inputs are pinned in profile-inputs.json, unmodified hashes included. Full30.7MB saved oracle was neither read nor modified.']
    (output / 'profile-report.md').write_text('\n'.join(lines) + '\n')
    print('DONE original34 profile results=' + str(output / 'profile-results.json'), flush=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--prepare-only', action='store_true')
    parser.add_argument('--run-prepared', action='store_true')
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    if args.run_prepared:
        runner = args.output / 'original' / VIRTUAL
    else:
        runner, _ = prepare(args.output)
    if args.prepare_only:
        print('READY ' + str(runner), flush=True)
        return
    assert not (args.output / 'profile-results.json').exists(), 'this34-track profile has already completed'
    records = []
    started = time.monotonic()
    with (args.output / 'profile.log').open('x') as log:
        process = subprocess.Popen(['luau', str(runner)], cwd=args.output / 'original', text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        assert process.stdout is not None
        for line in process.stdout:
            log.write(line)
            log.flush()
            print(line, end='', flush=True)
            if line.startswith(PREFIX):
                records.append(json.loads(line[len(PREFIX):]))
        if process.wait():
            raise SystemExit('Original profile failed; inspect concrete error before any retry')
    report(args.output, records, time.monotonic() - started)

if __name__ == '__main__':
    main()
