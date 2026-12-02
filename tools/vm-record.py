#!/usr/bin/env python3
"""Records the test VM's screen into an .mp4, through its second QMP socket (the first one drives it).

  python3 tools/vm-record.py OUT.mp4 SECONDS [--sock /tmp/mos-rec.sock] [--fps 30]

Each frame goes straight into ffmpeg (nothing piles up in memory), stamped with the time it was taken.
"""
import json
import os
import socket
import subprocess
import sys
import time

out, secs = sys.argv[1], float(sys.argv[2])
sock = sys.argv[sys.argv.index("--sock") + 1] if "--sock" in sys.argv else "/tmp/mos-rec.sock"
want = float(sys.argv[sys.argv.index("--fps") + 1]) if "--fps" in sys.argv else 30.0

s = socket.socket(socket.AF_UNIX)
s.connect(sock)
f = s.makefile("rw")
f.readline()


def cmd(name, **args):
    f.write(json.dumps({"execute": name, "arguments": args} if args else {"execute": name}) + "\n")
    f.flush()
    while True:
        m = json.loads(f.readline())
        if "return" in m or "error" in m:
            return m


cmd("qmp_capabilities")
os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
frame = f"/dev/shm/mos-rec-{os.getpid()}.ppm"
enc = subprocess.Popen(["ffmpeg", "-loglevel", "error", "-y", "-use_wallclock_as_timestamps", "1", "-f", "image2pipe", "-c:v", "ppm",
                        "-i", "-", "-c:v", "libx264", "-preset", "veryfast", "-crf", "16", "-pix_fmt", "yuv420p", "-fps_mode", "cfr",
                        "-r", "30", out], stdin=subprocess.PIPE)
n = fails = 0
t0 = time.time()
next_at = t0
while time.time() - t0 < secs:
    r = cmd("screendump", filename=frame)
    if "error" in r:                      # no picture right now (screen off, mode change): skip it
        fails += 1
        time.sleep(0.05)
        continue
    with open(frame, "rb") as fh:
        enc.stdin.write(fh.read())
    n += 1
    next_at += 1 / want
    time.sleep(max(0, next_at - time.time()))
took = time.time() - t0
enc.stdin.close()
enc.wait()
try:
    os.remove(frame)
except OSError:
    pass
if n == 0:
    sys.exit(f"{out}: no frames")
print(f"{out}: {n} frames in {took:.1f}s = {n / took:.1f} fps" + (f", {fails} moments without a picture" if fails else ""))
