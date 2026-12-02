#!/usr/bin/env python3
"""Drive the Material OS VM (tools/vm.sh) through QMP: type text, press keys, click, screenshot.

  python3 tools/vm-input.py type "echo hi" key ret
  python3 tools/vm-input.py key ctrl-alt-t sleep 2 shot logs/x.png
  python3 tools/vm-input.py click 960 1040 sleep 1 shot logs/y.png      (screen pixels)
Commands run in order; several can be chained in one call.
"""
import json
import os
import socket
import sys
import time

QMP = "/tmp/mos-qmp.sock"
SHIFTED = {'_': 'minus', '+': 'equal', '|': 'backslash', '{': 'bracket_left', '}': 'bracket_right',
           ':': 'semicolon', '"': 'apostrophe', '~': 'grave_accent', '<': 'comma', '>': 'dot', '?': 'slash',
           '!': '1', '@': '2', '#': '3', '$': '4', '%': '5', '^': '6', '&': '7', '*': '8', '(': '9', ')': '0'}
PLAIN = {' ': 'spc', '-': 'minus', '=': 'equal', '\\': 'backslash', '[': 'bracket_left', ']': 'bracket_right',
         ';': 'semicolon', "'": 'apostrophe', '`': 'grave_accent', ',': 'comma', '.': 'dot', '/': 'slash',
         '\n': 'ret', '\t': 'tab'}
ALIASES = {'ctrl': 'ctrl', 'alt': 'alt', 'shift': 'shift', 'meta': 'meta_l', 'super': 'meta_l', 'enter': 'ret',
           'return': 'ret', 'esc': 'esc', 'escape': 'esc', 'space': 'spc', 'backspace': 'backspace', 'tab': 'tab',
           'up': 'up', 'down': 'down', 'left': 'left', 'right': 'right', 'f2': 'f2'}


class Qmp:
    def __init__(self, path):
        self.s = socket.socket(socket.AF_UNIX)
        self.s.connect(path)
        self.f = self.s.makefile("rw")
        self.f.readline()                       # greeting
        self.cmd("qmp_capabilities")

    def cmd(self, name, **args):
        self.f.write(json.dumps({"execute": name, "arguments": args} if args else {"execute": name}) + "\n")
        self.f.flush()
        while True:
            msg = json.loads(self.f.readline())
            if "return" in msg or "error" in msg:
                if "error" in msg:
                    raise RuntimeError(msg["error"])
                return msg["return"]

    def keys(self, qcodes, hold=60):
        self.cmd("send-key", keys=[{"type": "qcode", "data": k} for k in qcodes], **{"hold-time": hold})

    def type(self, text):
        for ch in text:
            if ch.isalpha():
                self.keys((["shift"] if ch.isupper() else []) + [ch.lower()])
            elif ch.isdigit():
                self.keys([ch])
            elif ch in SHIFTED:
                self.keys(["shift", SHIFTED[ch]])
            elif ch in PLAIN:
                self.keys([PLAIN[ch]])
            else:
                raise ValueError(f"can't type {ch!r}")
            time.sleep(0.015)

    def screen_size(self):
        self.cmd("screendump", filename="/tmp/mos-size.ppm")
        with open("/tmp/mos-size.ppm", "rb") as f:
            f.readline()
            line = f.readline()
            while line.startswith(b"#"):
                line = f.readline()
            w, h = map(int, line.split())
        return w, h

    def move(self, x, y):
        w, h = self.screen_size()
        ev = [{"type": "abs", "data": {"axis": "x", "value": int(x * 32767 / (w - 1))}},
              {"type": "abs", "data": {"axis": "y", "value": int(y * 32767 / (h - 1))}}]
        self.cmd("input-send-event", events=ev)

    def click(self, x, y, button="left"):
        self.move(x, y)
        time.sleep(0.15)
        for down in (True, False):
            self.cmd("input-send-event", events=[{"type": "btn", "data": {"down": down, "button": button}}])
            time.sleep(0.08)

    def shot(self, out):
        from PIL import Image
        self.cmd("screendump", filename="/tmp/mos-shot.ppm")
        time.sleep(0.3)
        Image.open("/tmp/mos-shot.ppm").save(out)
        print("saved", out)


def main(argv):
    q = Qmp(QMP)
    i = 0
    while i < len(argv):
        c = argv[i]
        if c == "type":
            q.type(argv[i + 1]); i += 2
        elif c == "key":
            q.keys([ALIASES.get(k, k) for k in argv[i + 1].split("-")]); i += 2
        elif c == "click":
            q.click(int(argv[i + 1]), int(argv[i + 2])); i += 3
        elif c == "rclick":
            q.click(int(argv[i + 1]), int(argv[i + 2]), "right"); i += 3
        elif c == "move":
            q.move(int(argv[i + 1]), int(argv[i + 2])); i += 3
        elif c == "scroll":            # scroll X Y up|down N  (mouse wheel)
            q.move(int(argv[i + 1]), int(argv[i + 2]))
            for _ in range(int(argv[i + 4])):
                for down in (True, False):
                    q.cmd("input-send-event", events=[{"type": "btn", "data": {"down": down, "button": "wheel-" + argv[i + 3]}}])
                time.sleep(0.05)
            i += 5
        elif c == "sleep":
            time.sleep(float(argv[i + 1])); i += 2
        elif c == "shot":
            os.makedirs(os.path.dirname(os.path.abspath(argv[i + 1])), exist_ok=True)
            q.shot(argv[i + 1]); i += 2
        else:
            raise SystemExit(f"unknown command {c}")


if __name__ == "__main__":
    main(sys.argv[1:])
