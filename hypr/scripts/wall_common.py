"""Shared CLI for the skin wallpaper generators (same flags as gen_circuit_wall.py)."""

import argparse
import os

from PIL import Image

from gen_circuit_wall import detect_resolution


def run(prefix, render, description):
    parser = argparse.ArgumentParser(description=description)
    parser.add_argument("--width", type=int, default=0)
    parser.add_argument("--height", type=int, default=0)
    parser.add_argument("--mode", choices=["dark", "light", "both"], default="both")
    parser.add_argument("--out-dir", default=os.path.expanduser("~/.config/hypr/wallpapers"))
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args()

    w, h = (args.width, args.height) if args.width > 0 and args.height > 0 else detect_resolution()
    os.makedirs(args.out_dir, exist_ok=True)
    for mode in ["dark", "light"] if args.mode == "both" else [args.mode]:
        path = os.path.join(args.out_dir, f"{prefix}_{mode}.png")
        if not args.force and os.path.exists(path):
            with Image.open(path) as im:
                if im.size == (w, h):
                    print(f"up-to-date {path}")
                    continue
        render(w, h, mode).save(path, "PNG")
        print(f"generated {path} ({w}x{h})")
