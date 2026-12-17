#!/usr/bin/env python3
"""Procedural deep-sea wallpaper: submarine with searchlight, sonar rings and seabed."""

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import wall_common

THEMES = {
    "dark": dict(top=(6, 52, 68), bot=(1, 8, 14), hull=(9, 30, 38), edge=(46, 230, 214),
                 lamp=(255, 214, 130), sonar=(46, 230, 214), bed=(1, 12, 17), bubble=(150, 225, 235)),
    "light": dict(top=(226, 248, 248), bot=(128, 190, 204), hull=(32, 92, 108), edge=(5, 58, 72),
                  lamp=(255, 250, 220), sonar=(0, 112, 122), bed=(62, 122, 134), bubble=(30, 110, 130)),
}


def render(w, h, mode):
    pal = THEMES[mode]
    rng = np.random.default_rng(23)
    t = np.linspace(0, 1, h, dtype=np.float32)[:, None, None] ** 0.8
    grad = np.array(pal["top"]) * (1 - t) + np.array(pal["bot"]) * t
    img = Image.fromarray(np.repeat(grad, w, 1).astype(np.uint8), "RGB").convert("RGBA")

    def layer(paint, blur=0):
        nonlocal img
        ly = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        paint(ImageDraw.Draw(ly))
        if blur:
            ly = ly.filter(ImageFilter.GaussianBlur(blur))
        img = Image.alpha_composite(img, ly)

    u = h / 1000.0
    col = lambda name, a=255: (*pal[name], a)
    sx, sy = w * 0.60, h * 0.46                    # submarine centre
    P = lambda x, y: (sx + x * u, sy + y * u)
    box = lambda x0, y0, x1, y1: (*P(x0, y0), *P(x1, y1))
    line = max(2, int(2.5 * u))

    # light shafts from the surface
    def shafts(d):
        for i in range(7):
            x = w * (0.05 + 0.14 * i) + rng.uniform(-40, 40) * u
            d.polygon([(x, -10), (x + 50 * u, -10), (x - 140 * u, h * 0.75), (x - 320 * u, h * 0.75)],
                      fill=(190, 250, 255, 16 if mode == "dark" else 60))
    layer(shafts, blur=22 * u)

    # sonar rings and bearing ticks
    def sonar(d):
        for i, rad in enumerate(range(260, 1200, 150)):
            d.ellipse(box(-rad, -rad, rad, rad), outline=col("sonar", max(14, 85 - i * 13)), width=line)
        for deg in range(0, 360, 5):
            a = np.radians(deg)
            r0 = 390 if deg % 30 == 0 else 402
            d.line([P(r0 * np.cos(a), r0 * np.sin(a)), P(410 * np.cos(a), 410 * np.sin(a))],
                   fill=col("sonar", 90), width=line)
    layer(sonar)

    # searchlight
    layer(lambda d: d.polygon([P(-265, 0), P(-1100, -40), P(-1100, 330)], fill=col("lamp", 70)), blur=18 * u)

    def sub(d):
        edge, hull = col("edge"), col("hull")
        d.line([P(40, -175), P(40, -235), P(12, -235)], fill=edge, width=line * 2)     # periscope
        d.polygon([P(-55, -75), P(-30, -175), P(80, -175), P(105, -75)], fill=hull, outline=edge)
        d.polygon([P(200, -25), P(330, -110), P(330, 110), P(200, 25)], fill=hull, outline=edge)
        d.ellipse(box(318, -70, 346, 0), outline=edge, width=line)                    # propeller
        d.ellipse(box(318, 0, 346, 70), outline=edge, width=line)
        d.ellipse(box(-280, -90, 280, 90), fill=hull, outline=edge, width=line)
        d.line([P(-245, 38), P(245, 38)], fill=col("edge", 90), width=line)
        for x in (-130, -40, 50, 140):
            d.ellipse(box(x - 27, -35, x + 27, 19), fill=col("lamp"), outline=edge, width=line * 2)
        for x in range(-210, 221, 30):
            d.ellipse(box(x - 3, 54, x + 3, 60), fill=col("edge", 140))
        d.ellipse(box(-284, -14, -256, 14), fill=col("lamp"))
    layer(lambda d: [d.ellipse(box(x - 40, -48, x + 40, 32), fill=col("lamp", 120)) for x in (-130, -40, 50, 140)],
          blur=20 * u)
    layer(sub)

    # bubbles trailing from the propeller, plus drifting particles
    def bubbles(d):
        for i in range(70):
            k = rng.random()
            x = 360 + k * 520 + rng.uniform(-20, 20)
            y = -k ** 1.6 * 330 + rng.uniform(-35, 35)
            r = 2 + k * 11 * rng.random()
            d.ellipse(box(x - r, y - r, x + r, y + r), outline=col("bubble", int(220 - 130 * k)), width=line)
        for _ in range(w * h // 6000):
            x, y, r = rng.uniform(0, w), rng.uniform(0, h), rng.uniform(0.5, 1.8) * u
            d.ellipse((x - r, y - r, x + r, y + r), fill=col("bubble", int(rng.uniform(30, 120))))
    layer(bubbles)

    def seabed(d):
        for base, amp, alpha in ((0.86, 60, 150), (0.93, 45, 255)):
            pts = [(x, h * base + amp * u * np.sin(x / (170 * u) + amp) + rng.uniform(-14, 14) * u)
                   for x in np.linspace(0, w, 70)]
            d.polygon(pts + [(w, h), (0, h)], fill=col("bed", alpha))
    layer(seabed)

    return img.convert("RGB")


if __name__ == "__main__":
    wall_common.run("submarine", render, __doc__)
