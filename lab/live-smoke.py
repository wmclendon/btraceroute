#!/usr/bin/env python3
"""Run the live graph in a pseudo-terminal, press q, and check what it drew.

usage: live-smoke.py BIN TARGET [TEXT...]

Each TEXT must appear in the graph that is left on the normal screen after quitting.
Raw sockets need root.
"""
import fcntl
import os
import pty
import re
import select
import signal
import struct
import sys
import termios
import time

COLS, ROWS = 140, 45
RUN_SECONDS = 5
QUIT_SECONDS = 3


def session(argv, program):
    """Return (exit status, output, seconds from q to exit)."""
    ready_r, ready_w = os.pipe()
    pid, fd = pty.fork()
    if pid == 0:
        os.close(ready_w)
        os.read(ready_r, 1)  # wait until the window size is set
        env = {"PATH": os.environ["PATH"], "TERM": "xterm-256color", "TERM_PROGRAM": program}
        os.execvpe(argv[0], argv, env)
    os.close(ready_r)
    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", ROWS, COLS, COLS * 8, ROWS * 17))
    os.close(ready_w)
    out = b""
    start = time.monotonic()
    quit_at = None
    while True:
        now = time.monotonic()
        if quit_at is None and now - start > RUN_SECONDS:
            os.write(fd, b"q")
            quit_at = now
        if quit_at is not None and now - quit_at > QUIT_SECONDS:
            os.kill(pid, signal.SIGKILL)
            os.waitpid(pid, 0)
            sys.exit(f"{program}: still running {QUIT_SECONDS}s after q")
        if select.select([fd], [], [], 0.1)[0]:
            try:
                data = os.read(fd, 1 << 16)
            except OSError:  # Linux reports EIO once the child is gone
                break
            if not data:
                break
            out += data
    _, status = os.waitpid(pid, 0)
    if quit_at is None:
        sys.stdout.write(out.decode(errors="replace"))
        sys.exit(f"{program}: exited before q")
    return os.waitstatus_to_exitcode(status), out, time.monotonic() - quit_at


def main():
    binary, target, *texts = sys.argv[1:]
    for program, picture in (("ghostty", True), ("Apple_Terminal", False)):
        code, out, took = session([binary, "-n", "--wait", "500", target], program)
        left = out.rsplit(b"\x1b[?1049l", 1)[-1].decode()
        left = re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", left).replace("\r", "")
        print(f"== {program}: exit {code}, {len(out)} bytes, quit in {took:.2f}s\n{left}")
        problems = []
        if code != 130:
            problems.append(f"exit status {code}, expected 130 after q")
        if (b"\x1b_Ga=T" in out) != picture:
            problems.append("graph picture " + ("missing" if picture else "sent to a text terminal"))
        for text in [target, "dest", *texts]:
            if text not in left:
                problems.append(f"{text!r} is not in the final graph")
        if problems:
            sys.exit(f"{program}: " + "; ".join(problems))


main()
