"""Offline sharing of specific immutable show records; emitted modules retain their Luau domain types.

These records have actual shared meanings: venue geometry, track signals, family
scene/cue preparation, and the room's static rigs/parameters. No runtime codec or
interner is shipped. Exact content and domain type must both match before sharing.
"""
import hashlib
import json

MIN_SHARED_BYTES = 1024
MIN_CHUNK_BYTES = 32768  # split large records at their existing typed domain boundary


class Reference:
    def __init__(self, entry):
        self.entry = entry


class Entry:
    def __init__(self, name, module, typename, value, signature):
        self.name, self.module, self.typename = name, module, typename
        self.value, self.signature, self.uses = value, signature, 1
        self.chunked = False

    @property
    def emitted(self):
        return self.uses > 1 or self.chunked


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"),
                      default=lambda ref: {"__sharedDomain": ref.entry.typename, "__sharedContent": ref.entry.signature})


class ShowSharing:
    def __init__(self):
        self.entries = {}

    def intern(self, kind, module, typename, value, chunk=False):
        encoded = canonical(value).encode()
        if len(encoded) < MIN_SHARED_BYTES:
            return value
        signature = hashlib.sha256(encoded).hexdigest()
        key = (module, typename, signature)
        entry = self.entries.get(key)
        if entry is None:
            entry = Entry("Shared" + kind + signature[:16], module, typename, value, signature)
            self.entries[key] = entry
        else:
            entry.uses += 1
        entry.chunked = entry.chunked or (chunk and len(encoded) >= MIN_CHUNK_BYTES)
        return Reference(entry)

    def config(self, value):
        result = dict(value)
        if "manifest" in result:
            manifest = dict(result["manifest"])
            manifest["fixtures"] = self.intern("Fixtures", "ShowTypes", "{Domain.Fixture}", manifest["fixtures"])
            result["manifest"] = manifest
        for field, kind, module, typename in [
            ("manifest", "Manifest", "ShowTypes", "Manifest"),
            ("analysis", "Analysis", "ShowTypes", "TrackAnalysis"),
        ]:
            if field in result:
                result[field] = self.intern(kind, module, typename, result[field])
        return result

    def compiled(self, value):
        result = dict(value)
        for field, kind, module, typename in [
            ("map", "BeatMap", "BeatMap", "BeatMap"),
            ("energy", "Energy", "Energy", "EnergyTrack"),
            ("fixtures", "FixturePlans", "ShowCompile", "{Domain.FixturePlan}"),
        ]:
            if field in result:
                result[field] = self.intern(kind, module, typename, result[field])
        scenes = {}
        for name, scene in result.get("scenes", {}).items():
            scene = dict(scene)
            context = dict(scene["context"])
            for field, kind, module, typename in [
                ("fixtures", "Fixtures", "ShowTypes", "{Domain.Fixture}"),
                ("rests", "Rests", "ShowTypes", "{Domain.RestPose}"),
                ("zones", "Zones", "ShowTypes", "{[string]: Domain.Zone}"),
                ("map", "BeatMap", "BeatMap", "BeatMap"),
                ("grouped", "Grouped", "SceneTypes", "Grouped"),
            ]:
                if field in context:
                    context[field] = self.intern(kind, module, typename, context[field])
            scene["context"] = self.intern("SceneContext", "SceneTypes", "SceneContext", context)
            scene["data"] = self.intern("FamilyScene", "SceneTypes", "PreparedFamilyScene", scene["data"])
            scenes[name] = self.intern("PreparedScene", "ShowCompile", "PreparedSpecScene", scene)
        result["scenes"] = scenes
        cues = []
        for cue in result.get("cues", []):
            cue = dict(cue)
            spec = cue.get("spec")
            if spec is not None:
                spec = dict(spec)
                for motion in ("full", "calm"):
                    spec[motion] = self.intern("FamilyCue", "SceneTypes", "PreparedFamilyCue", spec[motion], chunk=True)
                cue["spec"] = self.intern("SpecCue", "ShowCompile", "PreparedSpecCue", spec, chunk=True)
            cues.append(cue)
        result["cues"] = cues
        return result

    def room_variant(self, variant):
        result = dict(variant)
        room = result.get("room")
        if room is None:
            return result
        room = dict(room)
        for field, kind, module, typename in [
            ("laserRig", "LaserRig", "Lasers", "LaserRig"),
            ("archRig", "ArchRig", "ArchFields", "ArchRig"),
            ("laserParams", "LaserParams", "RoomTypes", "LaserParams"),
            ("archParams", "ArchParams", "RoomTypes", "ArchParams"),
            ("semantic", "Semantic", "RoomTypes", "SemanticStream"),
        ]:
            if field in room:
                room[field] = self.intern(kind, module, typename, room[field])
        saved = self.intern("Room", "RoomShow", "PreparedRoom", room, chunk=True)
        # Every substantial room has its own contextual PreparedRoom type before a RoomVariant refers to it.
        if isinstance(saved, Reference):
            saved.entry.chunked = True
        result["room"] = saved
        return result

    def track(self, value):
        result = dict(value)
        heads = dict(result["heads"])
        heads["config"] = self.intern("Config", "PreparedShow", "Config", self.config(heads["config"]), chunk=True)
        heads["compiled"] = self.intern("Compiled", "ShowCompile", "PreparedCompiled", self.compiled(heads["compiled"]), chunk=True)
        heads["forced"] = {scene: self.intern("Compiled", "ShowCompile", "PreparedCompiled", self.compiled(compiled), chunk=True) for scene, compiled in heads["forced"].items()}
        windows = heads.get("windows")
        if isinstance(windows, list):
            heads["windows"] = [self.intern("Window", "Transitions", "PreparedWindow", window, chunk=True) for window in windows]
        result["heads"] = heads
        result["roomVariants"] = [self.room_variant(variant) for variant in result["roomVariants"]]
        result["forced"] = {scene: [self.room_variant(variant) for variant in variants]
                            for scene, variants in result["forced"].items()}
        return result

    def shared_entries(self):
        return sorted((entry for entry in self.entries.values() if entry.emitted), key=lambda entry: entry.name)
