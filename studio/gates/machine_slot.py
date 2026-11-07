#!/usr/bin/env python3
"""Runs one heavy command on one slot of the machine pool (machine_lock.py), for shell scripts and for callers reading
the command's stdout:

    python3 studio/gates/machine_slot.py [--cwd DIR] [--output FILE] -- COMMAND...

It takes the slot, then replaces itself with COMMAND (exec), so COMMAND's exit status, signals and stdout are the caller's
directly and the slot stays held until COMMAND and every child that inherited the slot's file have ended; the OS frees it
when they die, however they die. COMMAND runs with machine_lock.held_env, so a heavy process under it inherits the slot.
Under a parent that already holds a slot (machine_lock.LOCK_HELD_ENV, a suite under run_suites.py) it uses that slot and
never waits, so it can't deadlock on its parent.

--cwd runs COMMAND in DIR. --output sends COMMAND's stdout and stderr to FILE, after the slot is taken. The pool's
`waiting for lock` and `lock taken` lines always go to this process's own stderr, never into COMMAND's stdout or FILE,
because callers compare those byte for byte.
"""
import argparse
import contextlib
import os
import signal
import sys

from machine_lock import FULL_RUN_LOCK, Pool, held_env, inherited_slots

OUTPUT_FLAGS = os.O_WRONLY | os.O_CREAT | os.O_TRUNC
OUTPUT_MODE = 0o644
SEPARATOR = "--"
# Python ignores these and exec keeps an ignored signal ignored; a dump must die on a closed pipe
RESTORED_SIGNALS = (signal.SIGPIPE, signal.SIGXFSZ)


def take_slot(pool):
    """A slot of pool, with its wait lines on stderr. The slot's file (None for an inherited slot) survives exec."""
    with contextlib.redirect_stdout(sys.stderr):
        slot = pool.take()
    if slot is not None:
        os.set_inheritable(slot, True)
    return slot


def exec_on_slot(pool, command, cwd=None, output=None):
    """Takes a slot of pool and replaces this process with command."""
    take_slot(pool)
    if cwd is not None:
        os.chdir(cwd)
    if output is not None:
        fd = os.open(output, OUTPUT_FLAGS, OUTPUT_MODE)
        sys.stdout.flush()
        sys.stderr.flush()
        os.dup2(fd, sys.stdout.fileno())
        os.dup2(fd, sys.stderr.fileno())
        os.close(fd)
    for number in RESTORED_SIGNALS:
        signal.signal(number, signal.SIG_DFL)
    os.execvpe(command[0], command, held_env(os.environ))


def main(argv):
    if SEPARATOR not in argv:
        print("machine_slot.py: no %s before the command" % SEPARATOR, file=sys.stderr)
        return 2
    split = argv.index(SEPARATOR)
    parser = argparse.ArgumentParser(prog="machine_slot.py")
    parser.add_argument("--cwd")
    parser.add_argument("--output")
    args = parser.parse_args(argv[:split])
    command = argv[split + 1:]
    if not command:
        print("machine_slot.py: no command", file=sys.stderr)
        return 2
    exec_on_slot(Pool(FULL_RUN_LOCK, inherited=inherited_slots(os.environ)), command, args.cwd, args.output)
    return 0  # never reached: exec_on_slot replaces this process or raises


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
