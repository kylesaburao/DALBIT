#!/usr/bin/env python3
"""Emit/check the measured scene-numerics contract; no cue/window/room tables are shipped.

Production: python3 docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py
Required validation: add --check; --first is a staging scope, never publish acceptance.
A delivery's final generation and validation add --plain: Luau's plain interpreter instead of native code, recorded in
the manifest, and --check --plain fails on a manifest generated on native. Everyday --check passes on either and prints a
NOTE on native.
Once, when the fingerprint's mechanism changes: add --verify-reads, which writes nothing.
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys
import tempfile
sys.path.insert(0, str(Path(__file__).resolve().parent))
import generate as export
import kit_reads

TOOLS = Path(__file__).resolve().parent
REPO = export.REPO
RUNNER = TOOLS / "extract_numerics.luau"
OUTPUT = REPO / "studio/club/client/PreparedNumerics"
MANIFEST = TOOLS / "numerics_manifest.json"
KIT_READS_TRACER = REPO / "studio/club/tests/KitReads.luau"
KIT_FILE = export.kit_source.KIT_MODULES[0]
KIT_READS_KEY = KIT_FILE + "#reads"
FORMAT_VERSION = 1
LUAU_MODE_KEY = 'luauMode'  # the manifest's record of the mode, outside every digest: modes differ only in this field


def dependency_state(kit_reads_digest):
    """Every input file's hash, with Kit's files replaced by the digest of the Kit values the compiler reads."""
    dependencies, _ = export.dependency_state()
    for path, _text in export.kit_source.kit_files(str(REPO)):
        del dependencies[path]
    for path in [Path(__file__).resolve(), TOOLS / "kit_reads.py", RUNNER, KIT_READS_TRACER]:
        dependencies[str(path.relative_to(REPO))] = export.digest(path.read_bytes())
    dependencies[KIT_READS_KEY] = kit_reads_digest
    digest = export.digest(json.dumps(dependencies, sort_keys=True, separators=(",", ":")).encode())
    return dependencies, digest


def compile_tracks(mode, read_paths=()):
    """Runs the compiler; returns its coverage, its prepared tracks and {read path: digest} of Kit's values."""
    records, prepared = export.run_compiler(mode, runner=RUNNER, extra=("\n".join(read_paths),))
    coverage = [record for record in records if 'kitReads' not in record]
    rows = [row for record in records if 'kitReads' in record for row in record['kitReads']]
    files = dict(export.kit_source.kit_files(str(REPO)))
    return coverage, prepared, kit_reads.read_digests(rows, files[KIT_FILE], ''.join(files.values()))


def first_changed_read(saved, current):
    """The first read path, in sorted order, whose value differs from the saved one; None when all match."""
    return next((path for path in sorted(set(saved) | set(current)) if saved.get(path) != current.get(path)), None)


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


def manifest_mode(metadata):
    """The Luau mode a manifest records; one that records none counts as native, so --check --plain refuses it."""
    return metadata.get(LUAU_MODE_KEY, export.luau_bundle.MODE_NATIVE)


def check_mode(metadata, plain):
    """Fails a delivery's check (plain) on a manifest not generated plain; an everyday check prints a NOTE instead."""
    mode = manifest_mode(metadata)
    if mode == export.luau_bundle.MODE_PLAIN:
        return
    if plain:
        raise ValueError('numerics generated on %s Luau; a delivery generates them with --plain' % mode)
    print('NOTE scene numerical package: generated on %s Luau; a delivery regenerates it with --plain' % mode, flush=True)


def directory_inventory(expected, allow_missing=False):
    actual = {}
    if OUTPUT.exists():
        for path in OUTPUT.rglob('*'):
            name = path.relative_to(OUTPUT).as_posix()
            if path.is_symlink() or path.is_dir():
                raise ValueError('unexpected generated directory/link: ' + name)
            actual[name] = path.stat().st_size
    extras = set(actual)-set(expected)
    missing = set(expected)-set(actual)
    if extras or (missing and not allow_missing):
        raise ValueError('generated directory inventory mismatch; unlisted=%s missing=%s actual_mapped_bytes=%d; no files removed' % (sorted(extras),sorted(missing),sum(actual.values())))
    return actual


def verify_modules(metadata):
    actual = directory_inventory(metadata['modules'])
    for name,row in metadata['modules'].items():
        content=(OUTPUT/name).read_bytes()
        if len(content) != row['bytes'] or export.digest(content) != row['sha256']:
            raise ValueError('missing or modified numerical module: '+name)
    total = sum(actual.values())
    if metadata.get('moduleBytes',total) != total:
        raise ValueError('generated mapped byte total does not match actual directory')
    return total


def reflow_saved():
    metadata = json.loads(MANIFEST.read_text())
    verify_modules(metadata)
    saved_reads = metadata['kitReads']
    dependencies,_ = dependency_state(kit_reads.overall_digest(saved_reads))
    changed = {path for path in set(dependencies)|set(metadata['dependencies']) if dependencies.get(path) != metadata['dependencies'].get(path)}
    emitters = {str(TOOLS.relative_to(REPO)/name) for name in ('generate.py','generate_numerics.py','sharing.py')}
    if changed-emitters:
        raise ValueError('saved numerical inputs changed; full regeneration required: '+str(sorted(changed-emitters)))
    coverage,_,current_reads = compile_tracks('coverage',sorted(saved_reads))
    changed_read = first_changed_read(saved_reads,current_reads)
    if changed_read is not None:
        raise ValueError('saved numerical inputs changed; full regeneration required: Kit read '+changed_read)
    if coverage != metadata['coverage']:
        raise ValueError('saved numerical input/key/scene inventory changed; full regeneration required')
    first = metadata['scope']=='first'
    validate(coverage,metadata['tracks'],first)
    source = RUNNER.read_text()
    serializer = source[source.index('local function quote'):source.index('local function fail')]
    constants = '\n'.join(line for line in source.splitlines() if line.startswith(('local RECORD =','local NUMBER_TAG =','local POSITIVE_INFINITY, NEGATIVE_INFINITY =')))
    pairs = [[track['venueId'],track['trackKey']] for track in metadata['tracks']]
    driver = '--!strict\n'+constants+'\n'+serializer+'\nlocal Index=require("../client/PreparedNumerics/Index")\nlocal pairs='+export.literal(pairs)+'\n'
    driver += 'for _,pair in pairs do local data=Index.get(pair[1],pair[2]); assert(data~=nil,"saved numeric payload missing"); print(RECORD..json({data=data})) end\n'
    with tempfile.TemporaryDirectory(prefix='numerics-reflow-') as temp:
        path=Path(temp)/'reflow.luau'
        path.write_text(driver)
        _,prepared=export.run_compiler('saved',runner=path)
    print('PHASE reflow saved scene numerics; expensive preparation calls=0; changed emitters='+str(sorted(changed)),flush=True)
    write_package(coverage,prepared,first,saved_reads,manifest_mode(metadata))


def write_package(coverage, prepared, first, kit_read_digests=None, luau_mode=None):
    """Writes the modules and manifest. luau_mode is the mode that computed the numbers, by default this run's."""
    kit_read_digests = kit_read_digests if kit_read_digests is not None else {}
    luau_mode = luau_mode if luau_mode is not None else export.luau_bundle.luau_mode()
    tracks = [{**{key: record['data'][key] for key in ('kind','venueId','trackKey','duration','analysisRevision','schemaVersion','inputVersion')},
               'scenes': sorted(record['data']['scenes'])} for record in prepared]
    validate(coverage, tracks, first)
    dependencies, source_digest = dependency_state(kit_reads.overall_digest(kit_read_digests))
    modules = build_modules(prepared, source_digest)
    directory_inventory(modules,allow_missing=True)
    OUTPUT.mkdir(parents=True,exist_ok=True)
    for name,content in modules.items():
        (OUTPUT/name).write_bytes(content)
    actual_bytes = sum(directory_inventory(modules).values())
    metadata = {'moduleBytes':actual_bytes,'formatVersion':FORMAT_VERSION,'scope':'first' if first else 'all','sourceDigest':source_digest,
                'dependencies':dependencies,'kitReads':kit_read_digests,'coverage':coverage,'tracks':tracks,LUAU_MODE_KEY:luau_mode,
                'transportBytes':sum(record.get('transportBytes',0) for record in prepared),
                'sharedModuleCount':sum(name.startswith('Shared') for name in modules),
                'sharedBytes':sum(len(content) for name,content in modules.items() if name.startswith('Shared')),
                'modules':{name:{'bytes':len(content),'sha256':export.digest(content)} for name,content in sorted(modules.items())}}
    MANIFEST.write_text(json.dumps(metadata,sort_keys=True,indent=2)+'\n')
    print('DONE scene numerics: %d tracks, %d modules, %d raw source bytes' % (len(tracks),len(modules),sum(map(len,modules.values()))),flush=True)


def build_modules(prepared, source_digest):
    """The package's module sources from the prepared tracks; writes nothing."""
    sources = {'Freeze.luau': export.FREEZE_SOURCE}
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
        sources[name+'.luau'] = source
    for entry in sharing.shared_entries():
        shared = export.HEADER + 'local Family = require("../Show/FamilyDataTypes")\nlocal deepFreeze = require("./Freeze")\n'
        shared += 'local data: Family.SceneData = ' + export.literal(entry.value) + '\nreturn deepFreeze(data)\n'
        sources[entry.name+'.luau'] = shared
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
    sources['Index.luau'] = source
    return export.format_luau_batch(sources)


def check_package(first=False, plain=False):
    metadata = json.loads(MANIFEST.read_text())
    check_mode(metadata, plain)
    saved_reads = metadata.get('kitReads',{})
    dependencies,digest = dependency_state(kit_reads.overall_digest(saved_reads))
    if metadata['formatVersion'] != FORMAT_VERSION or metadata['sourceDigest'] != digest or metadata['dependencies'] != dependencies:
        raise ValueError('stale numerical compiler/plan/generator inputs; regenerate saved scene data')
    coverage,_,current_reads = compile_tracks('coverage',sorted(saved_reads))
    changed_read = first_changed_read(saved_reads,current_reads)
    if changed_read is not None:
        raise ValueError('stale numerical Kit read: '+changed_read+'; regenerate saved scene data')
    if coverage != metadata['coverage']:
        raise ValueError('stale numerical key/scene-stage inventory')
    validate(coverage,metadata['tracks'],first)
    if metadata['scope'] != ('first' if first else 'all'):
        raise ValueError('first-song numerical experiment is not publish coverage')
    verify_modules(metadata)
    print('PASS scene numerical package: exact inputs, keys, scene stages and file hashes current')


def verify_reads():
    """Compiles every track on a Kit pruned to the saved read paths; any byte different means an untraced read mattered."""
    metadata = json.loads(MANIFEST.read_text())
    verify_modules(metadata)
    saved_reads = metadata['kitReads']
    dependencies,digest = dependency_state(kit_reads.overall_digest(saved_reads))
    if metadata['sourceDigest'] != digest or metadata['dependencies'] != dependencies:
        raise ValueError('stale numerical inputs; regenerate before verifying the Kit reads')
    coverage,prepared,_ = compile_tracks('verify',sorted(saved_reads))
    if coverage != metadata['coverage']:
        raise ValueError('pruned Kit changed the numerical key/scene inventory: an untraced Kit read matters')
    modules = build_modules(prepared,digest)
    different = sorted(name for name in set(modules)|set(metadata['modules'])
                       if name not in modules or export.digest(modules[name]) != metadata['modules'].get(name,{}).get('sha256'))
    if different:
        raise ValueError('pruned Kit changed %d modules, first %s: an untraced Kit read matters' % (len(different),different[0]))
    print('PASS verify-reads: %d modules identical on a Kit pruned to %d read paths' % (len(modules),len(saved_reads)))


def main(argv=None):
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--first',action='store_true')
    parser.add_argument('--oracle-first',action='store_true',help='extract first song from the preserved full oracle without numerical planning')
    parser.add_argument('--check',action='store_true')
    parser.add_argument('--from-saved',action='store_true',help='re-emit verified saved numerics only when canonical preparation inputs are unchanged')
    parser.add_argument('--verify-reads',action='store_true',help='compile on a Kit pruned to the saved read paths and compare every module; writes nothing')
    parser.add_argument('--plain',action='store_true',help="run on Luau's plain interpreter (a delivery's form); with --check, also fail on a manifest generated on native")
    args=parser.parse_args(argv)
    if args.plain:
        export.luau_bundle.use_plain()
    try:
        if args.check:
            check_package(args.first,args.plain)
        elif args.verify_reads:
            verify_reads()
        elif args.from_saved:
            reflow_saved()
        else:
            first=args.first or args.oracle_first
            mode='oracle' if args.oracle_first else ('first' if first else 'all')
            coverage,prepared,digests = compile_tracks(mode)
            write_package(coverage,prepared,first,digests)
    except (OSError,ValueError,KeyError) as error:
        print('FAIL scene numerical package: '+str(error),file=sys.stderr)
        return 1
    return 0


if __name__=='__main__':
    raise SystemExit(main())
