#!/usr/bin/env python3
"""Procedural motherboard PCB wallpaper generator (dark & light modes)."""

import argparse
import heapq
import json
import math
import os
import random
import subprocess
from PIL import Image, ImageDraw, ImageFilter


def detect_resolution():
    try:
        out = subprocess.check_output(["hyprctl", "monitors", "-j"], text=True, timeout=2)
        monitors = json.loads(out)
        for m in monitors:
            if m.get("focused"):
                return int(m["width"]), int(m["height"])
        if monitors:
            return int(monitors[0]["width"]), int(monitors[0]["height"])
    except Exception:
        pass
    return 2560, 1600


THEMES = {
    "dark": {
        "bg_top": (4, 11, 10),
        "bg_bot": (8, 22, 18),
        "pour_fill": (8, 28, 22),
        "inner_layer": (0, 58, 34),
        "grid_minor": (10, 30, 24),
        "grid_major": (16, 54, 40),
        "trace_a": (0, 255, 75),
        "trace_b": (0, 235, 255),
        "trace_c": (255, 180, 20),
        "trace_d": (255, 55, 115),
        "chip_fill": (9, 19, 16),
        "chip_border": (0, 220, 120),
        "inductor_fill": (24, 34, 32),
        "pad_metal": (225, 192, 112),
        "pad_inner": (4, 10, 9),
        "silk": (185, 240, 215),
    },
    "light": {
        "bg_top": (235, 244, 239),
        "bg_bot": (218, 232, 225),
        "pour_fill": (208, 226, 217),
        "inner_layer": (165, 206, 188),
        "grid_minor": (198, 220, 210),
        "grid_major": (172, 204, 190),
        "trace_a": (0, 128, 64),
        "trace_b": (0, 115, 145),
        "trace_c": (184, 96, 0),
        "trace_d": (198, 28, 82),
        "chip_fill": (224, 237, 230),
        "chip_border": (0, 125, 62),
        "inductor_fill": (182, 198, 190),
        "pad_metal": (172, 128, 48),
        "pad_inner": (242, 249, 245),
        "silk": (28, 70, 54),
    },
}


def make_gradient_bg(w, h, top_rgb, bot_rgb):
    import numpy as np

    y = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    x = np.linspace(-1.0, 1.0, w, dtype=np.float32)[None, :]
    radial = np.clip(1.0 - 0.4 * (x * x + (y * 2.0 - 1.0) ** 2), 0.0, 1.0)
    t = np.clip(0.55 * y + 0.45 * (1.0 - radial), 0.0, 1.0)

    arr = np.empty((h, w, 3), dtype=np.uint8)
    for c in range(3):
        arr[:, :, c] = np.clip(top_rgb[c] * (1.0 - t) + bot_rgb[c] * t, 0, 255).astype(np.uint8)
    return Image.fromarray(arr, mode="RGB").convert("RGBA")


def draw_via(draw, x, y, r, outer_col, inner_col, stroke=2):
    draw.ellipse((x - r, y - r, x + r, y + r), fill=inner_col, outline=outer_col, width=stroke)


def draw_thermal_via(draw, x, y, r, ring_col, drill_col):
    draw.ellipse((x - r - 2, y - r - 2, x + r + 2, y + r + 2), outline=ring_col, width=1)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        draw.line([(x + dx * (r - 1), y + dy * (r - 1)), (x + dx * (r + 3), y + dy * (r + 3))], fill=ring_col, width=1)
    draw.ellipse((x - r + 1, y - r + 1, x + r - 1, y + r - 1), fill=drill_col, outline=ring_col, width=1)


def simplify_path(pts):
    if len(pts) <= 2:
        return pts
    out = [pts[0]]
    for i in range(1, len(pts) - 1):
        dx1 = pts[i][0] - out[-1][0]
        dy1 = pts[i][1] - out[-1][1]
        dx2 = pts[i + 1][0] - pts[i][0]
        dy2 = pts[i + 1][1] - pts[i][1]
        if dx1 * dy2 != dy1 * dx2:
            out.append(pts[i])
    out.append(pts[-1])
    return out


def route_octilinear_astar(start, goal, cols, rows, blocked, used_edges, used_nodes, max_expansions=12000):
    if start == goal:
        return [start]

    dirs = [
        (1, 0, 1.0), (-1, 0, 1.0), (0, 1, 1.0), (0, -1, 1.0),
        (1, 1, 1.414), (1, -1, 1.414), (-1, 1, 1.414), (-1, -1, 1.414),
    ]

    def h_cost(a, b):
        dx = abs(a[0] - b[0])
        dy = abs(a[1] - b[1])
        return max(dx, dy) + 0.414 * min(dx, dy)

    open_heap = [(h_cost(start, goal), 0.0, start, (0, 0))]
    came_from = {}
    best_g = {(start, (0, 0)): 0.0}
    expansions = 0

    while open_heap and expansions < max_expansions:
        _, g, cur, prev_dir = heapq.heappop(open_heap)
        if cur == goal:
            path = [cur]
            state = (cur, prev_dir)
            while state in came_from:
                state = came_from[state]
                path.append(state[0])
            path.reverse()
            return simplify_path(path)

        expansions += 1
        cx, cy = cur
        for dx, dy, step_cost in dirs:
            nx, ny = cx + dx, cy + dy
            if not (1 <= nx < cols - 1 and 1 <= ny < rows - 1):
                continue
            nxt = (nx, ny)
            if nxt != goal and (nxt in blocked or nxt in used_nodes):
                continue

            edge = tuple(sorted((cur, nxt)))
            if edge in used_edges:
                continue

            if dx != 0 and dy != 0:
                cross_edge = tuple(sorted(((cx + dx, cy), (cx, cy + dy))))
                if cross_edge in used_edges:
                    continue

            adj_bonus = 0.0
            for ax, ay in ((nx + 1, ny), (nx - 1, ny), (nx, ny + 1), (nx, ny - 1)):
                if (ax, ay) in used_nodes:
                    adj_bonus = -0.16
                    break

            bend_penalty = 0.0 if (prev_dir == (0, 0) or prev_dir == (dx, dy)) else 0.55
            ng = max(0.1, g + step_cost + bend_penalty + adj_bonus)
            nstate = (nxt, (dx, dy))
            if ng < best_g.get(nstate, 1e18):
                best_g[nstate] = ng
                came_from[nstate] = (cur, prev_dir)
                heapq.heappush(open_heap, (ng + h_cost(nxt, goal), ng, nxt, (dx, dy)))

    return None


def commit_route(path, used_edges, used_nodes):
    for i in range(len(path) - 1):
        x0, y0 = path[i]
        x1, y1 = path[i + 1]
        dx = 0 if x1 == x0 else (1 if x1 > x0 else -1)
        dy = 0 if y1 == y0 else (1 if y1 > y0 else -1)
        cx, cy = x0, y0
        while (cx, cy) != (x1, y1):
            nxt = (cx + dx, cy + dy)
            used_edges.add(tuple(sorted(((cx, cy), nxt))))
            used_nodes.add(nxt)
            cx, cy = nxt
    used_nodes.add(path[0])


def inject_serpentine(pts, pitch, amp_cells=1):
    """Add high-speed length-matching meander jogs along long straight trace runs."""
    if len(pts) < 2:
        return pts
    out = [pts[0]]
    amp = max(4, int(pitch * amp_cells * 0.55))
    step = max(8, pitch)
    for i in range(len(pts) - 1):
        x0, y0 = pts[i]
        x1, y1 = pts[i + 1]
        dx, dy = x1 - x0, y1 - y0
        length = math.hypot(dx, dy)
        # only meander axis-aligned runs longer than 9 cells
        if (dx == 0 or dy == 0) and length >= pitch * 9:
            ux = 0 if dx == 0 else (1 if dx > 0 else -1)
            uy = 0 if dy == 0 else (1 if dy > 0 else -1)
            px, py = -uy, ux
            margin = pitch * 3
            usable = int(length - 2 * margin)
            waves = min(5, max(2, usable // (step * 2)))
            cur_d = margin
            for w_idx in range(waves):
                sign = 1 if w_idx % 2 == 0 else -1
                p_a = (x0 + ux * cur_d, y0 + uy * cur_d)
                p_b = (x0 + ux * (cur_d + step // 2) + px * amp * sign, y0 + uy * (cur_d + step // 2) + py * amp * sign)
                p_c = (x0 + ux * (cur_d + step) + px * amp * sign, y0 + uy * (cur_d + step) + py * amp * sign)
                p_d = (x0 + ux * (cur_d + step + step // 2), y0 + uy * (cur_d + step + step // 2))
                out.extend([p_a, p_b, p_c, p_d])
                cur_d += step * 2
        out.append((x1, y1))
    return out


def generate_wallpaper(out_path, w, h, mode="dark", seed=4242):
    pal = THEMES[mode]
    rng = random.Random(seed)
    pitch = max(14, min(w, h) // 88)
    cols = w // pitch
    rows = h // pitch

    base = make_gradient_bg(w, h, pal["bg_top"], pal["bg_bot"])
    pour_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    grid_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    inner_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    trace_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    comp_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    glow_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))

    pd = ImageDraw.Draw(pour_layer)
    gd = ImageDraw.Draw(grid_layer)
    ind = ImageDraw.Draw(inner_layer)
    td = ImageDraw.Draw(trace_layer)
    cd = ImageDraw.Draw(comp_layer)
    ld = ImageDraw.Draw(glow_layer)

    # ground-plane copper pour zones & reference grid
    for _ in range(8):
        px0 = rng.randint(2, max(3, cols - 30)) * pitch
        py0 = rng.randint(2, max(3, rows - 24)) * pitch
        px1 = min((cols - 2) * pitch, px0 + rng.randint(14, 36) * pitch)
        py1 = min((rows - 2) * pitch, py0 + rng.randint(10, 26) * pitch)
        pd.rectangle((px0, py0, px1, py1), fill=(*pal["pour_fill"], 115), outline=(*pal["grid_major"], 145), width=1)

    for gx in range(0, w, pitch):
        major = (gx // pitch) % 4 == 0
        col = pal["grid_major"] if major else pal["grid_minor"]
        gd.line([(gx, 0), (gx, h)], fill=(*col, 95 if major else 35), width=1)
    for gy in range(0, h, pitch):
        major = (gy // pitch) % 4 == 0
        col = pal["grid_major"] if major else pal["grid_minor"]
        gd.line([(0, gy), (w, gy)], fill=(*col, 95 if major else 35), width=1)

    # inner-layer 4-layer PCB buried traces
    for b in range(10):
        horiz = (b % 2 == 0)
        lanes = rng.randint(6, 12)
        if horiz:
            y_base = rng.randint(6, rows - 6)
            x_start = rng.randint(2, cols // 3)
            x_end = rng.randint((cols * 2) // 3, cols - 3)
            jog_x = rng.randint(x_start + 8, x_end - 8)
            jog_dy = rng.choice([-6, -4, 4, 6])
            for ln in range(lanes):
                y0 = (y_base + ln - lanes // 2) * pitch
                y1 = y0 + jog_dy * pitch
                jx = (jog_x + ln) * pitch
                pts = [(x_start * pitch, y0), (jx, y0), (jx + abs(jog_dy) * pitch, y1), (x_end * pitch, y1)]
                ind.line(pts, fill=(*pal["inner_layer"], 115), width=2)
                draw_via(ind, x_start * pitch, y0, 3, (*pal["inner_layer"], 160), (*pal["pad_inner"], 255), 1)
                draw_via(ind, x1 if not horiz else x_end * pitch, y1, 3, (*pal["inner_layer"], 160), (*pal["pad_inner"], 255), 1)
        else:
            x_base = rng.randint(6, cols - 6)
            y_start = rng.randint(2, rows // 3)
            y_end = rng.randint((rows * 2) // 3, rows - 3)
            jog_y = rng.randint(y_start + 6, y_end - 6)
            jog_dx = rng.choice([-6, -4, 4, 6])
            for ln in range(lanes):
                x0 = (x_base + ln - lanes // 2) * pitch
                x1 = x0 + jog_dx * pitch
                jy = (jog_y + ln) * pitch
                pts = [(x0, y_start * pitch), (x0, jy), (x1, jy + abs(jog_dx) * pitch), (x1, y_end * pitch)]
                ind.line(pts, fill=(*pal["inner_layer"], 115), width=2)
                draw_via(ind, x0, y_start * pitch, 3, (*pal["inner_layer"], 160), (*pal["pad_inner"], 255), 1)
                draw_via(ind, x1, y_end * pitch, 3, (*pal["inner_layer"], 160), (*pal["pad_inner"], 255), 1)

    # motherboard standoff mounting holes with ground rings
    margin = pitch * 2
    standoffs = [
        (margin, margin), (w // 2, margin), (w - margin, margin),
        (margin, h - margin), (w // 2, h - margin), (w - margin, h - margin),
    ]
    for mx, my in standoffs:
        cd.ellipse((mx - 14, my - 14, mx + 14, my + 14), fill=(*pal["pad_metal"], 205), outline=(*pal["chip_border"], 235), width=2)
        cd.ellipse((mx - 7, my - 7, mx + 7, my + 7), fill=(*pal["pad_inner"], 255))
        for ang in range(0, 360, 45):
            rad = math.radians(ang)
            cd.ellipse(
                (mx + math.cos(rad) * 10 - 1, my + math.sin(rad) * 10 - 1,
                 mx + math.cos(rad) * 10 + 1, my + math.sin(rad) * 10 + 1),
                fill=(*pal["pad_inner"], 255),
            )

    blocked = set()
    components = []
    free_pins = []

    def reserve_rect(gx0, gy0, gx1, gy1, pad=0):
        for x in range(max(1, gx0 - pad), min(cols - 1, gx1 + pad + 1)):
            for y in range(max(1, gy0 - pad), min(rows - 1, gy1 + pad + 1)):
                blocked.add((x, y))

    def is_rect_free(gx0, gy0, gx1, gy1, pad=1):
        for x in range(gx0 - pad, gx1 + pad + 1):
            for y in range(gy0 - pad, gy1 + pad + 1):
                if not (2 <= x < cols - 2 and 2 <= y < rows - 2) or (x, y) in blocked:
                    return False
        return True

    def add_ic(gx0, gy0, gx1, gy1, ref, pkg="qfp"):
        reserve_rect(gx0, gy0, gx1, gy1, pad=0)
        sides = {"top": [], "bot": [], "left": [], "right": []}
        for px in range(gx0 + 1, gx1):
            sides["top"].append({"pos": (px, gy0 - 1), "stub": (px, gy0), "role": "sig", "side": "top"})
            sides["bot"].append({"pos": (px, gy1 + 1), "stub": (px, gy1), "role": "sig", "side": "bot"})
        for py in range(gy0 + 1, gy1):
            sides["left"].append({"pos": (gx0 - 1, py), "stub": (gx0, py), "role": "sig", "side": "left"})
            sides["right"].append({"pos": (gx1 + 1, py), "stub": (gx1, py), "role": "sig", "side": "right"})

        all_pins = sides["top"] + sides["bot"] + sides["left"] + sides["right"]
        for idx_p, p in enumerate(all_pins):
            if idx_p % 8 == 0:
                p["role"] = "gnd"
            elif idx_p % 11 == 0:
                p["role"] = "vcc"
            elif idx_p in (1, 2):
                p["role"] = "clk"

        comp = {
            "type": "ic",
            "pkg": pkg,
            "ref": ref,
            "rect": (gx0, gy0, gx1, gy1),
            "pins": all_pins,
            "sides": sides,
        }
        components.append(comp)

        # MLCC decoupling caps on vcc pins
        for p in all_pins:
            px, py = p["pos"]
            sx, sy = p["stub"]
            dx, dy = px - sx, py - sy
            if p["role"] == "vcc" and is_rect_free(px + dx, py + dy, px + dx * 2, py + dy * 2, pad=0):
                c_pos = (px + dx, py + dy)
                g_pos = (px + dx * 2, py + dy * 2)
                reserve_rect(min(c_pos[0], g_pos[0]), min(c_pos[1], g_pos[1]),
                             max(c_pos[0], g_pos[0]), max(c_pos[1], g_pos[1]), pad=0)
                components.append({
                    "type": "smd",
                    "kind": "C",
                    "ref": f"C{len(components)}",
                    "p1": c_pos,
                    "p2": g_pos,
                    "role": "vcc_gnd",
                })
                p["connected"] = True
            elif p["role"] != "gnd":
                free_pins.append(p)
        return comp

    # 1. main CPU socket (LGA/BGA) slightly upper-left of center like ATX layout
    cpu_w = max(14, (cols // 8) | 1)
    cpu_h = max(12, (rows // 6) | 1)
    cpu_x0 = int(cols * 0.42) - cpu_w // 2
    cpu_y0 = int(rows * 0.42) - cpu_h // 2
    cpu = add_ic(cpu_x0, cpu_y0, cpu_x0 + cpu_w, cpu_y0 + cpu_h, "CPU1", pkg="cpu")

    # 2. multi-phase VRM power stage (choke inductors + MOSFETs + solid polymer caps) above/left of CPU
    vrm_phases = min(7, max(5, (cpu_h - 2) // 2))
    vrm_x = max(6, cpu_x0 - 9)
    vrm_start_y = max(5, cpu_y0 - 1)
    vrm_nodes = []
    for ph in range(vrm_phases):
        iy = vrm_start_y + ph * 2
        if iy + 1 >= rows - 4:
            break
        # ferrite choke inductor L1..Ln (2x2 footprint)
        if is_rect_free(vrm_x, iy, vrm_x + 1, iy + 1, pad=0):
            reserve_rect(vrm_x, iy, vrm_x + 1, iy + 1, pad=0)
            out_pin = {"pos": (vrm_x + 2, iy), "stub": (vrm_x + 1, iy), "role": "vcc"}
            in_pin = {"pos": (vrm_x - 1, iy), "stub": (vrm_x, iy), "role": "vcc"}
            components.append({
                "type": "choke",
                "ref": f"L{ph + 1}",
                "rect": (vrm_x, iy, vrm_x + 1, iy + 1),
                "in_pin": in_pin,
                "out_pin": out_pin,
            })
            vrm_nodes.append(out_pin)

            # DrMOS power stage Q1..Qn to the left of inductor
            qx = vrm_x - 3
            if qx >= 4 and is_rect_free(qx, iy, qx + 1, iy + 1, pad=0):
                reserve_rect(qx, iy, qx + 1, iy + 1, pad=0)
                components.append({
                    "type": "mosfet",
                    "ref": f"Q{ph + 1}",
                    "rect": (qx, iy, qx + 1, iy + 1),
                })
                # direct copper pour/strap between MOSFET and inductor
                vrm_nodes.append({"pos": (qx + 2, iy), "stub": (qx + 1, iy), "role": "vcc"})

            # solid polymer output capacitor EC1..ECn between choke and CPU
            cx = vrm_x + 3
            if cx < cpu_x0 - 2 and is_rect_free(cx, iy, cx, iy, pad=0):
                reserve_rect(cx, iy, cx, iy, pad=0)
                components.append({
                    "type": "polycap",
                    "ref": f"EC{ph + 1}",
                    "pos": (cx, iy),
                })

    # VRM PWM controller IC above VRM bank
    pwm_x0 = max(5, vrm_x - 2)
    pwm_y0 = max(4, vrm_start_y - 6)
    if is_rect_free(pwm_x0, pwm_y0, pwm_x0 + 4, pwm_y0 + 3, pad=1):
        add_ic(pwm_x0, pwm_y0, pwm_x0 + 4, pwm_y0 + 3, "PU1_VRM", pkg="qfp")

    # 3. DDR4/DDR5 DIMM memory slots to the right of CPU
    dimm_slots = []
    dimm_x_start = cpu_x0 + cpu_w + 10
    dimm_y0 = max(5, cpu_y0 - 3)
    dimm_y1 = min(rows - 18, cpu_y0 + cpu_h + 4)
    for d_idx in range(4):
        dx = dimm_x_start + d_idx * 4
        if dx + 1 >= cols - 14:
            break
        if is_rect_free(dx, dimm_y0, dx + 1, dimm_y1, pad=0):
            reserve_rect(dx, dimm_y0, dx + 1, dimm_y1, pad=0)
            dpins = []
            for py in range(dimm_y0 + 1, dimm_y1, 2):
                dpins.append({"pos": (dx - 1, py), "stub": (dx, py), "role": "mem"})
            slot = {
                "type": "dimm",
                "ref": f"DIMM_{chr(65 + d_idx // 2)}{(d_idx % 2) + 1}",
                "rect": (dx, dimm_y0, dx + 1, dimm_y1),
                "pins": dpins,
            }
            components.append(slot)
            dimm_slots.append(slot)

    # 4. PCH southbridge chipset + SPI BIOS flash + 24MHz crystal + CMOS coin battery
    pch_w, pch_h = 9, 8
    pch_x0 = min(cols - pch_w - 8, cpu_x0 + cpu_w + 8)
    pch_y0 = min(rows - pch_h - 8, cpu_y0 + cpu_h + 9)
    pch = None
    if is_rect_free(pch_x0, pch_y0, pch_x0 + pch_w, pch_y0 + pch_h, pad=1):
        pch = add_ic(pch_x0, pch_y0, pch_x0 + pch_w, pch_y0 + pch_h, "PCH1", pkg="pch")

        # 24MHz crystal oscillator Y1 beside PCH
        yx, yy = pch_x0 - 4, pch_y0 + 2
        if is_rect_free(yx, yy, yx + 1, yy + 2, pad=0):
            reserve_rect(yx, yy, yx + 1, yy + 2, pad=0)
            yp1 = {"pos": (yx + 2, yy), "stub": (yx + 1, yy), "role": "clk"}
            yp2 = {"pos": (yx + 2, yy + 2), "stub": (yx + 1, yy + 2), "role": "clk"}
            components.append({"type": "crystal", "ref": "Y1_24M", "rect": (yx, yy, yx + 1, yy + 2), "pins": [yp1, yp2]})
            free_pins.extend([yp1, yp2])

        # 8-pin SOIC SPI BIOS flash chip U_BIOS
        bx, by = pch_x0 + pch_w + 4, pch_y0 + 1
        if is_rect_free(bx, by, bx + 2, by + 3, pad=0):
            add_ic(bx, by, bx + 2, by + 3, "U_BIOS", pkg="soic")

    # CR2032 CMOS battery holder
    bat_x = max(7, cpu_x0 - 8)
    bat_y = min(rows - 8, cpu_y0 + cpu_h + 10)
    if is_rect_free(bat_x - 2, bat_y - 2, bat_x + 2, bat_y + 2, pad=0):
        reserve_rect(bat_x - 2, bat_y - 2, bat_x + 2, bat_y + 2, pad=0)
        components.append({"type": "battery", "ref": "BAT1", "pos": (bat_x, bat_y), "r": int(pitch * 2.2)})

    # 5. PCIe x16 and PCIe x4 expansion slots in lower-left/center board zone
    pcie_slots = []
    pcie_x0 = max(6, cpu_x0 - 14)
    pcie_y_start = cpu_y0 + cpu_h + 7
    for s_idx, (slen, sname) in enumerate([(26, "PCIEX16_1"), (14, "PCIEX4_1"), (26, "PCIEX16_2")]):
        py = pcie_y_start + s_idx * 5
        if py + 1 >= rows - 4 or pcie_x0 + slen >= pch_x0 - 4:
            continue
        if is_rect_free(pcie_x0, py, pcie_x0 + slen, py + 1, pad=0):
            reserve_rect(pcie_x0, py, pcie_x0 + slen, py + 1, pad=0)
            sp_pins = []
            for px in range(pcie_x0 + 2, pcie_x0 + slen - 1, 2):
                sp_pins.append({"pos": (px, py - 1), "stub": (px, py), "role": "pcie"})
            slot = {
                "type": "pcie",
                "ref": sname,
                "rect": (pcie_x0, py, pcie_x0 + slen, py + 1),
                "pins": sp_pins,
            }
            components.append(slot)
            pcie_slots.append(slot)

    # 6. Rear I/O headers & M.2 NVMe slot + Super I/O / Audio / LAN controllers
    aux_chips = [
        ("U_LAN", 5, 4),
        ("U_AUDIO", 5, 5),
        ("U_SIO", 6, 6),
        ("U_USB3", 4, 4),
    ]
    for cname, cw, ch in aux_chips:
        for _ in range(30):
            gx0 = rng.randint(4, cols - cw - 5)
            gy0 = rng.randint(4, rows - ch - 5)
            if is_rect_free(gx0, gy0, gx0 + cw, gy0 + ch, pad=2):
                add_ic(gx0, gy0, gx0 + cw, gy0 + ch, cname, pkg="qfp")
                break

    # front-panel / USB / SATA edge headers
    hdr_idx = 1
    for _ in range(25):
        if hdr_idx > 5:
            break
        horiz = rng.random() < 0.6
        if horiz:
            gx0 = rng.randint(6, cols - 15)
            gy0 = rng.choice([3, rows - 5])
            gx1, gy1 = gx0 + 6, gy0 + 1
        else:
            gx0 = rng.choice([3, cols - 5])
            gy0 = rng.randint(6, rows - 15)
            gx1, gy1 = gx0 + 1, gy0 + 6
        if not is_rect_free(gx0, gy0, gx1, gy1, pad=1):
            continue
        reserve_rect(gx0, gy0, gx1, gy1, pad=0)
        hpins = []
        for hy in range(gy0, gy1 + 1):
            for hx in range(gx0, gx1 + 1):
                p = {"pos": (hx, hy), "stub": (hx, hy), "role": "gnd" if (hx == gx1 and hy == gy1) else "bus"}
                hpins.append(p)
                if p["role"] != "gnd":
                    free_pins.append(p)
        components.append({"type": "header", "ref": f"J_IO{hdr_idx}", "rect": (gx0, gy0, gx1, gy1), "pins": hpins})
        hdr_idx += 1

    # SMD decoupling / termination passives
    r_idx, c_idx = 1, 40
    for _ in range(260):
        horiz = rng.random() < 0.5
        gx0 = rng.randint(4, cols - 6)
        gy0 = rng.randint(4, rows - 6)
        gx1 = gx0 + (1 if horiz else 0)
        gy1 = gy0 + (0 if horiz else 1)
        if not is_rect_free(gx0, gy0, gx1, gy1, pad=1):
            continue
        reserve_rect(gx0, gy0, gx1, gy1, pad=0)
        is_cap = rng.random() < 0.45
        ref = f"C{c_idx}" if is_cap else f"R{r_idx}"
        if is_cap:
            c_idx += 1
        else:
            r_idx += 1
        p1, p2 = (gx0, gy0), (gx1, gy1)
        components.append({
            "type": "smd",
            "kind": "C" if is_cap else "R",
            "ref": ref,
            "p1": p1,
            "p2": p2,
            "role": "pass",
            "tie_gnd": is_cap,
        })
        free_pins.append({"pos": p1, "stub": p1, "role": "sig"})
        if not is_cap:
            free_pins.append({"pos": p2, "stub": p2, "role": "sig"})

    used_edges = set()
    used_nodes = set()
    routed_nets = []

    # 7. route VRM power rails from chokes into CPU power pins
    cpu_left_pins = [p for p in cpu["sides"]["left"] if not p.get("connected")]
    for idx_v, vp in enumerate(vrm_nodes):
        if idx_v >= len(cpu_left_pins):
            break
        cp = cpu_left_pins[idx_v]
        path = route_octilinear_astar(vp["pos"], cp["pos"], cols, rows, blocked, used_edges, used_nodes, max_expansions=6000)
        if path:
            commit_route(path, used_edges, used_nodes)
            vp["connected"] = True
            cp["connected"] = True
            routed_nets.append((path, "vcc", False))

    # 8. route DDR memory bus with serpentine length-matching from CPU right bank to DIMM_A1
    if dimm_slots:
        first_dimm = dimm_slots[0]
        cpu_right = [p for p in cpu["sides"]["right"] if not p.get("connected") and p["role"] != "gnd"]
        dimm_pins = [p for p in first_dimm["pins"] if not p.get("connected")]
        lanes = min(len(cpu_right), len(dimm_pins), 10)
        for k in range(lanes):
            pa, pb = cpu_right[k], dimm_pins[k]
            path = route_octilinear_astar(pa["pos"], pb["pos"], cols, rows, blocked, used_edges, used_nodes, max_expansions=8000)
            if path:
                commit_route(path, used_edges, used_nodes)
                pa["connected"] = True
                pb["connected"] = True
                # apply serpentine length matching on DDR strobe/clock lanes
                meander = (k % 3 == 1)
                routed_nets.append((path, "ddr", meander))

    # 9. route PCIe high-speed lanes from CPU bottom bank to PCIEX16_1
    if pcie_slots:
        top_pcie = pcie_slots[0]
        cpu_bot = [p for p in cpu["sides"]["bot"] if not p.get("connected") and p["role"] != "gnd"]
        pcie_pins = [p for p in top_pcie["pins"] if not p.get("connected")]
        lanes = min(len(cpu_bot), len(pcie_pins), 10)
        for k in range(lanes):
            pa, pb = cpu_bot[k], pcie_pins[k]
            path = route_octilinear_astar(pa["pos"], pb["pos"], cols, rows, blocked, used_edges, used_nodes, max_expansions=9000)
            if path:
                commit_route(path, used_edges, used_nodes)
                pa["connected"] = True
                pb["connected"] = True
                routed_nets.append((path, "pcie", (k % 4 == 2)))

    # 10. route DMI / chipset bus between CPU and PCH1
    if pch:
        cpu_pool = [p for p in cpu["sides"]["right"] + cpu["sides"]["bot"] if not p.get("connected") and p["role"] != "gnd"]
        pch_pool = [p for p in pch["sides"]["top"] + pch["sides"]["left"] if not p.get("connected") and p["role"] != "gnd"]
        for k in range(min(6, len(cpu_pool), len(pch_pool))):
            pa, pb = cpu_pool[k], pch_pool[k]
            path = route_octilinear_astar(pa["pos"], pb["pos"], cols, rows, blocked, used_edges, used_nodes, max_expansions=12000)
            if path:
                commit_route(path, used_edges, used_nodes)
                pa["connected"] = True
                pb["connected"] = True
                routed_nets.append((path, "bus", False))

    # 11. route PCH buses to auxiliary ICs (LAN, Audio, Super I/O, BIOS, headers)
    ic_list = [c for c in components if c["type"] == "ic" and c not in (cpu, pch)]
    hub = pch if pch else cpu
    for target in ic_list:
        tx = (target["rect"][0] + target["rect"][2]) // 2
        ty = (target["rect"][1] + target["rect"][3]) // 2
        src_p = [p for p in hub["pins"] if not p.get("connected") and p["role"] != "gnd"]
        dst_p = [p for p in target["pins"] if not p.get("connected") and p["role"] != "gnd"]
        src_p.sort(key=lambda p: abs(p["pos"][0] - tx) + abs(p["pos"][1] - ty))
        dst_p.sort(key=lambda p: abs(p["pos"][0] - hub["rect"][0]) + abs(p["pos"][1] - hub["rect"][1]))
        for k in range(min(4, len(src_p), len(dst_p))):
            pa, pb = src_p[k], dst_p[k]
            if pa.get("connected") or pb.get("connected"):
                continue
            path = route_octilinear_astar(pa["pos"], pb["pos"], cols, rows, blocked, used_edges, used_nodes, max_expansions=10000)
            if path:
                commit_route(path, used_edges, used_nodes)
                pa["connected"] = True
                pb["connected"] = True
                routed_nets.append((path, "sig", False))

    # 12. connect remaining passives & headers
    unconnected = [p for p in free_pins if not p.get("connected")]
    rng.shuffle(unconnected)
    while len(unconnected) >= 2:
        pa = unconnected.pop()
        if pa.get("connected"):
            continue
        best_idx = None
        best_d = 9999
        for idx, pb in enumerate(unconnected):
            if pb.get("connected") or pb["pos"] == pa["pos"]:
                continue
            d = abs(pa["pos"][0] - pb["pos"][0]) + abs(pa["pos"][1] - pb["pos"][1])
            if 3 <= d < best_d and d <= 42:
                best_d = d
                best_idx = idx
        if best_idx is not None:
            pb = unconnected[best_idx]
            path = route_octilinear_astar(pa["pos"], pb["pos"], cols, rows, blocked, used_edges, used_nodes, max_expansions=5000)
            if path:
                commit_route(path, used_edges, used_nodes)
                pa["connected"] = True
                pb["connected"] = True
                routed_nets.append((path, "sig", False))

    # fanout any remaining IC pins to escape vias
    for p in free_pins:
        if p.get("connected"):
            continue
        px, py = p["pos"]
        sx, sy = p["stub"]
        dx, dy = px - sx, py - sy
        if dx == 0 and dy == 0:
            continue
        for step_out in (3, 2):
            vt = (px + dx * step_out, py + dy * step_out)
            if 2 <= vt[0] < cols - 2 and 2 <= vt[1] < rows - 2 and vt not in blocked and vt not in used_nodes:
                path = route_octilinear_astar(p["pos"], vt, cols, rows, blocked, used_edges, used_nodes, max_expansions=500)
                if path:
                    commit_route(path, used_edges, used_nodes)
                    p["connected"] = True
                    routed_nets.append((path, "via_fanout", False))
                    break

    # 13. render routed copper traces & vias
    for path, kind, meander in routed_nets:
        pts = [(gx * pitch, gy * pitch) for gx, gy in path]
        if meander:
            pts = inject_serpentine(pts, pitch)

        if kind in ("ddr", "bus"):
            col = pal["trace_b"]
            alpha = 225
            width = 3
        elif kind == "pcie":
            col = pal["trace_d"]
            alpha = 220
            width = 3
        elif kind == "vcc":
            col = pal["trace_c"]
            alpha = 240
            width = 4
        elif kind == "via_fanout":
            col = pal["trace_a"]
            alpha = 175
            width = 2
        else:
            col = pal["trace_a"]
            alpha = 210
            width = 3

        td.line(pts, fill=(*col, alpha), width=width)
        if kind != "via_fanout":
            ld.line(pts, fill=(*col, 130), width=width + 3)

        if kind == "via_fanout" or len(pts) >= 4:
            vx, vy = pts[-1]
            draw_via(td, vx, vy, 4, (*col, 245), (*pal["pad_inner"], 255), 2)

    # 14. render real motherboard components
    for comp in components:
        ctype = comp["type"]
        if ctype == "ic":
            gx0, gy0, gx1, gy1 = comp["rect"]
            x0, y0 = gx0 * pitch, gy0 * pitch
            x1, y1 = gx1 * pitch, gy1 * pitch

            for p in comp["pins"]:
                px, py = p["pos"][0] * pitch, p["pos"][1] * pitch
                sx, sy = p["stub"][0] * pitch, p["stub"][1] * pitch
                td.line([(sx, sy), (px, py)], fill=(*pal["pad_metal"], 240), width=3)
                if p["role"] == "gnd":
                    draw_thermal_via(cd, px, py, 4, (*pal["trace_a"], 220), (*pal["pad_inner"], 255))
                else:
                    cd.rectangle((px - 3, py - 3, px + 3, py + 3), fill=(*pal["pad_metal"], 250))

            cham = max(8, pitch)
            poly = [(x0 + cham, y0), (x1, y0), (x1, y1), (x0, y1), (x0, y0 + cham)]
            cd.polygon(poly, fill=(*pal["chip_fill"], 252), outline=(*pal["chip_border"], 250), width=2)
            ld.polygon(poly, outline=(*pal["chip_border"], 150), width=4)

            cd.ellipse((x0 + cham + 4, y0 + 6, x0 + cham + 10, y0 + 12), fill=(*pal["trace_c"], 255))
            inset = max(10, pitch)
            cd.rectangle((x0 + inset, y0 + inset, x1 - inset, y1 - inset), outline=(*pal["grid_major"], 220), width=1)
            if comp["pkg"] == "cpu":
                # LGA retention bracket frame + silicon die + SMD cap cavity
                cd.rectangle((x0 - 5, y0 - 5, x1 + 5, y1 + 5), outline=(*pal["silk"], 150), width=1)
                die_pad = inset * 2
                cd.rectangle((x0 + die_pad, y0 + die_pad, x1 - die_pad, y1 - die_pad),
                             fill=(*pal["pour_fill"], 240), outline=(*pal["trace_b"], 200), width=2)
            elif comp["pkg"] == "pch":
                # chipset heatsink fin lines
                for fy in range(y0 + inset + 4, y1 - inset - 2, 6):
                    cd.line([(x0 + inset + 3, fy), (x1 - inset - 3, fy)], fill=(*pal["grid_major"], 220), width=2)
            cd.text((x0 + inset + 4, y0 + inset + 3), comp["ref"], fill=(*pal["silk"], 235))

        elif ctype == "choke":
            gx0, gy0, gx1, gy1 = comp["rect"]
            x0, y0 = gx0 * pitch - 3, gy0 * pitch - 3
            x1, y1 = gx1 * pitch + 3, gy1 * pitch + 3
            cd.rectangle((x0, y0, x1, y1), fill=(*pal["inductor_fill"], 252), outline=(*pal["trace_c"], 220), width=2)
            cd.line([(x0 + 4, (y0 + y1) // 2), (x1 - 4, (y0 + y1) // 2)], fill=(*pal["silk"], 140), width=1)
            cd.text((x0 + 3, y0 + 2), comp["ref"], fill=(*pal["silk"], 220))

        elif ctype == "mosfet":
            gx0, gy0, gx1, gy1 = comp["rect"]
            x0, y0 = gx0 * pitch - 2, gy0 * pitch - 2
            x1, y1 = gx1 * pitch + 2, gy1 * pitch + 2
            cd.rectangle((x0, y0, x1, y1), fill=(*pal["chip_fill"], 250), outline=(*pal["pad_metal"], 220), width=1)
            cd.text((x0 + 2, y0 + 2), comp["ref"], fill=(*pal["silk"], 200))

        elif ctype == "polycap":
            px, py = comp["pos"][0] * pitch, comp["pos"][1] * pitch
            r = max(6, pitch // 2)
            cd.ellipse((px - r, py - r, px + r, py + r), fill=(*pal["chip_fill"], 252), outline=(*pal["trace_d"], 230), width=2)
            cd.chord((px - r, py - r, px + r, py + r), start=210, end=330, fill=(*pal["trace_d"], 210))

        elif ctype == "dimm":
            gx0, gy0, gx1, gy1 = comp["rect"]
            x0, y0 = gx0 * pitch - 4, gy0 * pitch - 8
            x1, y1 = gx1 * pitch + 4, gy1 * pitch + 8
            cd.rectangle((x0, y0, x1, y1), fill=(*pal["chip_fill"], 248), outline=(*pal["trace_b"], 230), width=2)
            # center DIMM keying notch & retention latches
            mid_y = (y0 + y1) // 2
            cd.line([(x0, mid_y), (x1, mid_y)], fill=(*pal["trace_c"], 230), width=3)
            cd.rectangle((x0 - 3, y0 - 6, x1 + 3, y0 + 2), fill=(*pal["silk"], 190))
            cd.rectangle((x0 - 3, y1 - 2, x1 + 3, y1 + 6), fill=(*pal["silk"], 190))
            for p in comp["pins"]:
                px, py = p["pos"][0] * pitch, p["pos"][1] * pitch
                cd.rectangle((px - 2, py - 2, px + 3, py + 2), fill=(*pal["pad_metal"], 245))
            cd.text((x0, y0 - 18), comp["ref"], fill=(*pal["silk"], 220))

        elif ctype == "pcie":
            gx0, gy0, gx1, gy1 = comp["rect"]
            x0, y0 = gx0 * pitch - 4, gy0 * pitch - 4
            x1, y1 = gx1 * pitch + 4, gy1 * pitch + 4
            cd.rectangle((x0, y0, x1, y1), fill=(*pal["chip_fill"], 248), outline=(*pal["pad_metal"], 235), width=2)
            key_x = x0 + int((x1 - x0) * 0.25)
            cd.line([(key_x, y0), (key_x, y1)], fill=(*pal["trace_c"], 240), width=3)
            cd.line([(x0 + 6, (y0 + y1) // 2), (x1 - 6, (y0 + y1) // 2)], fill=(*pal["pad_metal"], 170), width=2)
            for p in comp["pins"]:
                px, py = p["pos"][0] * pitch, p["pos"][1] * pitch
                cd.rectangle((px - 2, py - 2, px + 2, py + 3), fill=(*pal["pad_metal"], 245))
            cd.text((x0 + 4, y1 + 3), comp["ref"], fill=(*pal["silk"], 220))

        elif ctype == "crystal":
            gx0, gy0, gx1, gy1 = comp["rect"]
            x0, y0 = gx0 * pitch - 2, gy0 * pitch - 2
            x1, y1 = gx1 * pitch + 2, gy1 * pitch + 2
            cd.rounded_rectangle((x0, y0, x1, y1), radius=5, fill=(*pal["pad_metal"], 210), outline=(*pal["silk"], 230), width=2)
            cd.text((x0 - 10, y0 - 13), comp["ref"], fill=(*pal["silk"], 220))

        elif ctype == "battery":
            bx, by = comp["pos"][0] * pitch, comp["pos"][1] * pitch
            r = comp["r"]
            cd.ellipse((bx - r, by - r, bx + r, by + r), fill=(*pal["pad_metal"], 200), outline=(*pal["silk"], 240), width=2)
            cd.ellipse((bx - r + 5, by - r + 5, bx + r - 5, by + r - 5), outline=(*pal["pad_inner"], 220), width=1)
            cd.text((bx - 12, by - 6), comp["ref"], fill=(*pal["pad_inner"], 255))

        elif ctype == "smd":
            x1, y1 = comp["p1"][0] * pitch, comp["p1"][1] * pitch
            x2, y2 = comp["p2"][0] * pitch, comp["p2"][1] * pitch
            mx, my = (x1 + x2) // 2, (y1 + y2) // 2
            horiz = (y1 == y2)
            cd.rectangle((x1 - 4, y1 - 4, x1 + 4, y1 + 4), fill=(*pal["pad_metal"], 245))
            cd.rectangle((x2 - 4, y2 - 4, x2 + 4, y2 + 4), fill=(*pal["pad_metal"], 245))
            body_col = (145, 96, 52) if comp["kind"] == "C" else (22, 30, 28)
            if mode == "light" and comp["kind"] == "R":
                body_col = (58, 74, 68)
            if horiz:
                cd.rectangle((min(x1, x2) + 3, my - 4, max(x1, x2) - 3, my + 4), fill=(*body_col, 250), outline=(*pal["silk"], 170), width=1)
            else:
                cd.rectangle((mx - 4, min(y1, y2) + 3, mx + 4, max(y1, y2) - 3), fill=(*body_col, 250), outline=(*pal["silk"], 170), width=1)
            if comp["role"] == "vcc_gnd" or comp.get("tie_gnd"):
                draw_thermal_via(cd, x2, y2, 4, (*pal["trace_a"], 220), (*pal["pad_inner"], 255))

        elif ctype == "header":
            gx0, gy0, gx1, gy1 = comp["rect"]
            x0, y0 = gx0 * pitch - 6, gy0 * pitch - 6
            x1, y1 = gx1 * pitch + 6, gy1 * pitch + 6
            cd.rectangle((x0, y0, x1, y1), fill=(*pal["chip_fill"], 240), outline=(*pal["silk"], 200), width=1)
            for p in comp["pins"]:
                px, py = p["pos"][0] * pitch, p["pos"][1] * pitch
                draw_via(cd, px, py, 4, (*pal["pad_metal"], 245), (*pal["pad_inner"], 255), 2)
            cd.text((x0, y0 - 12), comp["ref"], fill=(*pal["silk"], 215))

    # 15. ground-plane stitching via arrays
    for _ in range(max(55, (cols * rows) // 120)):
        vx = rng.randint(3, cols - 4)
        vy = rng.randint(3, rows - 4)
        if (vx, vy) not in blocked and (vx, vy) not in used_nodes:
            draw_thermal_via(cd, vx * pitch, vy * pitch, 3, (*pal["grid_major"], 210), (*pal["pad_inner"], 255))

    blur_radius = max(5, min(w, h) // 220)
    glow_blurred = glow_layer.filter(ImageFilter.GaussianBlur(radius=blur_radius))
    if mode == "light":
        alpha_chan = glow_blurred.split()[3].point(lambda p: int(p * 0.35))
        glow_blurred.putalpha(alpha_chan)

    out = Image.alpha_composite(base, pour_layer)
    out = Image.alpha_composite(out, grid_layer)
    out = Image.alpha_composite(out, inner_layer)
    out = Image.alpha_composite(out, glow_blurred)
    out = Image.alpha_composite(out, trace_layer)
    out = Image.alpha_composite(out, comp_layer)

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    out.convert("RGB").save(out_path, "PNG", optimize=True)


def main():
    parser = argparse.ArgumentParser(description="Generate resolution-matched motherboard wallpapers (dark & light).")
    parser.add_argument("--width", type=int, default=0)
    parser.add_argument("--height", type=int, default=0)
    parser.add_argument("--mode", choices=["dark", "light", "both"], default="both")
    parser.add_argument("--out-dir", default=os.path.expanduser("~/.config/hypr/wallpapers"))
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args()

    w, h = (args.width, args.height) if (args.width > 0 and args.height > 0) else detect_resolution()
    modes = ["dark", "light"] if args.mode == "both" else [args.mode]

    for m in modes:
        path = os.path.join(args.out_dir, f"circuit_{m}.png")
        need = args.force or not os.path.exists(path)
        if not need:
            try:
                with Image.open(path) as im:
                    if im.size != (w, h):
                        need = True
            except Exception:
                need = True
        if need:
            generate_wallpaper(path, w, h, mode=m)
            print(f"generated {path} ({w}x{h})")
        else:
            print(f"up-to-date {path} ({w}x{h})")


if __name__ == "__main__":
    main()
q
