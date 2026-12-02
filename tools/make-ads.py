#!/usr/bin/env python3
"""Makes the two Material OS ads (vertical 2160x3840, 30 fps) from recordings of the installed system.

  python3 tools/make-ads.py RECORDINGS_DIR OUT_DIR [future|trailer] [--preview]

All music and sound here is original, synthesized below. To use a song from TikTok's library, add it in
TikTok when posting (that's licensed); the cuts are on a 124 / 96 BPM grid, which most tracks fit.
"""
import math
import os
import subprocess
import sys
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

REC, OUT = sys.argv[1], sys.argv[2]
WHICH = [a for a in sys.argv[3:] if not a.startswith("-")] or ["future", "trailer"]
PREVIEW = "--preview" in sys.argv
W, H, FPS = (540, 960, 30) if PREVIEW else (2160, 3840, 30)
S = W / 2160                                    # everything below is designed at 2160 wide
SR = 48000
FONTS = "/root/mos-build/chroot/usr/share/fonts/truetype/roboto/unhinted"


def font(name, size):
    for p in (f"{FONTS}/RobotoTTF/{name}.ttf", f"{FONTS}/{name}.ttf"):
        if os.path.exists(p):
            return ImageFont.truetype(p, max(8, int(size * S)))
    raise SystemExit("font missing: " + name)


# ------------------------------------------------------------------ easing
def clamp(x, a=0.0, b=1.0):
    return a if x < a else b if x > b else x


def bez(x1, y1, x2, y2):
    def f(t):
        t = clamp(t)
        lo, hi = 0.0, 1.0
        for _ in range(28):
            m = (lo + hi) / 2
            x = 3 * (1 - m) ** 2 * m * x1 + 3 * (1 - m) * m * m * x2 + m ** 3
            lo, hi = (m, hi) if x < t else (lo, m)
        m = (lo + hi) / 2
        return 3 * (1 - m) ** 2 * m * y1 + 3 * (1 - m) * m * m * y2 + m ** 3
    return f


EMPH = bez(0.05, 0.7, 0.1, 1.0)        # Material 3 emphasized decelerate
ACC = bez(0.3, 0.0, 0.8, 0.15)
STD = bez(0.2, 0.0, 0.0, 1.0)


def spring(t, k=9.0, d=5.0):
    """0 -> 1 with a little overshoot."""
    if t <= 0:
        return 0.0
    return 1 - math.exp(-d * t) * math.cos(k * t)


# ------------------------------------------------------------------ footage
class Clip:
    """Frames of a recording, decoded on demand at the size we need (rgb uint8)."""

    def __init__(self, name, w, h, start=0.0, speed=1.0, crop=None):
        self.path = os.path.join(REC, name + ".mp4")
        self.w, self.h, self.start, self.speed = w, h, start, speed
        self.vf = (f"crop={crop[2]}:{crop[3]}:{crop[0]}:{crop[1]}," if crop else "") + f"scale={w}:{h}:flags=lanczos"
        probe = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", self.path],
                               capture_output=True, text=True)
        self.dur = float(probe.stdout.strip() or 0)
        self.proc, self.pos, self.last, self.used = None, -1, None, False

    def close(self):
        if self.proc:
            self.proc.kill()
            self.proc.wait()
        self.proc, self.pos = None, -1

    def frame(self, t):
        """t = seconds since this clip started showing"""
        self.used = True
        src = min(self.dur - 0.05, self.start + t * self.speed)        # t: seconds since the scene began
        idx = max(0, int(src * 30))
        if self.proc is None or idx < self.pos:
            if self.proc:
                self.proc.kill()
            self.proc = subprocess.Popen(["ffmpeg", "-loglevel", "error", "-ss", f"{idx / 30:.3f}", "-i", self.path, "-vf", self.vf, "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                                         stdout=subprocess.PIPE)
            self.pos = idx - 1
        while self.pos < idx:
            raw = self.proc.stdout.read(self.w * self.h * 3)
            if len(raw) < self.w * self.h * 3:
                break
            self.last = np.frombuffer(raw, np.uint8).reshape(self.h, self.w, 3)
            self.pos += 1
        return self.last if self.last is not None else np.zeros((self.h, self.w, 3), np.uint8)


def rounded_mask(w, h, r):
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, w - 1, h - 1], radius=r, fill=255)
    return m


# ------------------------------------------------------------------ drawing helpers (numpy canvas, float32 0..1)
YY, XX = np.mgrid[0:H, 0:W].astype(np.float32)


def hexrgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)


def blob(canvas, cx, cy, r, color, a):
    """soft light orb"""
    x0, x1 = int(max(0, cx - 2 * r)), int(min(W, cx + 2 * r))
    y0, y1 = int(max(0, cy - 2 * r)), int(min(H, cy + 2 * r))
    if x1 <= x0 or y1 <= y0:
        return
    d2 = ((XX[y0:y1, x0:x1] - cx) ** 2 + (YY[y0:y1, x0:x1] - cy) ** 2) / (r * r)
    k = (np.exp(-d2 * 1.6) * a)[..., None]
    canvas[y0:y1, x0:x1] = canvas[y0:y1, x0:x1] * (1 - k) + color * k


def paste(canvas, img, x, y, alpha=1.0):
    """img: PIL RGBA or numpy rgb; x,y top-left (may be off-canvas)"""
    if isinstance(img, Image.Image):
        a = np.asarray(img, np.float32) / 255
        rgb, al = a[..., :3], a[..., 3:4] * alpha
    else:
        rgb, al = img.astype(np.float32) / 255, np.full(img.shape[:2] + (1,), alpha, np.float32)
    h, w = rgb.shape[:2]
    x, y = int(round(x)), int(round(y))
    cx0, cy0, cx1, cy1 = max(0, x), max(0, y), min(W, x + w), min(H, y + h)
    if cx1 <= cx0 or cy1 <= cy0:
        return
    sx0, sy0 = cx0 - x, cy0 - y
    sub = rgb[sy0:sy0 + cy1 - cy0, sx0:sx0 + cx1 - cx0]
    sa = al[sy0:sy0 + cy1 - cy0, sx0:sx0 + cx1 - cx0]
    canvas[cy0:cy1, cx0:cx1] = canvas[cy0:cy1, cx0:cx1] * (1 - sa) + sub * sa


TEXT_CACHE = {}


def text_img(s, f, fill=(255, 255, 255), gradient=None, track=0, shadow=0):
    key = (s, id(f), fill, tuple(gradient or ()), track, shadow)
    if key in TEXT_CACHE:
        return TEXT_CACHE[key]
    pad = int(60 * S)
    lines = s.split("\n")
    asc, desc = f.getmetrics()
    lh = int((asc + desc) * 1.02)
    widths = [sum(f.getlength(c) for c in ln) + track * S * max(0, len(ln) - 1) for ln in lines]
    w, h = int(max(widths)) + 2 * pad, lh * len(lines) + 2 * pad
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    for i, ln in enumerate(lines):
        x = pad + (max(widths) - widths[i]) / 2
        for c in ln:
            d.text((x, pad + i * lh), c, font=f, fill=255)
            x += f.getlength(c) + track * S
    if gradient:
        g = np.linspace(0, 1, w, dtype=np.float32)[None, :, None]
        a, b = hexrgb(gradient[0]), hexrgb(gradient[1])
        col = ((a * (1 - g) + b * g) * 255).astype(np.uint8).repeat(h, 0)
        im = Image.fromarray(np.dstack([col, np.asarray(m)[..., None]]), "RGBA")
    else:
        im = Image.new("RGBA", (w, h), fill + (0,))
        im.putalpha(m)
    if shadow:
        sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        sh.putalpha(m.filter(ImageFilter.GaussianBlur(shadow * S)).point(lambda v: v * 0.6))
        sh.alpha_composite(im)
        im = sh
    TEXT_CACHE[key] = im
    return im


def write_wav(path, x):
    x = np.clip(x / max(1e-9, np.abs(x).max()) * 0.92, -1, 1)
    with wave.open(path, "wb") as wv:
        wv.setnchannels(2)
        wv.setsampwidth(2)
        wv.setframerate(SR)
        wv.writeframes((x * 32767).astype("<i2").tobytes())


# ------------------------------------------------------------------ music (original)
def env(n, a, d, s, r, hold):
    t = np.arange(n) / SR
    e = np.where(t < a, t / max(a, 1e-4), np.where(t < a + d, 1 - (1 - s) * (t - a) / max(d, 1e-4), s))
    return e * np.where(t < hold, 1, np.exp(-(t - hold) / max(r, 1e-4)))


def saw(f, n, phase=0.0):
    t = np.arange(n) / SR
    return 2 * ((t * f + phase) % 1) - 1


def lowpass(x, cut):
    a = math.exp(-2 * math.pi * cut / SR)
    y = np.empty_like(x)
    acc = 0.0
    # simple one-pole, vectorised in blocks via cumulative filter
    from itertools import accumulate
    return np.fromiter(accumulate(x * (1 - a), lambda p, v: p * a + v), np.float64, len(x))


def note(m):
    return 440 * 2 ** ((m - 69) / 12)


def mix_at(buf, x, t, gain=1.0, pan=0.0):
    i = int(t * SR)
    if i >= len(buf):
        return
    x = x[: len(buf) - i]
    buf[i:i + len(x), 0] += x * gain * (1 - max(0, pan))
    buf[i:i + len(x), 1] += x * gain * (1 + min(0, pan))


def kick(n=int(0.45 * SR)):
    t = np.arange(n) / SR
    f = 46 + 120 * np.exp(-t * 32)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7.5)


def snare(n=int(0.3 * SR)):
    t = np.arange(n) / SR
    rng = np.random.default_rng(3)
    return (rng.standard_normal(n) * 0.6 * np.exp(-t * 16) + np.sin(2 * np.pi * 190 * t) * np.exp(-t * 22) * 0.5)


def hat(n=int(0.08 * SR)):
    rng = np.random.default_rng(5)
    x = rng.standard_normal(n)
    x = x - np.concatenate([[0], x[:-1]])
    return x * np.exp(-np.arange(n) / SR * 60) * 0.25


def swell(dur, up=True):
    n = int(dur * SR)
    rng = np.random.default_rng(7)
    t = np.linspace(0, 1, n)
    x = rng.standard_normal(n)
    x = lowpass(x, 3000) * (t ** 2 if up else (1 - t) ** 2)
    return x * 0.6


def music_future(dur, cuts):
    bpm = 124
    beat = 60 / bpm
    buf = np.zeros((int(dur * SR) + SR, 2))
    chords = [[57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62]]     # Am F C G
    bass = [45, 41, 36, 43]
    bars = int(dur / (4 * beat)) + 1
    pad_len = int(4 * beat * SR)
    for b in range(bars):
        t0 = b * 4 * beat
        ch = chords[b % 4]
        pad = sum(saw(note(m) * dt, pad_len, ph) for m in ch for dt, ph in ((1.0, 0), (1.006, 0.3), (0.994, 0.7)))
        pad = lowpass(pad, 900 + 500 * math.sin(b)) * env(pad_len, 0.4, 0.5, 0.8, 0.6, 4 * beat - 0.3) * 0.08
        mix_at(buf, pad, t0, pan=0.0)
        for i in range(16):                                   # arpeggio, 16ths
            m = ch[i % 3] + 12 * (1 + (i // 3) % 2)
            n = int(0.12 * SR)
            p = lowpass(saw(note(m), n), 2500) * env(n, 0.002, 0.08, 0.2, 0.05, 0.06) * 0.12
            mix_at(buf, p, t0 + i * beat / 4, pan=0.35 if i % 2 else -0.35)
        if t0 >= 2 * beat:                                     # drums come in after the intro
            for k in range(4):
                mix_at(buf, kick(), t0 + k * beat, 0.9)
                mix_at(buf, hat(), t0 + k * beat + beat / 2, 0.8, 0.2)
                if k % 2:
                    mix_at(buf, snare(), t0 + k * beat, 0.45)
            for k in range(8):
                n = int(beat / 2 * SR)
                bs = np.sin(2 * np.pi * note(bass[b % 4]) * np.arange(n) / SR)
                bs += 0.3 * lowpass(saw(note(bass[b % 4]), n), 400)
                mix_at(buf, bs * env(n, 0.005, 0.1, 0.7, 0.05, beat / 2 - 0.05) * 0.35, t0 + k * beat / 2)
    for c in cuts[1:]:                                         # whoosh into each cut, hit on it
        mix_at(buf, swell(0.45), c - 0.45, 0.35)
    end = cuts[-1]
    mix_at(buf, kick() * 1.4, end, 1.0)
    buf[int(end * SR):] *= np.linspace(1, 0.6, len(buf) - int(end * SR))[:, None]
    fade = int(0.8 * SR)
    buf[int(dur * SR) - fade:int(dur * SR)] *= np.linspace(1, 0, fade)[:, None]
    return buf[: int(dur * SR)]


def braam(dur=2.2, root=36):
    n = int(dur * SR)
    x = sum(saw(note(root + o) * dt, n, ph) for o in (0, 12, 19) for dt, ph in ((1, 0), (1.004, 0.4), (0.996, 0.8)))
    t = np.arange(n) / SR
    cut = 300 + 1600 * np.exp(-t * 2.2)
    y = np.empty(n)
    a = 0.0
    for i0 in range(0, n, 512):                               # filter sweep, block-wise
        aa = math.exp(-2 * math.pi * cut[i0] / SR)
        seg = x[i0:i0 + 512]
        from itertools import accumulate
        out = np.fromiter(accumulate(seg * (1 - aa), lambda p, v: p * aa + v, initial=a), np.float64, len(seg) + 1)[1:]
        y[i0:i0 + len(seg)] = out
        a = out[-1] if len(out) else a
    return y * env(n, 0.02, 0.3, 0.7, 0.8, dur - 0.9) * 0.18


def stab(m, glide=2.0, dur=0.55):
    """a bright brass-like stab whose pitch scoops up"""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = note(m) * 2 ** ((-glide * np.exp(-t * 18)) / 12)
    ph = np.cumsum(f) / SR
    x = sum((2 * ((ph * k) % 1) - 1) / k for k in (1, 1.005, 0.995))
    return lowpass(x, 2600) * env(n, 0.01, 0.12, 0.6, 0.18, dur - 0.2) * 0.22


def music_trailer(dur, hits):
    buf = np.zeros((int(dur * SR) + SR, 2))
    drone = lowpass(saw(note(31), int(dur * SR)) + saw(note(31) * 1.003, int(dur * SR)), 220) * 0.12
    drone *= np.minimum(1, np.arange(len(drone)) / (2 * SR))
    mix_at(buf, drone, 0)
    for i, h in enumerate(hits):
        mix_at(buf, braam(2.0, 36 if i % 2 == 0 else 34), h, 1.0)
        mix_at(buf, kick() * 1.3, h, 1.0)
    beat = 60 / 96
    t = hits[0]
    k = 0
    while t < hits[-1] - beat:                                 # pulse after the first hit
        mix_at(buf, kick() * 0.5, t, 0.6)
        if k % 2:
            mix_at(buf, snare() * 0.5, t, 0.35)
        t += beat
        k += 1
    for i, h in enumerate(hits[1:-1]):                         # the two-note stab before each title
        mix_at(buf, stab(64 + (i % 2) * 3, 3.0), h - 1.0, 0.9, -0.2)
        mix_at(buf, stab(69 + (i % 2) * 3, 2.0), h - 0.55, 0.9, 0.2)
    mix_at(buf, swell(2.4), hits[-1] - 2.4, 0.5)
    mix_at(buf, braam(3.4, 33) * 1.4, hits[-1], 1.0)
    fade = int(1.2 * SR)
    buf[int(dur * SR) - fade:int(dur * SR)] *= np.linspace(1, 0, fade)[:, None]
    return buf[: int(dur * SR)]


# ------------------------------------------------------------------ ad 1: futuristic, Google-style
FUTURE = [  # (start, clip, words, accent words, clip start, speed, crop x,y,w,h in the 2560x1440 recording)
    (2.6, "04-colors", "Your wallpaper.\nYour colors.", ("#D0BCFF", "#7FD1C7"), 2.6, 3.4, (0, 0, 1900, 1440)),
    (6.0, "01-launcher", "Material You 3.\nEverywhere.", ("#EFB8C8", "#D0BCFF"), 2.2, 0.9, (0, 0, 1820, 1440)),
    (8.6, "03-widgets", "Widgets that\nmatch your vibe.", ("#A8C7FA", "#D0BCFF"), 0.5, 1.0, (0, 0, 1900, 1440)),
    (11.0, "02-controlcentre", "Everything,\none tap away.", ("#7FD1C7", "#A8C7FA"), 2.3, 1.0, (1440, 160, 1120, 1280)),
    (13.4, "06-terminal", "A terminal\nyou can tune.", ("#9CD49F", "#D0BCFF"), 3.2, 2.4, (0, 0, 2320, 1440)),
    (16.2, "10-lock", "Locked.\nIn style.", ("#D0BCFF", "#EFB8C8"), 0.8, 1.5, (440, 0, 1680, 1440)),
    (18.4, "11-charging", "Plug in.\nFeel it.", ("#FFD580", "#EFB8C8"), 0.9, 0.75, (560, 180, 1300, 1120)),
    (20.4, "12-taskbar", "Your taskbar.\nYour rules.", ("#A8C7FA", "#7FD1C7"), 10.2, 3.6, (0, 0, 2560, 1440)),
    (23.0, "08-settings", "Android apps.\nRoot included.", ("#9CD49F", "#7FD1C7"), 13.5, 0.8, (0, 0, 2300, 1440)),
    (25.0, "13-update", "Signed updates.\nOver the air.", ("#D0BCFF", "#A8C7FA"), 4.3, 0.75, (1300, 560, 1260, 880)),
]
FUTURE_END, FUTURE_DUR = 27.0, 30.0


def frame_future(t, clips, canvas):
    canvas[:] = hexrgb("#0B0A10")
    # moving light orbs
    for i, (col, r) in enumerate((("#6F43C0", 1300), ("#1D7A73", 1100), ("#A63D6A", 1000), ("#3456A8", 900))):
        ang = t * (0.25 + 0.07 * i) + i * 1.7
        blob(canvas, (1080 + 900 * math.cos(ang)) * S, (1920 + 1500 * math.sin(ang * 0.8)) * S, r * S, hexrgb(col), 0.55)
    # perspective grid floor
    g = 0.06
    horizon = 2600 * S
    for k in range(12):
        z = ((k + (t * 1.3) % 1) / 12) ** 2
        y = int(horizon + z * (H - horizon))
        if 0 <= y < H:
            canvas[y:y + max(1, int(3 * S))] += g * (0.4 + z)
    for k in range(-8, 9):
        x0 = W / 2 + k * 60 * S
        x1 = W / 2 + k * 600 * S
        for yy in range(int(horizon), H, max(1, int(6 * S))):
            u = (yy - horizon) / (H - horizon)
            xx = int(x0 + (x1 - x0) * u)
            if 0 <= xx < W:
                canvas[yy, xx:xx + max(1, int(3 * S))] += g * u
    if t < 2.6:
        logo(canvas, t, 2.6, big=True)
        return
    if t >= FUTURE_END:
        logo(canvas, t - FUTURE_END, FUTURE_DUR - FUTURE_END, big=False)
        return
    i = max(k for k, sc in enumerate(FUTURE) if sc[0] <= t)
    start, name, words, acc, cs, sp, crop = FUTURE[i]
    end = FUTURE[i + 1][0] if i + 1 < len(FUTURE) else FUTURE_END
    lt, dur = t - start, end - start
    # device frame: rises in, drifts, slides out
    clip = clips[name]
    fw, fh = clip.w, clip.h
    img = Image.fromarray(clip.frame(lt))
    p_in, p_out = EMPH(lt / 0.55), ACC(clamp((lt - (dur - 0.3)) / 0.3))
    sc = 0.86 + 0.14 * p_in + 0.03 * (lt / dur)
    w2, h2 = int(fw * sc), int(fh * sc)
    img = img.resize((w2, h2), Image.BILINEAR)
    r = int(56 * S * sc)
    glow = Image.new("RGBA", (w2 + int(120 * S), h2 + int(120 * S)), (0, 0, 0, 0))
    gm = rounded_mask(w2, h2, r)
    a1, a2 = hexrgb(acc[0]), hexrgb(acc[1])
    mixc = tuple(int(255 * v) for v in (a1 * (0.5 + 0.5 * math.sin(t * 3)) + a2 * (0.5 - 0.5 * math.sin(t * 3))))
    gl = Image.new("L", glow.size, 0)
    gl.paste(gm, (int(60 * S), int(60 * S)))
    gl = gl.filter(ImageFilter.GaussianBlur(28 * S)).point(lambda v: v * 0.75)
    glow = Image.new("RGBA", glow.size, mixc + (0,))
    glow.putalpha(gl)
    x = (W - w2) / 2 - (1 - p_in) * 0 + p_out * -W * 0.6
    y = 1840 * S + (1 - p_in) * 500 * S - h2 / 2 + 300 * S
    paste(canvas, glow, x - 60 * S, y - 60 * S, 0.9 * (1 - p_out))
    frame = img.convert("RGBA")
    frame.putalpha(gm)
    paste(canvas, frame, x, y, 1 - p_out)
    # sweep of light across the frame on entry
    if lt < 0.9:
        sx = int(x + (lt / 0.9) * (w2 + 400 * S) - 200 * S)
        blob(canvas, sx, y + h2 / 2, 260 * S, np.array([1, 1, 1], np.float32), 0.15 * (1 - lt / 0.9))
    # headline: lines rise in, one after the other
    f = font("Roboto-Black", 190)
    for li, line in enumerate(words.split("\n")):
        p = EMPH(clamp((lt - 0.08 - li * 0.12) / 0.6))
        im = text_img(line, f, gradient=acc if li == 1 else None, shadow=30)
        paste(canvas, im, (W - im.width) / 2 + p_out * -W * 0.5, 420 * S + li * 230 * S + (1 - p) * 140 * S, p * (1 - p_out))
    # small chapter counter
    tag = text_img(f"{i + 1:02d} / {len(FUTURE):02d}   MATERIAL OS", font("Roboto-Medium", 46), fill=(200, 196, 210), track=10)
    paste(canvas, tag, (W - tag.width) / 2, 3460 * S, 0.8 * EMPH(lt / 0.4) * (1 - p_out))


def logo(canvas, lt, dur, big):
    cx, cy = W / 2, (1650 if big else 1500) * S
    p = spring(lt * 1.6, 8, 4.5)
    size = 520 * S * p
    rad = (0.28 + 0.22 * (0.5 + 0.5 * math.sin(lt * 4))) * size
    if size > 4:
        glow = Image.new("RGBA", (int(size * 2), int(size * 2)), (0, 0, 0, 0))
        m = Image.new("L", glow.size, 0)
        ImageDraw.Draw(m).rounded_rectangle([size / 2, size / 2, size * 1.5, size * 1.5], radius=rad, fill=255)
        glow = Image.new("RGBA", glow.size, (208, 188, 255, 0))
        glow.putalpha(m.filter(ImageFilter.GaussianBlur(60 * S)).point(lambda v: v * 0.8))
        paste(canvas, glow, cx - size, cy - size)
        tile = Image.new("RGBA", (int(size), int(size)), (208, 188, 255, 255))
        tile.putalpha(rounded_mask(int(size), int(size), int(rad)))
        ImageDraw.Draw(tile).text((size / 2, size / 2), "M", font=font("Roboto-Black", 330 * p), fill=(56, 30, 114, 255), anchor="mm")
        paste(canvas, tile, cx - size / 2, cy - size / 2)
    q = EMPH(clamp((lt - 0.5) / 0.7))
    word = text_img("Material OS", font("Roboto-Black", 220), shadow=30)
    paste(canvas, word, (W - word.width) / 2, cy + 330 * S + (1 - q) * 120 * S, q)
    q2 = EMPH(clamp((lt - 0.9) / 0.7))
    sub = text_img("The OS that wears your colors." if big else "Free. Open source. Yours.", font("Roboto-Regular", 92),
                   gradient=("#D0BCFF", "#7FD1C7"))
    paste(canvas, sub, (W - sub.width) / 2, cy + 600 * S + (1 - q2) * 80 * S, q2)
    if not big:
        q3 = EMPH(clamp((lt - 1.3) / 0.6))
        pill_w, pill_h = int(1500 * S), int(190 * S)
        pill = Image.new("RGBA", (pill_w, pill_h), (208, 188, 255, 255))
        pill.putalpha(rounded_mask(pill_w, pill_h, pill_h // 2))
        ImageDraw.Draw(pill).text((pill_w / 2, pill_h / 2), "Download on GitHub", font=font("Roboto-Bold", 84), fill=(56, 30, 114, 255), anchor="mm")
        paste(canvas, pill, (W - pill_w) / 2, cy + 900 * S + (1 - q3) * 80 * S, q3)
        url = text_img("github.com/yassincarla0009-wq/MaterialOS", font("Roboto-Medium", 58), fill=(202, 196, 208))
        paste(canvas, url, (W - url.width) / 2, cy + 1150 * S, q3)


# ------------------------------------------------------------------ ad 2: cinematic trailer
TRAILER = [  # (start, kind, payload)
    (0.0, "card", "A MATERIAL OS FILM"),
    # clip, start in it, speed, where to look across the screen (0 = left edge, 1 = right edge)
    (2.5, "clip", ("06-terminal", 3.0, 2.0, 0.3)),
    (5.0, "title", "YOUR COLORS"),
    (6.4, "clip", ("04-colors", 2.6, 3.4, 0.35)),
    (9.0, "title", "YOUR RULES"),
    (10.4, "clip", ("08-settings", 6.95, 0.3, 0.42)),
    (13.0, "title", "NO LIMITS"),
    (14.4, "clip", ("03-widgets", 0.5, 0.8, 0.12)),
    (16.4, "clip", ("10-lock", 0.6, 1.4, 0.5)),
    (18.4, "clip", ("07-alttab", 2.5, 1.0, 0.5)),
    (20.4, "final", "MATERIAL OS"),
]
TRAILER_DUR = 26.0
HITS = [2.5, 5.0, 9.0, 13.0, 20.4]
SUNSET = ("#FF9E5A", "#E5458A")


def grade(rgb, t):
    """golden-hour look: warm, contrasty, vignette, grain"""
    x = rgb.astype(np.float32) / 255
    x = np.clip((x - 0.5) * 1.15 + 0.5, 0, 1)
    warm = np.array([1.12, 0.96, 0.86], np.float32)
    x = x * warm + np.array([0.05, 0.0, 0.03], np.float32)
    return np.clip(x, 0, 1)


VIGNETTE = None


def frame_trailer(t, clips, canvas):
    global VIGNETTE
    if VIGNETTE is None:
        d = ((XX - W / 2) / (W * 0.75)) ** 2 + ((YY - H / 2) / (H * 0.7)) ** 2
        VIGNETTE = np.clip(1 - d * 0.55, 0.25, 1)[..., None]
    canvas[:] = 0
    i = max(k for k, sc in enumerate(TRAILER) if sc[0] <= t)
    start, kind, payload = TRAILER[i]
    end = TRAILER[i + 1][0] if i + 1 < len(TRAILER) else TRAILER_DUR
    lt, dur = t - start, end - start
    bar = int(560 * S)                                          # letterbox
    if kind == "clip":
        name, cs, sp, focus = payload
        c = clips[name + str(start)]
        img = c.frame(lt)
        zoom = 1.0 + 0.08 * (lt / dur)                          # slow push-in
        ph = H - 2 * bar
        pw = int(ph * img.shape[1] / img.shape[0])
        im = Image.fromarray(img).resize((int(pw * zoom), int(ph * zoom)), Image.BILINEAR)
        g = grade(np.asarray(im), t)
        off = (i % 2 * 2 - 1) * 0.12 * (lt / dur)               # gentle pan
        x = (W - g.shape[1]) * focus + off * W
        sub = (g * 255).astype(np.uint8)
        paste(canvas, sub, x, bar + (ph - g.shape[0]) / 2)
        fade = min(1, lt / 0.25, (dur - lt) / 0.25)
        canvas *= fade
    elif kind in ("card", "title"):
        f = font("RobotoCondensed-Bold", 170 if kind == "title" else 70)
        im = text_img(payload, f, gradient=SUNSET if kind == "title" else None, fill=(235, 225, 210), track=40 if kind == "title" else 30)
        p = clamp(lt / 0.5) * clamp((dur - lt) / 0.4)
        sc = 1.0 + 0.06 * (lt / dur)
        im2 = im.resize((int(im.width * sc), int(im.height * sc)), Image.BILINEAR)
        paste(canvas, im2, (W - im2.width) / 2, (H - im2.height) / 2, p)
    elif kind == "final":
        for k in range(3):
            blob(canvas, W * (0.3 + 0.2 * k), H * 0.55, 900 * S, hexrgb(("#FF9E5A", "#E5458A", "#7A3DB8")[k]), 0.35 * clamp(lt / 1.5))
        p = spring(lt * 1.2, 6, 4)
        f = font("RobotoCondensed-Bold", 300)
        im = text_img(payload, f, gradient=SUNSET, track=30, shadow=40)
        sc = 0.8 + 0.2 * p
        im2 = im.resize((max(1, int(im.width * sc)), max(1, int(im.height * sc))), Image.BILINEAR)
        paste(canvas, im2, (W - im2.width) / 2, H * 0.42 - im2.height / 2, clamp(lt / 0.3))
        for k, (line, size, at) in enumerate((("THE OS THAT WEARS YOUR COLORS", 64, 1.2), ("FREE DOWNLOAD  ·  GITHUB", 74, 2.2))):
            q = EMPH(clamp((lt - at) / 0.8))
            tl = text_img(line, font("RobotoCondensed-Bold", size), fill=(240, 225, 215), track=24)
            paste(canvas, tl, (W - tl.width) / 2, H * 0.52 + k * 160 * S + (1 - q) * 60 * S, q)
        q = EMPH(clamp((lt - 3.0) / 0.8))
        url = text_img("github.com/yassincarla0009-wq/MaterialOS", font("Roboto-Medium", 56), fill=(210, 200, 200))
        paste(canvas, url, (W - url.width) / 2, H * 0.62, q)
    canvas *= VIGNETTE
    rng = np.random.default_rng(int(t * 30))
    canvas += (rng.standard_normal((H // 4, W // 4, 1)).astype(np.float32).repeat(4, 0).repeat(4, 1) * 0.025)
    canvas[:bar] = 0
    canvas[H - bar:] = 0
    # flash on every hit
    for h in HITS:
        if 0 <= t - h < 0.12:
            canvas += 0.5 * (1 - (t - h) / 0.12)


# ------------------------------------------------------------------ render
def render(name, dur, frame_fn, clip_names, audio):
    os.makedirs(OUT, exist_ok=True)
    wav = os.path.join(OUT, f".{name}.wav")
    write_wav(wav, audio)
    out = os.path.join(OUT, f"{name}.mp4")
    enc = subprocess.Popen(["ffmpeg", "-loglevel", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS),
                            "-i", "-", "-i", wav, "-c:v", "libx264", "-preset", "fast" if PREVIEW else "medium", "-crf", "18",
                            "-profile:v", "high", "-pix_fmt", "yuv420p", "-movflags", "+faststart", "-c:a", "aac", "-b:a", "256k",
                            "-shortest", out], stdin=subprocess.PIPE)
    clips = {}
    if frame_fn is frame_future:
        for st, name, w_, a_, cs, sp, crop in FUTURE:
            fw = int(1900 * S)
            fh = int(min(2050 * S, fw * crop[3] / crop[2]))
            fw = int(fh * crop[2] / crop[3]) if fh == int(2050 * S) else fw
            clips[name] = Clip(name, fw // 2 * 2, fh // 2 * 2, cs, sp, crop)
    else:
        ph = int((H - 2 * 560 * S) * 1.08) // 2 * 2
        for st, kind, pl in TRAILER:
            if kind == "clip":
                clips[pl[0] + str(st)] = Clip(pl[0], int(ph * 2560 / 1440) // 2 * 2, ph, pl[1], pl[2])
    canvas = np.zeros((H, W, 3), np.float32)
    n = int(dur * FPS)
    for k in range(n):
        frame_fn(k / FPS, clips, canvas)
        for c in clips.values():  # a decoder whose scene is over is closed, so they don't pile up in memory
            if not c.used:
                c.close()
            c.used = False
        enc.stdin.write((np.clip(canvas, 0, 1) * 255).astype(np.uint8).tobytes())
        if k % 90 == 0:
            print(f"  {name}: {k / FPS:5.1f}s / {dur:.0f}s", flush=True)
    for c in clips.values():
        c.close()
    enc.stdin.close()
    if enc.wait() != 0:
        sys.exit(f"encoder failed for {name}")
    os.remove(wav)
    print("wrote", out)


if "future" in WHICH:
    cuts = [0.0] + [s[0] for s in FUTURE] + [FUTURE_END]
    render("Material OS - Future", FUTURE_DUR, frame_future, [s[1] for s in FUTURE], music_future(FUTURE_DUR, cuts))
if "trailer" in WHICH:
    render("Material OS - Trailer", TRAILER_DUR, frame_trailer, sorted({p[0] for s, k, p in TRAILER if k == "clip"}),
           music_trailer(TRAILER_DUR, HITS))
