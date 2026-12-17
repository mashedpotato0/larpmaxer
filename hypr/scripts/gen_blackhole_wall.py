#!/usr/bin/env python3
"""procedural black hole wallpaper: gargantua-style lensed disk and warped starfield."""

import numpy as np
from PIL import Image, ImageFilter

import wall_common


def fbm_disk(r, a, seed=11):
    v = np.zeros_like(r)
    amp = 0.55
    fr, fa = 9.0, 3.0
    for i in range(5):
        ph = seed * (i + 1) * 1.17
        v += amp * (0.5 + 0.5 * np.sin(r * fr + np.sin(a * fa - r * 4.5 + ph) * 1.8))
        fr *= 1.85
        fa *= 1.4
        amp *= 0.48
    return v


def stops(v, table):
    pos = [p for p, _ in table]
    return np.stack([np.interp(v, pos, [c[i] for _, c in table]) for i in range(3)], -1)


def render(w, h, mode):
    rng = np.random.default_rng(42)
    R = h * 0.125
    cx, cy = w * 0.52, h * 0.50
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = xx - cx, yy - cy
    tilt = -0.17
    x = dx * np.cos(tilt) + dy * np.sin(tilt)
    y = -dx * np.sin(tilt) + dy * np.cos(tilt)
    r = np.hypot(x, y)
    rn = r / R
    theta = np.arctan2(y, x)

    def disk_plane(px, py):
        d = np.hypot(px, py) / R
        a = np.arctan2(py, px)
        swirl = a + 6.5 / (d + 0.55)
        inner = np.clip((d - 1.10) / 0.16, 0, 1)
        # softer exponential outer decay so the disk fades out well before the screen edges
        outer = np.exp(-np.clip(d - 1.25, 0, None) / 1.35) * np.exp(-((d / 4.2) ** 2))
        turb = fbm_disk(d, swirl, seed=11)
        doppler = np.clip(1.0 - 0.65 * (px / (np.hypot(px, py) + R * 0.25)), 0.18, 1.65)
        return inner * outer * (0.28 + 1.05 * turb) * doppler

    front_mask = np.clip((y + R * 0.03) / (R * 0.10), 0, 1)
    front = disk_plane(x, y / 0.14) * front_mask

    top_arch = np.exp(-(((rn - 1.36) / 0.34) ** 2)) * np.clip(-np.sin(theta) + 0.12, 0, 1) ** 1.15
    bot_arch = np.exp(-(((rn - 1.22) / 0.20) ** 2)) * np.clip(np.sin(theta) + 0.05, 0, 1) ** 1.25 * 0.72
    arch_turb = fbm_disk(rn * 1.7, theta + 3.2 / (rn + 0.35), seed=23)
    arch_doppler = np.clip(1.0 - 0.60 * np.cos(theta), 0.22, 1.55)
    lens = (top_arch + bot_arch) * (0.30 + 0.95 * arch_turb) * arch_doppler

    ring = np.exp(-(((rn - 1.02) / 0.013) ** 2)) * 1.45
    ring2 = np.exp(-(((rn - 1.09) / 0.045) ** 2)) * 0.45

    # smooth edge fade so nothing ever touches the canvas border abruptly
    edge_x = np.clip(np.minimum(xx, w - 1 - xx) / (w * 0.08), 0, 1)
    edge_y = np.clip(np.minimum(yy, h - 1 - yy) / (h * 0.08), 0, 1)
    edge_fade = edge_x * edge_y

    shadow = np.clip((r - R) / 1.8, 0, 1)
    glow = np.clip(((lens + ring + ring2) * shadow + front * 1.35) * edge_fade, 0, 1.75)

    stars = np.zeros((h, w, 3), np.float32)
    n = w * h // 650
    for _ in range(n):
        sx = rng.uniform(0, w)
        sy = rng.uniform(0, h)
        sdx, sdy = sx - cx, sy - cy
        sr = np.hypot(sdx, sdy)
        if sr < R * 1.05:
            continue
        push = 1.0 + 0.55 * (R / (sr + 1.0)) ** 2
        px = int(np.clip(cx + sdx * push, 5, w - 6))
        py = int(np.clip(cy + sdy * push, 5, h - 6))
        lum = float(rng.random() ** 3.4)
        tint = float(rng.uniform(-1, 1))
        col = np.array([0.85 + 0.15 * tint, 0.91, 1.0 - 0.15 * tint], np.float32)
        stars[py, px] = np.maximum(stars[py, px], col * lum)
        if lum > 0.72:
            for d_off in range(1, 5):
                fade = lum * (1.0 - d_off / 5.0) * 0.55
                stars[py, px + d_off] = np.maximum(stars[py, px + d_off], col * fade)
                stars[py, px - d_off] = np.maximum(stars[py, px - d_off], col * fade)
                stars[py + d_off, px] = np.maximum(stars[py + d_off, px], col * fade)
                stars[py - d_off, px] = np.maximum(stars[py - d_off, px], col * fade)

    nebula = (
        np.exp(-(((xx - w * 0.18) / (w * 0.42)) ** 2 + ((yy - h * 0.80) / (h * 0.44)) ** 2))
        + 0.45 * np.exp(-(((xx - w * 0.88) / (w * 0.28)) ** 2 + ((yy - h * 0.16) / (h * 0.34)) ** 2))
    )

    if mode == "dark":
        bg = np.array([3, 3, 9], np.float32) + nebula[..., None] * np.array([18, 8, 36])
        img = bg + stars * shadow[..., None] * 245.0
        hot = stops(glow, [
            (0.0,  (0, 0, 0)),
            (0.18, (48, 12, 28)),
            (0.42, (158, 42, 18)),
            (0.70, (242, 128, 34)),
            (1.00, (255, 210, 128)),
            (1.45, (255, 248, 232)),
        ])
        img = img * shadow[..., None] + hot
        out = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")

        a = np.asarray(out, np.float32)
        b1 = np.asarray(out.filter(ImageFilter.GaussianBlur(max(3, h // 140))), np.float32) * 0.42
        b2 = np.asarray(out.filter(ImageFilter.GaussianBlur(max(9, h // 48))), np.float32) * 0.36
        mask = shadow[..., None] * 0.88 + 0.12
        bloom = (b1 + b2) * mask
        res = 255 - (255 - a) * (255 - np.clip(bloom, 0, 255)) / 255
        return Image.fromarray(np.clip(res, 0, 255).astype(np.uint8), "RGB")

    bg = np.array([242, 240, 236], np.float32) - nebula[..., None] * np.array([14, 14, 10])
    img = bg - np.mean(stars, axis=-1, keepdims=True) * np.array([130, 130, 125])
    ink = stops(glow, [
        (0.0,  (242, 240, 236)),
        (0.25, (195, 168, 148)),
        (0.58, (112, 74, 58)),
        (1.05, (42, 26, 22)),
        (1.50, (14, 10, 12)),
    ])
    k = np.clip(glow * 1.85, 0, 1)[..., None]
    img = img * (1 - k) + ink * k
    core = (1 - np.clip(shadow + np.clip(front - 0.18, 0, 1) * 3.0, 0, 1))[..., None]
    img = img * (1 - core) + np.array([16, 14, 20]) * core
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")


if __name__ == "__main__":
    wall_common.run("blackhole", render, __doc__)
