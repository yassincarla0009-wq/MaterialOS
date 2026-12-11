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
root.geometry("1600x940")                        # big by default; resize or maximize it and the picture follows
bar = tk.Label(root, bg="#211F26", fg="#E6E0E9", font=("Roboto", 11), pady=6)
bar.pack(fill="x")
pic = tk.Label(root, bg="#141218")
pic.pack(fill="both", expand=True)
shown = (0, 0, 0)


def tick():
    global shown
    bar.config(text="View only: clicks here do nothing   ·   " + state["text"])
    want = (state["frame"], pic.winfo_width(), pic.winfo_height())
    if want != shown and want[1] > 10 and want[2] > 10:
        try:
            from PIL import Image
            im = Image.open(OUT + ".show")
            k = min(want[1] / im.width, want[2] / im.height)
            if abs(k - 1) > 0.01:
                im = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.LANCZOS)
            im.save(OUT + ".fit.png")
            img = tk.PhotoImage(file=OUT + ".fit.png")
            pic.config(image=img)
            pic.image = img
            shown = want
        except (tk.TclError, OSError, ValueError):
            pass
    root.after(250, tick)


threading.Thread(target=loop, daemon=True).start()
tick()
root.mainloop()
