#!/usr/bin/env python3
"""Procedural black hole wallpaper: lensed accretion disk, photon ring and starfield."""

import numpy as np
from PIL import Image, ImageFilter

import wall_common


def render(w, h, mode):
    rng = np.random.default_rng(17)
    R = h * 0.15                                   # shadow radius
    cx, cy = w * 0.62, h * 0.48
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    x, y = xx - cx, yy - cy
    tilt = -0.16
    x, y = x * np.cos(tilt) + y * np.sin(tilt), -x * np.sin(tilt) + y * np.cos(tilt)
    r = np.hypot(x, y)
    theta = np.arctan2(y, x)

    def disk(dx, dy):
        """Brightness of the flat disk at plane coordinates (dx, dy), with swirling streaks."""
        d = np.hypot(dx, dy) / R
        a = np.arctan2(dy, dx)
        body = np.clip((d - 1.35) / 0.25, 0, 1) * np.exp(-np.clip(d - 1.6, 0, None) / 1.1)
        streak = 0.62 + 0.2 * np.sin(d * 17 + 2 * np.sin(a * 2 + d)) + 0.18 * np.sin(d * 43 - a * 3)
        doppler = 1.0 - 0.45 * dx / (np.hypot(dx, dy) + 1)
        return body * streak * doppler

    front = disk(x, y / 0.19) * np.clip(y / (R * 0.06) + 0.5, 0, 1)
    # far side of the disk, bent up and over the shadow by gravity
    band = np.exp(-(((r - R * 1.38) / (R * 0.27)) ** 2))
    lens = band * (0.3 + 0.7 * np.clip(-np.sin(theta), 0, 1)) * (0.75 + 0.25 * np.sin(r / R * 40 + theta * 2))
    lens *= 1.0 - 0.45 * np.cos(theta)
    ring = np.exp(-(((r - R * 1.05) / (R * 0.018)) ** 2))

    shadow = np.clip((r - R) / 2.0, 0, 1)          # 0 inside the event horizon
    glow = np.clip((lens + ring * 0.9) * shadow + front * 1.25, 0, 1.6)

    stars = np.zeros((h, w), np.float32)
    n = w * h // 900
    sx, sy = rng.integers(0, w - 1, n), rng.integers(0, h - 1, n)
    stars[sy, sx] = rng.random(n) ** 3
    big = n // 60
    for ox, oy in ((0, 0), (1, 0), (0, 1), (1, 1)):
        stars[sy[:big] + oy, sx[:big] + ox] = 0.85

    nebula = np.exp(-(((xx - w * 0.15) / (w * 0.35)) ** 2 + ((yy - h * 0.85) / (h * 0.4)) ** 2))

    def stops(v, table):
        pos = [p for p, _ in table]
        return np.stack([np.interp(v, pos, [c[i] for _, c in table]) for i in range(3)], -1)

    if mode == "dark":
        bg = np.array([3, 3, 12], np.float32) + nebula[..., None] * np.array([22, 10, 48])
        img = bg + (stars * shadow)[..., None] * np.array([215, 220, 255])
        hot = stops(glow, [(0, (0, 0, 0)), (0.25, (70, 35, 130)), (0.55, (200, 90, 150)),
                           (0.85, (255, 184, 107)), (1.3, (255, 244, 222))])
        img = img * shadow[..., None] + hot
    else:
        bg = np.array([236, 234, 248], np.float32) - nebula[..., None] * np.array([26, 34, 4])
        img = bg - stars[..., None] * np.array([150, 160, 110])
        ink = stops(glow, [(0, (236, 234, 248)), (0.3, (178, 160, 232)), (0.7, (112, 80, 196)),
                           (1.3, (58, 34, 118))])
        k = np.clip(glow * 2.2, 0, 1)[..., None]
        img = img * (1 - k) + ink * k
        hole = (1 - np.clip(shadow + front * 3, 0, 1))[..., None]
        img = img * (1 - hole) + np.array([28, 20, 56]) * hole

    out = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")
    if mode == "dark":
        bloom = np.asarray(out.filter(ImageFilter.GaussianBlur(max(4, h // 90))), np.float32)
        a = np.asarray(out, np.float32)
        bloom *= (shadow[..., None] * 0.8 + 0.2) * 0.45
        out = Image.fromarray((255 - (255 - a) * (255 - bloom) / 255).astype(np.uint8), "RGB")
    return out


if __name__ == "__main__":
    wall_common.run("blackhole", render, __doc__)
