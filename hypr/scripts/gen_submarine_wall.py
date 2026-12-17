#!/usr/bin/env python3
"""procedural deep-sea wallpaper: wide oceanic view with god rays, ridges, fish and jellyfish."""

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import wall_common

THEMES = {
    "dark": dict(
        top=(10, 76, 98), mid=(4, 34, 48), bot=(1, 7, 14),
        ray=(195, 248, 255),
        ridge1=(5, 28, 38), ridge2=(3, 18, 26), ridge3=(1, 10, 16),
        jelly=(82, 224, 218), jelly_core=(195, 252, 250),
        fish=(16, 48, 62), snow=(175, 236, 246),
    ),
    "light": dict(
        top=(232, 248, 250), mid=(164, 212, 224), bot=(86, 148, 168),
        ray=(255, 255, 255),
        ridge1=(112, 168, 182), ridge2=(78, 134, 148), ridge3=(44, 96, 110),
        jelly=(24, 84, 102), jelly_core=(62, 134, 152),
        fish=(28, 72, 86), snow=(255, 255, 255),
    ),
}


def render(w, h, mode):
    pal = THEMES[mode]
    rng = np.random.default_rng(31)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    t = yy / h
    top, mid, bot = [np.array(pal[k], np.float32) for k in ("top", "mid", "bot")]
    t1 = np.clip(t / 0.45, 0, 1)[..., None]
    t2 = np.clip((t - 0.45) / 0.55, 0, 1)[..., None]
    ocean = np.where(t[..., None] < 0.45, top * (1 - t1) + mid * t1, mid * (1 - t2) + bot * t2)

    img = Image.fromarray(np.clip(ocean, 0, 255).astype(np.uint8), "RGB").convert("RGBA")

    u = h / 1000.0
    col = lambda name, a=255: (*pal[name], a)
    line = max(1, int(2.0 * u))

    def layer(paint, blur=0):
        nonlocal img
        ly = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        paint(ImageDraw.Draw(ly))
        if blur:
            ly = ly.filter(ImageFilter.GaussianBlur(blur))
        img = Image.alpha_composite(img, ly)

    def rays(d):
        for i in range(9):
            x = w * (0.04 + 0.12 * i) + rng.uniform(-35, 35) * u
            spread = rng.uniform(70, 145) * u
            alpha = int(rng.uniform(12, 24)) if mode == "dark" else int(rng.uniform(36, 68))
            d.polygon(
                [(x, -20), (x + spread, -20), (x - 210 * u, h * 0.92), (x - 420 * u, h * 0.92)],
                fill=(*pal["ray"], alpha),
            )
    layer(rays, blur=30 * u)

    def seabed(d):
        specs = (
            ("ridge1", 0.72, 68, 260, 150),
            ("ridge2", 0.81, 54, 190, 210),
            ("ridge3", 0.90, 42, 140, 255),
        )
        for name, base, amp, freq, alpha in specs:
            pts = [
                (x, h * base + amp * u * np.sin(x / (freq * u) + amp * 0.2) + rng.uniform(-14, 14) * u)
                for x in np.linspace(0, w, 90)
            ]
            d.polygon(pts + [(w, h), (0, h)], fill=col(name, alpha))
    layer(seabed)

    def fish_school(d):
        fx0, fy0 = w * 0.27, h * 0.61
        for _ in range(20):
            fx = fx0 + rng.uniform(-150, 150) * u
            fy = fy0 + rng.uniform(-55, 55) * u
            sz = rng.uniform(5.5, 11.5) * u
            body = [(fx - sz, fy), (fx, fy - sz * 0.36), (fx + sz * 0.85, fy), (fx, fy + sz * 0.36)]
            tail = [(fx + sz * 0.75, fy), (fx + sz * 1.45, fy - sz * 0.42), (fx + sz * 1.45, fy + sz * 0.42)]
            a = int(rng.uniform(135, 210))
            d.polygon(body, fill=col("fish", a))
            d.polygon(tail, fill=col("fish", a))
    layer(fish_school)

    # draw one jellyfish at normalized screen position (nx, ny)
    def draw_jelly(d, glow_d, nx, ny, scale, tilt, alpha):
        cx, cy = w * nx, h * ny
        r = 68.0 * scale * u
        ct, st = np.cos(tilt), np.sin(tilt)

        def P(x, y):
            return (cx + x * ct - y * st, cy + x * st + y * ct)

        # soft outer halo
        gr = r * 1.5
        glow_d.ellipse((cx - gr, cy - gr * 0.9, cx + gr, cy + gr * 0.9), fill=col("jelly", int(alpha * 0.22)))

        # smooth dome bell with gentle scalloped rim
        bell = []
        for deg in range(180, -1, -4):
            a = np.radians(deg)
            bell.append(P(r * np.cos(a), -r * 0.78 * np.sin(a)))
        for x in np.linspace(r, -r, 32):
            bell.append(P(x, r * 0.08 * np.sin((x / r) * np.pi * 4.0)))
        d.polygon(bell, fill=col("jelly", int(alpha * 0.42)), outline=col("jelly_core", int(alpha * 0.85)))

        # inner glowing core dome
        inner = []
        for deg in range(180, -1, -6):
            a = np.radians(deg)
            inner.append(P(r * 0.56 * np.cos(a), -r * 0.50 * np.sin(a) - r * 0.06))
        d.polygon(inner, fill=col("jelly_core", int(alpha * 0.55)))

        # trailing sine-wave tentacles
        for i in range(7):
            frac = (i / 6.0) * 2.0 - 1.0
            tx0 = frac * r * 0.72
            length = r * (2.2 + 0.9 * (1.0 - abs(frac)) + rng.uniform(-0.15, 0.25))
            phase = rng.uniform(0, np.pi * 2)
            freq = rng.uniform(2.0, 3.2)
            amp = r * (0.14 + 0.08 * abs(frac))
            pts = []
            for s in np.linspace(0, 1, 28):
                tx = tx0 + np.sin(s * np.pi * freq + phase) * amp * (0.4 + s * 0.9)
                ty = s * length
                pts.append(P(tx, ty))
            d.line(pts, fill=col("jelly", int(alpha * 0.55)), width=max(1, int((2.2 - 0.8 * abs(frac)) * scale * u)))

    ly_j = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ly_g = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dj, dg = ImageDraw.Draw(ly_j), ImageDraw.Draw(ly_g)
    draw_jelly(dj, dg, 0.63, 0.40, 1.05, -0.18, 220)
    draw_jelly(dj, dg, 0.75, 0.52, 0.52, 0.14, 155)
    draw_jelly(dj, dg, 0.53, 0.27, 0.36, -0.08, 120)
    if mode == "dark":
        img = Image.alpha_composite(img, ly_g.filter(ImageFilter.GaussianBlur(34 * u)))
    img = Image.alpha_composite(img, ly_j)

    def particles(d):
        for _ in range(38):
            x = rng.uniform(w * 0.1, w * 0.9)
            y = rng.uniform(h * 0.15, h * 0.85)
            r = rng.uniform(1.8, 6.0) * u
            d.ellipse((x - r, y - r, x + r, y + r), outline=col("snow", int(rng.uniform(45, 115))), width=max(1, line - 1))
        for _ in range(w * h // 4800):
            x, y, r = rng.uniform(0, w), rng.uniform(0, h), rng.uniform(0.6, 2.0) * u
            d.ellipse((x - r, y - r, x + r, y + r), fill=col("snow", int(rng.uniform(25, 115))))
    layer(particles)

    return img.convert("RGB")


if __name__ == "__main__":
    wall_common.run("submarine", render, __doc__)
