#!/usr/bin/env python3
"""Emit/check the measured scene-numerics contract; no cue/window/room tables are shipped.

Production: python3 docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py
Required validation: add --check; --first is a staging scope, never publish acceptance.
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parent))
import generate as export

TOOLS = Path(__file__).resolve().parent
REPO = export.REPO
RUNNER = TOOLS / "extract_numerics.luau"
OUTPUT = REPO / "studio/club/client/PreparedNumerics"
MANIFEST = TOOLS / "numerics_manifest.json"
FORMAT_VERSION = 1


def dependency_state():
    dependencies, _ = export.dependency_state()
    for path in [Path(__file__).resolve(), RUNNER]:
        dependencies[str(path.relative_to(REPO))] = export.digest(path.read_bytes())
    digest = export.digest(json.dumps(dependencies, sort_keys=True, separators=(",", ":")).encode())
    return dependencies, digest


def validate(coverage, tracks, first):
    expected = {export.FIRST} if first else {(venue['venueId'], key) for venue in coverage for key in venue['keys']}
    actual = {(track['venueId'], track['trackKey']) for track in tracks}
    if actual != expected:
        raise ValueError('missing/extra shipped numerical keys: ' + str(sorted(expected-actual)))
    venues = {venue['venueId']: venue for venue in coverage}
    for track in tracks:
        venue = venues[track['venueId']]
        required = venue['tracks'][track['trackKey']]
        if track['scenes'] != required['scenes']:
            raise ValueError('missing/extra numerical scene-stage data: ' + track['trackKey'])
        for field in ('duration', 'analysisRevision'):
            if track[field] != required[field]:
                raise ValueError('stale numerical track input: ' + track['trackKey'] + '/' + field)
        for field in ('kind', 'schemaVersion', 'inputVersion'):
            if track[field] != venue[field]:
                raise ValueError('incompatible numerical data version: ' + field)


def write_package(coverage, prepared, first):
    tracks = [{**{key: record['data'][key] for key in ('kind','venueId','trackKey','duration','analysisRevision','schemaVersion','inputVersion')},
               'scenes': sorted(record['data']['scenes'])} for record in prepared]
    validate(coverage, tracks, first)
    dependencies, source_digest = dependency_state()
    modules = {'Freeze.luau': export.format_luau(export.FREEZE_SOURCE, 'NumericsFreeze')}
    names = {}
    sharing = export.ShowSharing()
    saved = [{**record, 'data': {**record['data'], 'scenes': {scene: sharing.intern('FamilyScene', 'FamilyDataTypes', 'SceneData', value) for scene,value in record['data']['scenes'].items()}}} for record in prepared]
    for record in saved:
        data = record['data']
        name = export.module_name(data['venueId'], data['trackKey'])
        names[(data['venueId'],data['trackKey'])] = name
        source = export.HEADER + 'local Types = require("../PreparedSceneData")\nlocal Family = require("../Show/FamilyDataTypes")\nlocal deepFreeze = require("./Freeze")\n'
        entries = []
        for index, (scene, value) in enumerate(sorted(data['scenes'].items()), 1):
            local = 'scene' + str(index)
            source += 'local ' + local + ': Family.SceneData = ' + export.literal(value) + '\n'
            entries.append('[' + export.literal(scene) + ']=' + local)
        source += 'local scenes: {[string]: Family.SceneData} = {' + ','.join(entries) + '}\n'
        source += 'local data: Types.TrackNumerics = {' + ','.join('[' + export.literal(key) + ']=' + export.literal(value) for key,value in sorted(data.items()) if key != 'scenes') + ',scenes=scenes}\nreturn deepFreeze(data)\n'
        modules[name+'.luau'] = export.format_luau(source, 'Numerics'+name)
    for entry in sharing.shared_entries():
        shared = export.HEADER + 'local Family = require("../Show/FamilyDataTypes")\nlocal deepFreeze = require("./Freeze")\n'
        shared += 'local data: Family.SceneData = ' + export.literal(entry.value) + '\nreturn deepFreeze(data)\n'
        modules[entry.name+'.luau'] = export.format_luau(shared, 'Numerics'+entry.name)
    source = export.HEADER + 'local Types = require("../PreparedSceneData")\nlocal deepFreeze = require("./Freeze")\ntype Loader = () -> Types.TrackNumerics\nlocal LOADERS: {[string]: {[string]: Loader}} = {\n'
    for venue in sorted({pair[0] for pair in names}):
        source += '[' + export.literal(venue) + ']={\n'
        for (owner,key),name in sorted(names.items()):
            if owner == venue:
                source += '[' + export.literal(key) + ']=function():Types.TrackNumerics return require("./' + name + '") end,\n'
        source += '},\n'
    source += '}\ndeepFreeze(LOADERS)\nlocal Index = {}\nIndex.SourceDigest = ' + export.literal(source_digest) + '\nIndex.Kind=Types.Kind\nIndex.SchemaVersion=Types.SchemaVersion\nIndex.InputVersion=Types.InputVersion\n'
    source += 'function Index.supported(venueId:string,trackKey:string):boolean\nlocal venue=LOADERS[venueId]\nreturn venue~=nil and venue[trackKey]~=nil\nend\n'
    source += 'function Index.get(venueId:string,trackKey:string):Types.TrackNumerics?\nlocal venue=LOADERS[venueId]\nlocal load=if venue~=nil then venue[trackKey] else nil\nreturn if load~=nil then load() else nil\nend\nreturn table.freeze(Index)\n'
    modules['Index.luau'] = export.format_luau(source, 'NumericsIndex')
    OUTPUT.mkdir(parents=True,exist_ok=True)
    for name,content in modules.items():
        (OUTPUT/name).write_bytes(content)
    metadata = {'formatVersion':FORMAT_VERSION,'scope':'first' if first else 'all','sourceDigest':source_digest,
                'dependencies':dependencies,'coverage':coverage,'tracks':tracks,
                'transportBytes':sum(record.get('transportBytes',0) for record in prepared),
                'sharedModuleCount':sum(name.startswith('Shared') for name in modules),
                'sharedBytes':sum(len(content) for name,content in modules.items() if name.startswith('Shared')),
                'modules':{name:{'bytes':len(content),'sha256':export.digest(content)} for name,content in sorted(modules.items())}}
    MANIFEST.write_text(json.dumps(metadata,sort_keys=True,indent=2)+'\n')
    print('DONE scene numerics: %d tracks, %d modules, %d raw source bytes' % (len(tracks),len(modules),sum(map(len,modules.values()))),flush=True)


def check_package(first=False):
    metadata = json.loads(MANIFEST.read_text())
    dependencies,digest = dependency_state()
    if metadata['formatVersion'] != FORMAT_VERSION or metadata['sourceDigest'] != digest or metadata['dependencies'] != dependencies:
        raise ValueError('stale numerical compiler/Kit/plan/generator inputs; regenerate saved scene data')
    coverage,_ = export.run_compiler('coverage',runner=RUNNER)
    if coverage != metadata['coverage']:
        raise ValueError('stale numerical key/scene-stage inventory')
    validate(coverage,metadata['tracks'],first)
    if metadata['scope'] != ('first' if first else 'all'):
        raise ValueError('first-song numerical experiment is not publish coverage')
    for name,row in metadata['modules'].items():
        content=(OUTPUT/name).read_bytes()
        if len(content) != row['bytes'] or export.digest(content) != row['sha256']:
            raise ValueError('missing or modified numerical module: '+name)
    print('PASS scene numerical package: exact inputs, keys, scene stages and file hashes current')


def main(argv=None):
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--first',action='store_true')
    parser.add_argument('--oracle-first',action='store_true',help='extract first song from the preserved full oracle without numerical planning')
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args(argv)
    try:
        if args.check:
            check_package(args.first)
        else:
            first=args.first or args.oracle_first
            mode='oracle' if args.oracle_first else ('first' if first else 'all')
            write_package(*export.run_compiler(mode,runner=RUNNER),first)
    except (OSError,ValueError,KeyError) as error:
        print('FAIL scene numerical package: '+str(error),file=sys.stderr)
        return 1
    return 0


if __name__=='__main__':
    raise SystemExit(main())
