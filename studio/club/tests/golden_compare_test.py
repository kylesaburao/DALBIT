#!/usr/bin/env python3
"""Tests the streaming comparison of two golden dumps on small fake dumps, with no luau and no git. Run from the repo root:
    python3 studio/club/tests/golden_compare_test.py
Each check names the failure it catches. The report is checked against ORACLE, a shell over the two whole dumps with cmp
and sed, on each pair, so a wrong line number, window or EOF case fails here.
"""
import io
import os
import shutil
import subprocess
import sys
import tempfile
import textwrap

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import golden_compare  # noqa: E402
from machine_lock import Pool  # noqa: E402

ORACLE = r"""
ref=$1; tree=$2; CONTEXT=20
tail_sections() { sed -n "/^=== WARNINGS\$/,\$p" "$1"; }
tail_sections "$tree"
if cmp -s "$ref" "$tree"; then echo "GOLDEN SAME"; exit 0; fi
AT=$(cmp "$ref" "$tree" 2>/dev/null | sed -n 's/.* line \([0-9]*\).*/\1/p')
if [ -z "$AT" ]; then AT=$(($(wc -l < "$ref") + 1)); fi
echo "first difference at line $AT"
echo "--- ref"
sed -n "$AT,$((AT + CONTEXT - 1))p;$((AT + CONTEXT))q" "$ref"
echo "--- tree"
sed -n "$AT,$((AT + CONTEXT - 1))p;$((AT + CONTEXT))q" "$tree"
echo "--- warnings and coverage that differ (< ref, > tree)"
tail_sections "$ref" > "$ref.tail"
tail_sections "$tree" > "$tree.tail"
diff "$ref.tail" "$tree.tail" || true
echo "GOLDEN DIFF"
exit 1
"""
BIG_LINES = 200000  # past a pipe's buffer and several CHUNKs
POOL_SIZE = 4
failures = []


def check(ok, what):
    print(("PASS " if ok else "FAIL ") + what)
    if not ok:
        failures.append(what)


def fake_dump(preamble=b"", runs=3, lines=30):
    """A dump: preamble, runs of lines each, WARNINGS with a line and COVERAGE."""
    parts = [preamble]
    for run in range(runs):
        parts.append(b"=== RUN r%d connected\n" % run)
        parts += [b"%d - FLUSH n=%d\n" % (line, run) for line in range(lines)]
    parts.append(b"=== WARNINGS\nr0 1 <module>: warned\n=== COVERAGE\nr0 lines=9\n")
    return b"".join(parts)


def compare_bytes(ref, tree):
    """(status, report text) of the comparison of two dumps."""
    folder = tempfile.mkdtemp()
    try:
        comparison = golden_compare.compare(io.BytesIO(ref).read, io.BytesIO(tree).read)
        out_path = os.path.join(folder, "out")
        with open(out_path, "wb") as out:
            status = golden_compare.report(comparison, folder, out)
        with open(out_path, "rb") as f:
            return status, f.read()
    finally:
        shutil.rmtree(folder)


def oracle(ref, tree):
    """(status, report text) of the shell on the two whole dumps."""
    folder = tempfile.mkdtemp()
    try:
        paths = [os.path.join(folder, name) for name in ("ref", "tree")]
        for path, text in zip(paths, (ref, tree)):
            with open(path, "wb") as f:
                f.write(text)
        done = subprocess.run(["sh", "-c", ORACLE, "oracle"] + paths, stdout=subprocess.PIPE, check=False)
        return done.returncode, done.stdout
    finally:
        shutil.rmtree(folder)


def same_as_oracle(ref, tree, what):
    got, expected = compare_bytes(ref, tree), oracle(ref, tree)
    check(got == expected, what + " matches the shell")
    if got != expected:
        print(textwrap.indent("got: %r\nexpected: %r" % (got[1][:400], expected[1][:400]), "    "))


def byte_checks():
    # a difference the comparison misses: every single byte of a small dump is flipped, the text before the first run too
    dump = fake_dump(preamble=b"p\n", runs=2, lines=4)
    missed = [at for at in range(len(dump))
              if compare_bytes(dump, dump[:at] + bytes([dump[at] ^ 1]) + dump[at + 1:])[0] != golden_compare.EXIT_DIFF]
    check(not missed, "a one-byte change anywhere is a difference")
    # a boundary case in the chunking: a difference or the tail's line straddling two chunks
    size = golden_compare.CHUNK
    dump = b"x\n" * (size // 2 - 1) + b"=== WARNINGS\nw\n=== COVERAGE\nc\n"
    same_as_oracle(dump, dump, "a tail line across a chunk's edge")
    edited = dump[:size] + b"!" + dump[size + 1:]
    same_as_oracle(dump, edited, "a difference on a chunk's first byte")
    edited = dump[:size - 1] + b"!" + dump[size:]
    same_as_oracle(dump, edited, "a difference on a chunk's last byte")


def report_checks():
    dump = fake_dump(preamble=b"before\n")
    same_as_oracle(dump, dump, "same dumps")
    lines = dump.split(b"\n")
    for at, what in ((0, "text before the first run"), (1, "a run's mark"), (5, "the first run"),
                     (20, "a run, the window crossing into the next"), (31, "a run's last lines"), (70, "the last run"),
                     (len(lines) - 4, "the warnings"), (len(lines) - 2, "the coverage")):
        edited = list(lines)
        edited[at] += b" changed"
        same_as_oracle(dump, b"\n".join(edited), "a change in " + what)
    run = b"=== RUN r9 reversed\n1 - FLUSH n=0\n"
    tail_at = dump.index(b"=== WARNINGS")
    pairs = (
        (dump[:tail_at], dump, "the tree has the ref's text and more (no tail in the ref)"),
        (dump, dump[:tail_at], "the ref has the tree's text and more (no tail in the tree)"),
        (dump, dump + b"extra\n", "the ref is the start of the tree"),
        (dump + b"extra\n", dump, "the tree is the start of the ref"),
        (dump, dump[:tail_at] + run + dump[tail_at:], "the tree has one more run"),
        (dump[:tail_at] + run + dump[tail_at:], dump, "the ref has one more run"),
        (dump.replace(b"before\n", b""), dump, "only the tree has text before the first run"),
        (b"", dump, "an empty ref"),
        (dump, b"", "an empty tree"),
    )
    for ref, tree, what in pairs:
        same_as_oracle(ref, tree, what)


def printer(lines, last=b"", status=0, bad_at=None):
    """A fake dump's command: prints lines numbered lines (line bad_at changed), then last, and exits with status."""
    code = ("import signal, sys\n"
            "signal.signal(signal.SIGPIPE, signal.SIG_DFL)\n"
            "w = sys.stdout.buffer.write\n"
            "for i in range(%d):\n"
            "    w(b'%%d\\n' %% (-1 if i == %r else i))\n"
            "w(%r)\nsys.stdout.flush()\nsys.exit(%d)\n") % (lines, bad_at, last, status)
    return [sys.executable, "-c", code]


def run_fake(folder, ref_command, tree_command):
    """(status, text) of run_compare over two fake dumps, on a temporary pool. Holding two slots of a pool of POOL_SIZE."""
    pool = Pool(os.path.join(folder, "pool"), size=POOL_SIZE)
    out_path = os.path.join(folder, "out")
    env = dict(os.environ)
    with open(out_path, "wb") as out:
        try:
            status = golden_compare.run_compare((ref_command, folder, env), (tree_command, folder, env), pool, folder, out)
        except golden_compare.DumpFailed as failure:
            status = failure.status
    with open(out_path, "rb") as f:
        return status, f.read()


def process_checks():
    folder = tempfile.mkdtemp()
    try:
        tail = b"=== WARNINGS\nw\n"
        # two dumps past a pipe's buffer can hang a reader that waits on one pipe at a time
        status, text = run_fake(folder, printer(BIG_LINES, tail), printer(BIG_LINES, tail))
        check((status, text) == (golden_compare.EXIT_SAME, tail + golden_compare.SAME_TEXT), "two big dumps are the same")
        status, text = run_fake(folder, printer(BIG_LINES, tail), printer(BIG_LINES, tail, bad_at=BIG_LINES - 9))
        check(status == golden_compare.EXIT_DIFF and b"first difference at line %d\n" % (BIG_LINES - 8) in text,
              "a big dump's difference near its end is found at its line")
        # a dump's failure hidden by the pipe would report GOLDEN SAME or DIFF on a partial dump
        status, text = run_fake(folder, printer(3, status=3), printer(BIG_LINES, tail))
        check((status, text) == (3, b""), "a ref's failure ends the run with its status")
        status, text = run_fake(folder, printer(BIG_LINES, tail), printer(3, status=4))
        check((status, text) == (4, b""), "a tree's failure ends the run with its status")
        status, text = run_fake(folder, printer(3, status=5), printer(3, status=4))
        check((status, text) == (5, b""), "a failure of both ends with the ref's status")
        # a run that keeps its slots starves the machine's pool
        pool = Pool(os.path.join(folder, "pool"), size=POOL_SIZE)
        held = [pool.take() for _ in range(POOL_SIZE)]
        check(all(slot is not None for slot in held), "a finished run frees both its slots")
        for slot in held:
            pool.release(slot)
    finally:
        shutil.rmtree(folder)


def memory_checks():
    # text held whole would put a dump's size in memory
    dump = fake_dump(runs=20, lines=20000)
    comparison = golden_compare.compare(io.BytesIO(dump).read, io.BytesIO(dump[:100] + b"!" + dump[101:]).read)
    held = len(comparison.ref.window()) + len(comparison.ref.tail_text())
    check(held < len(dump) // 100, "a comparison keeps the window and the tail, not the dump")


def main():
    byte_checks()
    report_checks()
    process_checks()
    memory_checks()
    if failures:
        print("FAIL golden_compare_test: %d" % len(failures))
        return 1
    print("PASS golden_compare_test")
    return 0


if __name__ == "__main__":
    sys.exit(main())
