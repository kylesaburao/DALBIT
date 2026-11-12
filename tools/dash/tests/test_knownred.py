#!/usr/bin/env python3
"""Main's known red suites from run_suites' FAIL store. Each test names the failure it catches:
- the format constants equal the Rust ones (record.rs, fails.rs, hooks.rs, the cache crate's entry, name, store and
  fingerprint), so a format change there fails here rather than being misread on the page;
- an entry built as the cache crate builds it decodes to its suite, outcome and sha; a wrong magic, length or digest,
  a truncated file, a payload that is not a result, or a file name that is not a FAIL store entry (a result store
  name with one hash included) is skipped, never read;
- each suite's newest FAIL on main is listed, whatever newer entries it has at other keys: a newer FAIL off main
  (a branch's run) doesn't hide it, and a pass, a FAIL with no sha and a FAIL off main are not red;
- a scan leaves the cache folder byte for byte as it was (the dashboard never writes cache/), and rescans once the
  folder changes;
- entries the Rust run_suites wrote in the main checkout's cache/run_suites_fails decode (it reads that live folder; a
  single bad file there is reported, not failed; skipped when it has none).
Run from the repo root: python3 tools/dash/tests/test_knownred.py
"""
from __future__ import annotations

import hashlib
import os
import re
import subprocess
import tempfile
import unittest

import dashtest as dt

import knownred as kr

RS = os.path.join(os.path.dirname(dt.DASH), "rs")
SOURCES = [os.path.join(RS, "suites", "src", "record.rs"), os.path.join(RS, "suites", "src", "hooks.rs"),
           os.path.join(RS, "suites", "src", "record", "fails.rs"),
           os.path.join(RS, "suites", "src", "outcome.rs"),
           os.path.join(RS, "cache", "src", "entry.rs"), os.path.join(RS, "cache", "src", "name.rs"),
           os.path.join(RS, "cache", "src", "store.rs"), os.path.join(RS, "cache", "src", "fingerprint.rs")]
STR_CONST = re.compile(r'(?:pub )?const (\w+): &str = "((?:[^"\\]|\\.)*)";')
MIRRORED = {"FAILS_TOOL": "FAILS_TOOL", "RECORD_HEADER": "RECORD_HEADER", "FIELD_OUTCOME": "FIELD_OUTCOME",
            "FIELD_SHA": "FIELD_SHA", "FIELD_SECONDS": "FIELD_SECONDS", "FIELD_LINES": "FIELD_LINES",
            "NO_SHA": "NO_SHA", "ITEM_JOIN": "ITEM_JOIN", "ENTRY_SUFFIX": "ENTRY_SUFFIX", "ITEM_CHARS": "ITEM_CHARS",
            "CACHE_DIR": "CACHE_DIR"}
FP = "ab" * kr.FINGERPRINT_BYTES
SHA_MAIN = "1" * 40


def rust_text() -> str:
    text = ""
    for path in SOURCES:
        with open(path, encoding="utf-8") as f:
            text += f.read()
    return text


def entry(payload: bytes) -> bytes:
    """An entry file's bytes as the cache crate's entry::encode writes them."""
    length = len(payload).to_bytes(kr.LENGTH_BYTES, "little")
    return kr.ENTRY_MAGIC + length + hashlib.sha256(payload).digest() + payload


def result(outcome: str, sha: str | None, lines: tuple = ("FAIL a (exit 1)",)) -> bytes:
    body = [kr.RECORD_HEADER, f"outcome {outcome}", f"sha {sha or kr.NO_SHA}", "seconds 0.5", f"lines {len(lines)}",
            *lines]
    return ("\n".join(body) + "\n").encode()


def name(suite: str, command_hash: str = "267d9b71e567", key_hash: str = "0123456789ab") -> str:
    encoded = "".join(c if c in kr.ITEM_CHARS else "%%%02x" % ord(c) for c in f"{suite}#{command_hash}#{key_hash}")
    return f"{encoded}.{FP}{kr.ENTRY_SUFFIX}"


class FormatTest(unittest.TestCase):
    def test_constants_match_rust(self) -> None:
        text = rust_text()
        rust = dict(STR_CONST.findall(text))
        for py, rs_name in MIRRORED.items():
            self.assertEqual(getattr(kr, py), rust[rs_name], py)
        self.assertIn('pub const ENTRY_MAGIC: &[u8; 8] = b"MLCACHE1";', text)
        self.assertEqual(kr.ENTRY_MAGIC, b"MLCACHE1")
        self.assertIn(f"const LENGTH_BYTES: usize = {kr.LENGTH_BYTES};", text)
        self.assertIn(f"pub const FINGERPRINT_BYTES: usize = {kr.FINGERPRINT_BYTES};", text)
        self.assertIn(f"pub const SHORT_HEX_LEN: usize = {kr.SHORT_HEX_LEN};", text)
        self.assertIn("const ESCAPE: char = '%';", text)
        self.assertIn('pub const MAIN_REF: &str = "main";', text)
        self.assertEqual(re.findall(r'Self::\w+ => "(\w+)",', text), list(kr.OUTCOMES))

    def test_decode(self) -> None:
        good = entry(result("fail", SHA_MAIN))
        self.assertEqual(kr.record(kr.payload(good)), {"outcome": "fail", "sha": SHA_MAIN})
        self.assertEqual(kr.record(kr.payload(entry(result("pass", None)))), {"outcome": "pass", "sha": None})
        broken = [good[:-1], good[:kr.HEADER_BYTES - 1], b"MLCACHE2" + good[8:], good[:20] + b"\0" + good[21:],
                  good[:-2] + b"X\n"]
        for data in broken:
            self.assertIsNone(kr.payload(data))
        for body in (b"run_suites result 2\n", result("maybe", SHA_MAIN), result("fail", SHA_MAIN).replace(
                b"lines 1", b"lines 3"), result("fail", SHA_MAIN).replace(b"seconds 0.5", b"seconds x"),
                result("fail", SHA_MAIN).replace(b"sha ", b"sha"), b"\xff"):
            self.assertIsNone(kr.record(body), body)

    def test_names(self) -> None:
        self.assertEqual(kr.suite_name(name("club/tests/b2b.luau")), "club/tests/b2b.luau")
        self.assertEqual(kr.suite_name(name("a#b")), "a#b")
        self.assertEqual(kr.suite_name(name("a#b", key_hash="ffffffffffff")), "a#b")
        result_store = name("x")[:-len(f"%23{'0123456789ab'}.{FP}.bin")] + f".{FP}.bin"
        for bad in (name("x") + ".tmp", "x.bin", f"x%2.{FP}.bin", f"X%23y.{FP}.bin", f"%23y.{FP}.bin", result_store,
                    name("x", key_hash="0123"), name("x", command_hash="ABCDEF012345")):
            self.assertIsNone(kr.suite_name(bad), bad)


class RedTest(unittest.TestCase):
    def test_records_and_red(self) -> None:
        sha_older = "3" * 40
        off_main = "2" * 40
        entries = [
            (name("a"), 10.0, entry(result("fail", sha_older))),
            (name("a", key_hash="00000000000a"), 20.0, entry(result("fail", SHA_MAIN))),    # main's newer key
            (name("b"), 10.0, entry(result("fail", SHA_MAIN))),
            (name("b", key_hash="00000000000b"), 30.0, entry(result("fail", off_main))),    # a branch's run
            (name("c"), 10.0, entry(result("fail", off_main))),
            (name("d"), 10.0, entry(result("fail", None))),                                # files not as a commit has
            (name("e"), 10.0, entry(result("pass", SHA_MAIN))),
            (name("f"), 10.0, entry(result("fail", SHA_MAIN))[:-1]),                       # half written
        ]
        records, skipped = kr.records(entries)
        self.assertEqual(skipped, [name("f")])
        self.assertEqual(sorted(r["name"] for r in records), ["a", "a", "b", "b", "c", "d", "e"])
        got = kr.red(records, lambda sha: sha in (SHA_MAIN, sha_older))
        self.assertEqual(got, [{"name": "a", "sha": SHA_MAIN, "at": 20.0}, {"name": "b", "sha": SHA_MAIN, "at": 10.0}])

    def test_scan_never_writes(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            folder = kr.fails_dir(temp)
            reader = kr.Reader(folder)
            self.assertEqual(reader.scan(), ([], []))
            self.assertFalse(os.path.exists(os.path.join(temp, kr.CACHE_DIR)))
            os.makedirs(folder)
            files = {name("a"): entry(result("fail", SHA_MAIN)), name("a") + ".1.tmp": b"partial",
                     name("z"): b"junk"}
            for file_name, data in files.items():
                with open(os.path.join(folder, file_name), "wb") as f:
                    f.write(data)

            def snapshot() -> dict:
                out = {}
                for n in sorted(os.listdir(folder)):
                    with open(os.path.join(folder, n), "rb") as f:
                        out[n] = (os.stat(f.fileno()).st_mtime_ns, f.read())
                return out

            before = (snapshot(), os.stat(folder).st_mtime_ns)
            records, skipped = reader.scan()
            self.assertEqual(([r["name"] for r in records], skipped), (["a"], [name("z")]))
            self.assertEqual((snapshot(), os.stat(folder).st_mtime_ns), before)
            os.remove(os.path.join(folder, name("z")))
            self.assertEqual(reader.scan()[1], [])


class RealCacheTest(unittest.TestCase):
    def test_main_checkout_entries_decode(self) -> None:
        common = subprocess.run(["git", "-C", dt.DASH, "rev-parse", "--path-format=absolute", "--git-common-dir"],
                                capture_output=True, text=True, check=True).stdout.strip()
        folder = kr.fails_dir(os.path.dirname(common))
        if not os.path.isdir(folder):
            self.skipTest(f"no {folder}")
        records, skipped = kr.Reader(folder).scan()
        if not records and not skipped:
            self.skipTest(f"no entries in {folder}")
        self.assertTrue(records, f"no entry Rust wrote decodes: {skipped[:3]}")   # a skip alone may be a real bad file
        print(f"\n{len(records)} suites in {folder}, {len(skipped)} skipped")


if __name__ == "__main__":
    unittest.main()
