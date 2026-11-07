#!/usr/bin/env python3
"""Generator-specific checks: PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s docs/detail-notes/45-precomputed-shows/tools -p 'test_*.py'."""
import importlib.util
import json
import math
from pathlib import Path
import struct
import subprocess
import tempfile
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location("generate", Path(__file__).with_name("generate.py"))
GENERATOR = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(GENERATOR)


class GeneratorTests(unittest.TestCase):
    def test_luau_literals_preserve_double_values_and_sentinels(self):
        numbers = [0.0, -0.0, math.nextafter(1.0, 2.0), 5e-324, 1.7976931348623157e308, -3.141592653589793]
        expression = GENERATOR.literal(numbers)
        source = "local values=" + expression + '\nfor _,value in values do print(string.format("%.17g",value)) end\n'
        source += "local inf=" + GENERATOR.literal({GENERATOR.NUMBER_TAG: "positiveInfinity"}) + "\nassert(inf==math.huge)\n"
        source += "local inf=" + GENERATOR.literal({GENERATOR.NUMBER_TAG: "negativeInfinity"}) + "\nassert(inf==-math.huge)\n"
        source += "local text=" + GENERATOR.literal('line\ncontrol\x01 달빛 " \\') + '\nassert(string.byte(text,13)==1)\n'
        with tempfile.TemporaryDirectory() as temp:
            script = Path(temp) / "numbers.luau"
            script.write_text(source)
            result = subprocess.run(["luau", str(script)], text=True, capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        actual = [float(value) for value in result.stdout.splitlines()]
        self.assertEqual([struct.pack("d", value) for value in actual], [struct.pack("d", value) for value in numbers])
        with self.assertRaises(ValueError):
            GENERATOR.literal(float("nan"))

    def test_batch_format_names_the_rejected_module_and_keeps_order(self):
        good = {"Second.luau": "local b=2\nreturn b\n", "First.luau": "local a=1\nreturn a\n"}
        formatted = GENERATOR.format_luau_batch(good)
        self.assertEqual(list(formatted), list(good))
        for name, source in good.items():
            self.assertEqual(formatted[name], GENERATOR.format_luau(source, name))
        with tempfile.TemporaryDirectory() as kept, patch.object(GENERATOR, "preserve_format_inputs", return_value=Path(kept)):
            with self.assertRaisesRegex(ValueError, r"rejected generated modules \['Broken.luau'\]"):
                GENERATOR.format_luau_batch({**good, "Broken.luau": "local = = {\n"})

    def test_domain_sharing_keeps_type_boundaries(self):
        sharing = GENERATOR.ShowSharing()
        geometry = [{"x": i, "y": i + 1, "z": i + 2} for i in range(100)]
        first = sharing.intern("Fixtures", "ShowTypes", "Fixture", geometry)
        same = sharing.intern("Fixtures", "ShowTypes", "Fixture", json.loads(json.dumps(geometry)))
        other_domain = sharing.intern("Zones", "ShowTypes", "Zone", geometry)
        self.assertIs(first.entry, same.entry)
        self.assertIsNot(first.entry, other_domain.entry)
        self.assertEqual(len(sharing.shared_entries()), 1)
        self.assertIsInstance(sharing.intern("Small", "Types", "Value", {"x": 1}), dict)

    def test_dependency_digest_changes_with_input_bytes(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            source = root / "compiler.luau"
            source.write_text("return 1\n")
            with patch.object(GENERATOR, "REPO", root), patch.object(GENERATOR, "dependency_paths", return_value=[source]):
                first = GENERATOR.dependency_state()
                self.assertEqual(first, GENERATOR.dependency_state())
                source.write_text("return 2\n")
                self.assertNotEqual(first[1], GENERATOR.dependency_state()[1])

    def test_check_rejects_missing_stale_modified_and_incomplete_packages(self):
        coverage = [{"venueId": "hanmadang", "keys": ["StadiumBigRoomHouseD"], "policies": []}]
        prepared = [{"data": {"venueId": "hanmadang", "trackKey": "StadiumBigRoomHouseD", "duration": 1, "heads": {"config": {}, "compiled": {}, "forced": {}}, "roomVariants": [], "forced": {}}, "analysisRevision": 2}]
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            manifest, output = root / "manifest.json", root / "output"
            with patch.object(GENERATOR, "OUTPUT", output), patch.object(GENERATOR, "MANIFEST", manifest), patch.object(GENERATOR, "dependency_state", return_value=({"compiler": "hash"}, "digest")), patch.object(GENERATOR, "run_compiler", return_value=(coverage, [])):
                with self.assertRaises(FileNotFoundError):
                    GENERATOR.check_oracle_reference(True)
                GENERATOR.write_oracle_reference(coverage, prepared, True)
                first_bytes = {p.name: p.read_bytes() for p in output.iterdir()}
                first_manifest = manifest.read_bytes()
                GENERATOR.write_oracle_reference(coverage, prepared, True)
                self.assertEqual(first_bytes, {p.name: p.read_bytes() for p in output.iterdir()})
                self.assertEqual(first_manifest, manifest.read_bytes())
                GENERATOR.check_oracle_reference(True)
                with self.assertRaisesRegex(ValueError, "first-slice"):
                    GENERATOR.check_oracle_reference(False)
                with patch.object(GENERATOR, "dependency_state", return_value=({"compiler": "changed"}, "changed")):
                    with self.assertRaisesRegex(ValueError, "stale preparation"):
                        GENERATOR.check_oracle_reference(True)
                with patch.object(GENERATOR, "run_compiler", return_value=([{"venueId": "hanmadang", "keys": ["new"]}], [])):
                    with self.assertRaisesRegex(ValueError, "coverage"):
                        GENERATOR.check_oracle_reference(True)
                missing_policy = json.loads(first_manifest)
                missing_policy["tracks"][0]["policies"] = [{"flashMaxRate": 3, "reduceMotion": False}]
                manifest.write_text(json.dumps(missing_policy))
                with self.assertRaisesRegex(ValueError, "policy variant"):
                    GENERATOR.check_oracle_reference(True)
                missing_forced = json.loads(first_manifest)
                missing_forced["tracks"][0]["headScenes"] = ["hold"]
                missing_forced["tracks"][0]["forcedHeads"] = ["hold"]
                manifest.write_text(json.dumps(missing_forced))
                with self.assertRaisesRegex(ValueError, "forced-room policy variant"):
                    GENERATOR.check_oracle_reference(True)
                manifest.write_bytes(first_manifest)
                payload = output / "HanmadangStadiumBigRoomHouseD.luau"
                payload.write_text("return {}\n")
                with self.assertRaisesRegex(ValueError, "modified generated"):
                    GENERATOR.check_oracle_reference(True)
                payload.unlink()
                with self.assertRaises(FileNotFoundError):
                    GENERATOR.check_oracle_reference(True)


if __name__ == "__main__":
    unittest.main()
