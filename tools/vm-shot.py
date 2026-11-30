#!/usr/bin/env python3
"""Screenshot of the running Material OS VM (tools/vm.sh) -> PNG.
  python3 tools/vm-shot.py out.png [--key ret]   (optionally send a key first)"""
import socket
import sys
import time

from PIL import Image

out = sys.argv[1]
s = socket.socket(socket.AF_UNIX)
s.connect("/tmp/mos-vm.sock")
s.settimeout(3)


def cmd(c):
    s.sendall((c + "\n").encode())
    time.sleep(0.6)
    try:
        s.recv(65536)
    except socket.timeout:
        pass


cmd("")
if "--key" in sys.argv:
    cmd("sendkey " + sys.argv[sys.argv.index("--key") + 1])
    time.sleep(1)
cmd("screendump /tmp/mos-vm-shot.ppm")
Image.open("/tmp/mos-vm-shot.ppm").save(out)
print("saved", out)
