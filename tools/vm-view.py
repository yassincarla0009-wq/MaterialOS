#!/usr/bin/env python3
"""A live, view-only window onto the running test VM (it can't click or type in it).

  python3 tools/vm-view.py        inside WSL, as the user who started the VM

Asks QEMU for a picture about once a second. Whoever is driving the VM goes first: the connection is only
held for a moment, and if QEMU is busy with the driver the picture just waits.
"""
import json
import os
import socket
import threading
import time
import tkinter as tk

QMP, OUT = "/tmp/mos-qmp.sock", "/tmp/mos-live.ppm"
state = {"frame": 0, "text": "connecting…", "gone": 0}


def grab():
    s = socket.socket(socket.AF_UNIX)
    s.settimeout(45)
    try:
        s.connect(QMP)
        f = s.makefile("rw")
        f.readline()
        for cmd in ({"execute": "qmp_capabilities"}, {"execute": "screendump", "arguments": {"filename": OUT}}):
            f.write(json.dumps(cmd) + "\n")
            f.flush()
            while not ({"return", "error"} & set(json.loads(f.readline()))):
                pass
    finally:
        s.close()


def loop():
    while True:
        try:
            grab()
            os.replace(OUT, OUT + ".show")
            state.update(frame=state["frame"] + 1, text="live  ·  " + time.strftime("%H:%M:%S"), gone=0)
        except (OSError, ValueError):
            state["gone"] += 1
            state["text"] = "waiting for the VM" if state["gone"] < 8 else "the VM has finished — you can close this window"
            time.sleep(1)
        time.sleep(0.9)


root = tk.Tk()
root.title("Material OS test VM (view only)")
root.configure(bg="#141218")
bar = tk.Label(root, bg="#211F26", fg="#E6E0E9", font=("Roboto", 11), pady=6)
bar.pack(fill="x")
pic = tk.Label(root, bg="#141218")
pic.pack()
shown = 0


def tick():
    global shown
    bar.config(text="View only: clicks here do nothing   ·   " + state["text"])
    if state["frame"] != shown:
        try:
            img = tk.PhotoImage(file=OUT + ".show")
            if img.width() > 1600:               # a 1440p VM at half size fits on the screen
                img = img.subsample(2, 2)
            pic.config(image=img)
            pic.image = img
            shown = state["frame"]
        except tk.TclError:
            pass
    root.after(250, tick)


threading.Thread(target=loop, daemon=True).start()
tick()
root.mainloop()
