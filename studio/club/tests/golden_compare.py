#!/usr/bin/env python3
"""The ref form of rave_golden.sh, which runs this with the ref from the repo root; its header gives the outcome and exit
codes. It runs the ref's dump (that tree's own harness) and the working tree's at the same time, each on a pipe, and
compares them chunk by chunk as they stream, so neither is ever on disk and nothing outlives the run. A full pipe holds
the faster dump back, so the two keep pace. Memory holds a chunk of each, the first differing lines and each dump's tail
(WARNINGS on).

The verdict and line are `cmp`'s: every byte is compared, and when one dump is the start of the other the first difference
is the line after the ref's last. After a difference both dumps run to their end for their tails.

The run holds two slots of the machine pool for the two dumps, taken before either starts, and holds the first while it
waits for the second. Under a parent's slot (machine_lock.LOCK_HELD_ENV) that slot is one of the two. A ref's failed dump
stops the tree's, since the ref's status is the result then; a tree's failed dump lets the ref's finish, because a failure
of the ref's comes first.
"""
import os
import shutil
import signal
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
GATES = os.path.join(os.path.dirname(os.path.dirname(HERE)), "gates")
sys.path.insert(0, GATES)
from machine_lock import FULL_RUN_LOCK, Pool, held_env, inherited_slots  # noqa: E402
from machine_slot import take_slot  # noqa: E402

CHUNK = 1 << 20
CONTEXT = 20
LINE_END = b"\n"
WARNINGS_LINE = b"=== WARNINGS"
HARNESS = "studio/club/tests/rave_golden.luau"
RAVE = ["sh", "studio/club/tests/rave.sh", "rave_golden"]
DUMPS = 2  # the slots a run takes: the ref's dump and the tree's
EXIT_SAME = 0
EXIT_DIFF = 1
EXIT_BAD_REF = 2
EXIT_SIGNAL = 1
SIGNAL_STATUS_BASE = 128
SAME_TEXT = b"GOLDEN SAME\n"
DIFF_TEXT = b"GOLDEN DIFF\n"
FIRST_DIFFERENCE = "first difference at line {at}\n"
REF_HEADING = b"--- ref\n"
TREE_HEADING = b"--- tree\n"
TAIL_HEADING = b"--- warnings and coverage that differ (< ref, > tree)\n"
NO_HARNESS = "rave_golden.sh: {ref} has no " + HARNESS
REF_TAIL = "ref.tail"
TREE_TAIL = "tree.tail"


class DumpFailed(Exception):
    """A dump's process ended with a failure; status is the exit status to end with."""

    def __init__(self, status):
        super().__init__(status)
        self.status = status


class Tracker:
    """What one dump's stream leaves in memory: its line count, the line in progress, its tail, and the lines from the
    first difference on while they are wanted."""

    def __init__(self):
        self.lines = 0
        self.partial = b""  # the bytes since the last line end
        self.tail = None  # from the first line that is exactly WARNINGS_LINE to the end, once seen
        self._window = None
        self._window_ends = 0

    def _find_tail(self, buf):
        """The offset in buf, which starts at a line's start, of a whole line equal to WARNINGS_LINE, or -1."""
        line = WARNINGS_LINE + LINE_END
        if buf.startswith(line):
            return 0
        at = buf.find(LINE_END + line)
        return at + len(LINE_END) if at >= 0 else -1

    def feed(self, chunk):
        if self._window is not None and self._window_ends < CONTEXT:
            self._window += chunk
            self._window_ends += chunk.count(LINE_END)
        self.lines += chunk.count(LINE_END)
        if self.tail is not None:
            self.tail += chunk
        buf = self.partial + chunk
        if self.tail is None:
            at = self._find_tail(buf)
            if at >= 0:
                self.tail = bytearray(buf[at:])
        self.partial = buf[buf.rfind(LINE_END) + len(LINE_END):]

    def open_window(self):
        """Starts keeping lines, from the start of the line in progress."""
        self._window = bytearray(self.partial)

    def window(self):
        """The first CONTEXT lines kept since open_window."""
        if self._window is None:
            return b""
        return b"".join(bytes(self._window).splitlines(True)[:CONTEXT])

    def tail_text(self):
        if self.tail is not None:
            return bytes(self.tail)
        return self.partial if self.partial == WARNINGS_LINE else b""


class Comparison:
    """The outcome of compare: both Trackers, and the line of the first difference (None: the same)."""

    def __init__(self, ref, tree, at):
        self.ref = ref
        self.tree = tree
        self.at = at


def common_length(a, b):
    """The length of the common start of bytes a and b."""
    shortest = min(len(a), len(b))
    return next((i for i in range(shortest) if a[i] != b[i]), shortest)


def drain(read_ref, ref, read_tree, tree):
    """Reads both streams to their end at one pace, so neither dump waits idle on its slot for the other to finish."""
    while True:
        a, b = read_ref(CHUNK), read_tree(CHUNK)
        if not a and not b:
            return
        ref.feed(a)
        tree.feed(b)


def compare(read_ref, read_tree):
    """Compares two streams given by their read(n) calls (n bytes unless the stream has ended). Returns a Comparison, at
    None when every byte is the same."""
    ref, tree = Tracker(), Tracker()
    while True:
        a, b = read_ref(CHUNK), read_tree(CHUNK)
        if a == b:
            if not a:
                return Comparison(ref, tree, None)
            ref.feed(a)
            tree.feed(b)
            continue
        shared = common_length(a, b)
        ref.feed(a[:shared])
        tree.feed(b[:shared])
        if shared == len(b):  # the tree is the start of the ref: the line is known only once the ref has ended
            ref.feed(a[shared:])
            drain(read_ref, ref, read_tree, tree)
            ref.open_window()
            if tree.lines == ref.lines:
                tree.open_window()
            return Comparison(ref, tree, ref.lines + 1)
        at = ref.lines + 1
        ref.open_window()
        tree.open_window()
        ref.feed(a[shared:])
        tree.feed(b[shared:])
        drain(read_ref, ref, read_tree, tree)
        return Comparison(ref, tree, at)


def report(comparison, folder, out):
    """Writes the tree's tail, then the verdict and, for a difference, the report. Returns the exit status."""
    out.write(comparison.tree.tail_text())
    if comparison.at is None:
        out.write(SAME_TEXT)
        out.flush()
        return EXIT_SAME
    out.write(FIRST_DIFFERENCE.format(at=comparison.at).encode())
    out.write(REF_HEADING)
    out.write(comparison.ref.window())
    out.write(TREE_HEADING)
    out.write(comparison.tree.window())
    out.write(TAIL_HEADING)
    out.flush()
    paths = []
    for name, tracker in ((REF_TAIL, comparison.ref), (TREE_TAIL, comparison.tree)):
        paths.append(os.path.join(folder, name))
        with open(paths[-1], "wb") as f:
            f.write(tracker.tail_text())
    subprocess.run(["diff"] + paths, stdout=out.fileno(), check=False)
    out.write(DIFF_TEXT)
    out.flush()
    return EXIT_DIFF


def exit_status(status):
    """A process's return code as a shell reports it."""
    return status if status >= 0 else SIGNAL_STATUS_BASE - status


class Dump:
    """One dump's process on a pipe. A dump that stops_run raises DumpFailed as soon as its stream ends in a failure."""

    def __init__(self, run, stops_run):
        command, cwd, env = run
        self.process = subprocess.Popen(command, cwd=cwd, env=env, stdout=subprocess.PIPE)
        self._stops_run = stops_run

    def read(self, size):
        data = self.process.stdout.read(size)
        if len(data) < size and self._stops_run and self.process.wait() != 0:
            raise DumpFailed(exit_status(self.process.returncode))
        return data

    def stop(self):
        """Ends the dump if it is still running: the closed pipe ends whatever the signal doesn't reach."""
        self.process.stdout.close()
        if self.process.poll() is None:
            self.process.terminate()
        self.process.wait()


def run_compare(ref_run, tree_run, pool, folder, out):
    """Runs both dumps, each (command, cwd, env), on two slots of pool, compares them and reports. Returns the exit
    status."""
    slots = [take_slot(pool) for _ in range(DUMPS)]
    dumps = []
    try:
        dumps.append(Dump(ref_run, True))
        dumps.append(Dump(tree_run, False))
        comparison = compare(dumps[0].read, dumps[1].read)
        for dump in dumps:
            if dump.process.wait() != 0:
                raise DumpFailed(exit_status(dump.process.returncode))
        return report(comparison, folder, out)
    finally:
        for dump in dumps:
            dump.stop()
        for slot in slots:
            pool.release(slot)


def git_text(*args):
    return subprocess.run(("git",) + args, stdout=subprocess.PIPE, check=True, text=True).stdout.strip()


def extract(commit, folder):
    """The ref's studio/ extracted into a new folder under folder, and the environment its harness runs in: its rave.sh
    reads its fixed older ClubRigs from the repo's history, and its tree has no .git."""
    archive = tempfile.mkdtemp(dir=folder)
    tar = os.path.join(folder, "ref.tar")
    subprocess.run(["git", "archive", "--format=tar", "-o", tar, commit, "studio"], check=True)
    subprocess.run(["tar", "-xf", tar, "-C", archive], check=True)
    os.remove(tar)
    env = held_env(os.environ)
    env["GIT_DIR"] = git_text("rev-parse", "--path-format=absolute", "--git-common-dir")
    return archive, env


def has_harness(commit):
    found = subprocess.run(["git", "cat-file", "-e", "%s:%s" % (commit, HARNESS)], stderr=subprocess.DEVNULL, check=False)
    return found.returncode == 0


def exit_on_signal(number, frame):
    sys.exit(EXIT_SIGNAL)


def main(argv):
    ref = argv[0]
    for number in (signal.SIGHUP, signal.SIGINT, signal.SIGTERM):
        signal.signal(number, exit_on_signal)
    found = subprocess.run(["git", "rev-parse", "--verify", "--quiet", ref + "^{commit}"], stdout=subprocess.PIPE,
                           text=True, check=False)
    if found.returncode != 0 or not has_harness(found.stdout.strip()):
        print(NO_HARNESS.format(ref=ref), file=sys.stderr)
        return EXIT_BAD_REF
    folder = tempfile.mkdtemp()
    try:
        archive, ref_env = extract(found.stdout.strip(), folder)
        pool = Pool(FULL_RUN_LOCK, inherited=inherited_slots(os.environ))
        tree_run = (RAVE, os.curdir, held_env(os.environ))
        return run_compare((RAVE, archive, ref_env), tree_run, pool, folder, sys.stdout.buffer)
    except DumpFailed as failure:
        return failure.status
    finally:
        shutil.rmtree(folder, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
