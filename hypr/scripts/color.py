import os
import re
import json
import subprocess
import sys
import math
import random  # Added for shuffling

sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from PIL import Image
from materialyoucolor.quantize import QuantizeCelebi
from materialyoucolor.score.score import Score
from materialyoucolor.scheme.scheme_tonal_spot import SchemeTonalSpot
from materialyoucolor.hct.hct import Hct
from materialyoucolor.palettes.tonal_palette import TonalPalette
from rofi import *

try:
    from least_busy_region import find_least_busy_region
except ImportError:
    print("Error: 'least_busy_region.py' not found. Please ensure it is in the same directory as this script.")
    sys.exit(1)

HYPRPAPER_CONF = os.path.expanduser("~/.config/hypr/hyprpaper.conf")
HYPR_COLORS_FILE = os.path.expanduser("~/.config/hypr/conf/colors.conf")
HYPR_LUA_COLORS_FILE = os.path.expanduser("~/.config/hypr/conf/colors.lua")
QS_COLORS_FILE = os.path.expanduser("~/.config/quickshell/colors.json")
KITTY_COLORS_FILE = os.path.expanduser("~/.config/kitty/colors.conf")
ROFI_THEME_FILE = os.path.expanduser("~/.config/rofi/theme.rasi")
THEME_MODE_FILE = os.path.expanduser("~/.config/hypr/theme_mode")


WALLPAPER_DIR = os.path.expanduser("~/.config/hypr/wallpapers")
GEN_CIRCUIT_SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "gen_circuit_wall.py")


LINGO_FILE = os.path.join(os.path.dirname(os.path.realpath(__file__)), "../../quickshell/lingo.json")
if not os.path.exists(LINGO_FILE):
    LINGO_FILE = os.path.expanduser("~/.config/quickshell/lingo.json")
with open(LINGO_FILE, encoding="utf-8") as f:
    SKINS = json.load(f)["skins"]
SKIN_WALLS = {k: (v["meta"]["wallPrefix"], v["meta"]["wallScript"]) for k, v in SKINS.items()}


def write_skin_files(skin):
    """Lock screen text (hyprlock) and window animations (hyprland) for the active skin."""
    base = SKINS["hacker"]
    text = {**base["text"], **SKINS[skin].get("text", {})}
    anim = {**base["hypr"], **SKINS[skin].get("hypr", {})}
    conf_dir = os.path.expanduser("~/.config/hypr/conf")
    os.makedirs(conf_dir, exist_ok=True)
    user = os.environ.get("USER", "operator")
    with open(os.path.join(conf_dir, "skin.conf"), "w", encoding="utf-8") as f:
        for name, key in (("skinKey", "lockKey"), ("skinFail", "lockFail"), ("skinDate", "lockDate"),
                          ("skinNode", "lockNode"), ("skinClock", "lockClock")):
            value = text[key].replace("{user}", user).replace("#", "##")
            f.write(f"${name} = {value}\n")
    lines = []
    for name in ("curve", "overshoot", "exit"):
        a, b, c, d = anim[name]
        lines.append(f'hl.curve("skin_{name}", {{ type = "bezier", points = {{ {{{a}, {b}}}, {{{c}, {d}}} }} }})')
    for leaf, curve in (("windowsIn", "overshoot"), ("windowsOut", "exit"), ("layers", "curve"), ("workspaces", "curve")):
        speed, style = anim[leaf]
        leaves = {"layers": ("layersIn", "layersOut"), "workspaces": ("workspaces", "workspacesIn", "workspacesOut")}.get(leaf, (leaf,))
        for one in leaves:
            lines.append(f'hl.animation({{ leaf = "{one}", enabled = true, speed = {speed}, bezier = "skin_{curve}", style = "{style}" }})')
    lines.append(f'hl.animation({{ leaf = "borderangle", enabled = true, speed = {anim["borderangle"]}, bezier = "linear", style = "loop" }})')
    with open(os.path.join(conf_dir, "skin.lua"), "w") as f:
        f.write("\n".join(lines) + "\n")


def current_skin():
    try:
        with open(os.path.expanduser("~/.config/quickshell/settings.json")) as f:
            skin = json.load(f).get("skin")
    except Exception:
        skin = None
    return skin if skin in SKIN_WALLS else "hacker"


def ensure_skin_wallpaper(skin, is_dark=True):
    os.makedirs(WALLPAPER_DIR, exist_ok=True)
    variant = "dark" if is_dark else "light"
    prefix, script = SKIN_WALLS[skin]
    target = os.path.join(WALLPAPER_DIR, f"{prefix}_{variant}.png")
    script_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), script)
    try:
        subprocess.run(
            [sys.executable, script_path, "--mode", variant, "--out-dir", WALLPAPER_DIR],
            check=False,
        )
    except Exception as e:
        print(f"Warning: {script} failed: {e}")
    return target


def write_hyprpaper_conf(wall_path):
    os.makedirs(os.path.dirname(HYPRPAPER_CONF), exist_ok=True)
    content = (
        f"$wall = {wall_path}\n"
        f"preload = $wall\n"
        f"wallpaper = eDP-1,$wall\n"
        f"splash = 0\n"
    )
    with open(HYPRPAPER_CONF, "w") as f:
        f.write(content)


def get_screen_resolution():
    try:
        output = subprocess.check_output(["hyprctl", "monitors", "-j"], text=True)
        monitors = json.loads(output)

        for m in monitors:
            if m.get("focused"):
                return m["width"], m["height"]

        if monitors:
            return monitors[0]["width"], monitors[0]["height"]

    except Exception as e:
        print(f"Warning: Could not detect screen resolution ({e}). Defaulting to 1920x1080.")

    return 1920, 1080

def get_wallpaper_path(conf_path):
    if not os.path.exists(conf_path):
        print(f"Error: Config file not found at {conf_path}")
        return None

    with open(conf_path, 'r') as f:
        lines = f.readlines()

    for line in lines:
        if line.strip().startswith("$wall"):
            parts = line.split("=")
            if len(parts) > 1:
                return os.path.expanduser(parts[1].strip())

    print("Error: No wallpaper definition found in hyprpaper.conf")
    return None

def hex_from_argb(argb, force_transparent=False):
    r, g, b, a = 0, 0, 0, 255
    if isinstance(argb, (list, tuple)):
        if len(argb) >= 3:
            r, g, b = argb[0], argb[1], argb[2]
        if len(argb) >= 4:
            a = argb[3]
    else:
        raw_a = (argb >> 24) & 0xFF
        a = raw_a if raw_a > 0 else 255
        r = (argb >> 16) & 0xFF
        g = (argb >> 8) & 0xFF
        b = argb & 0xFF

    alpha = "00" if force_transparent else f"{int(a):02x}"
    return f"rgba({int(r):02x}{int(g):02x}{int(b):02x}{alpha})"

def qt_hex_from_argb(argb, force_transparent=False):
    r, g, b, a = 0, 0, 0, 255
    if isinstance(argb, (list, tuple)):
        if len(argb) >= 3:
            r, g, b = argb[0], argb[1], argb[2]
        if len(argb) >= 4:
            a = argb[3]
    else:
        raw_a = (argb >> 24) & 0xFF
        a = raw_a if raw_a > 0 else 255
        r = (argb >> 16) & 0xFF
        g = (argb >> 8) & 0xFF
        b = argb & 0xFF

    alpha_hex = "00" if force_transparent else f"{int(a):02x}"
    return f"#{alpha_hex}{int(r):02x}{int(g):02x}{int(b):02x}"

def simple_hex_from_argb(argb):
    """Returns standard #RRGGBB format for terminals"""
    r, g, b = 0, 0, 0
    if isinstance(argb, (list, tuple)):
        if len(argb) >= 3:
            r, g, b = argb[0], argb[1], argb[2]
    else:
        # Assume int
        r = (argb >> 16) & 0xFF
        g = (argb >> 8) & 0xFF
        b = argb & 0xFF
    return f"#{int(r):02x}{int(g):02x}{int(b):02x}"

def find_optimal_clock_position(image_path, widget_w=300, widget_h=150, padding=50):
    print("Analyzing wallpaper for optimal clock placement...")

    screen_w, screen_h = get_screen_resolution()
    print(f"Target Screen Resolution: {screen_w}x{screen_h}")

    try:
        coords, _ = find_least_busy_region(
            image_path,
            region_width=widget_w,
            region_height=widget_h,
            screen_width=screen_w,
            screen_height=screen_h,
            horizontal_padding=padding,
            vertical_padding=padding,
            verbose=True
        )

        print(f"Optimal Spot: X:{coords[0]}, Y:{coords[1]}")
        return coords[0], coords[1]

    except Exception as e:
        print(f"Error finding placement: {e}")
        return padding, padding

def generate_palette(image_path, is_dark=True, cyberdeck=False):
    if not os.path.exists(image_path):
        print(f"Error: Image not found at {image_path}")
        return

    try:
        clock_x, clock_y = find_optimal_clock_position(image_path)

        qs_settings = os.path.expanduser("~/.config/quickshell/settings.json")
        active_skin = "hacker"
        if os.path.exists(qs_settings):
            with open(qs_settings, encoding="utf-8") as sf:
                active_skin = json.load(sf).get("skin", "hacker")
        skin_pal = SKINS.get(active_skin, {}).get("palette", {}).get("dark" if is_dark else "light")
        if cyberdeck and is_dark and not skin_pal:
            top_colors = []
            palette = {
                "source_color": 0xFF00FF41,
                "is_dark": True,
                "primary": 0xFF00FF41,
                "on_primary": 0xFF05080A,
                "primary_container": 0xFF003812,
                "on_primary_container": 0xFFB8FFCB,
                "inverse_primary": 0xFF003B14,
                "primary_fixed": 0xFFB8FFCB,
                "primary_fixed_dim": 0xFF00FF41,
                "on_primary_fixed": 0xFF05080A,
                "on_primary_fixed_variant": 0xFF004D1A,
                "secondary": 0xFF00F0FF,
                "on_secondary": 0xFF05080A,
                "secondary_container": 0xFF00363D,
                "on_secondary_container": 0xFFC2FBFF,
                "secondary_fixed": 0xFFC2FBFF,
                "secondary_fixed_dim": 0xFF00F0FF,
                "on_secondary_fixed": 0xFF05080A,
                "on_secondary_fixed_variant": 0xFF004C54,
                "tertiary": 0xFFFFB000,
                "on_tertiary": 0xFF05080A,
                "tertiary_container": 0xFF422C00,
                "on_tertiary_container": 0xFFFFE4B3,
                "tertiary_fixed": 0xFFFFE4B3,
                "tertiary_fixed_dim": 0xFFFFB000,
                "on_tertiary_fixed": 0xFF05080A,
                "on_tertiary_fixed_variant": 0xFF5C3D00,
                "error": 0xFFFF2A6D,
                "on_error": 0xFF05080A,
                "error_container": 0xFF4A061E,
                "on_error_container": 0xFFFFD6E2,
                "accent_cyan": 0xFF00F0FF,
                "accent_sapphire": 0xFF00C896,
                "accent_mauve": 0xFF00F0FF,
                "accent_peach": 0xFFFFB000,
                "accent_yellow": 0xFFFFB000,
                "accent_green": 0xFF00FF41,
                "accent_red": 0xFFFF2A6D,
                "background": 0xFF05080A,
                "on_background": 0xFFD8FFE4,
                "surface": 0xFF05080A,
                "on_surface": 0xFFD8FFE4,
                "text_subtle": 0xFF9BE8B8,
                "text_muted": 0xFF4F7D65,
                "surface_dim": 0xFF05080A,
                "surface_bright": 0xFF15241E,
                "surface_container_lowest": 0xFF030507,
                "surface_container_low": 0xFF070C0E,
                "surface_container": 0xFF0A0F0D,
                "surface_container_high": 0xFF0F1815,
                "surface_container_highest": 0xFF15221E,
                "inverse_surface": 0xFFD8FFE4,
                "inverse_on_surface": 0xFF05080A,
                "surface_variant": 0xFF0C1C16,
                "on_surface_variant": 0xFF7AB896,
                "outline": 0x6600FF41,
                "outline_variant": 0xFF0E291D,
                "shadow": 0xFF000000,
                "scrim": 0xFF000000,
                "surface_tint": 0xFF00FF41,
                "notif": 0xFF070C0E,
            }
        elif cyberdeck and not is_dark:
            top_colors = []
            palette = {
                "source_color": 0xFF007A3D,
                "is_dark": False,
                "primary": 0xFF007A3D,
                "on_primary": 0xFFF5FAF7,
                "primary_container": 0xFFC5EBDA,
                "on_primary_container": 0xFF042615,
                "inverse_primary": 0xFF00FF41,
                "primary_fixed": 0xFFC5EBDA,
                "primary_fixed_dim": 0xFF007A3D,
                "on_primary_fixed": 0xFF042615,
                "on_primary_fixed_variant": 0xFF005C2E,
                "secondary": 0xFF00708A,
                "on_secondary": 0xFFF5FAF7,
                "secondary_container": 0xFFC4E7F0,
                "on_secondary_container": 0xFF03232B,
                "secondary_fixed": 0xFFC4E7F0,
                "secondary_fixed_dim": 0xFF00708A,
                "on_secondary_fixed": 0xFF03232B,
                "on_secondary_fixed_variant": 0xFF005366,
                "tertiary": 0xFFB05C00,
                "on_tertiary": 0xFFFDFBF7,
                "tertiary_container": 0xFFFCE2C2,
                "on_tertiary_container": 0xFF331B00,
                "tertiary_fixed": 0xFFFCE2C2,
                "tertiary_fixed_dim": 0xFFB05C00,
                "on_tertiary_fixed": 0xFF331B00,
                "on_tertiary_fixed_variant": 0xFF7A4000,
                "error": 0xFFC4184F,
                "on_error": 0xFFFFF5F8,
                "error_container": 0xFFFFD6E2,
                "on_error_container": 0xFF420418,
                "accent_cyan": 0xFF00708A,
                "accent_sapphire": 0xFF006E5B,
                "accent_mauve": 0xFF00708A,
                "accent_peach": 0xFFB05C00,
                "accent_yellow": 0xFFB05C00,
                "accent_green": 0xFF007A3D,
                "accent_red": 0xFFC4184F,
                "background": 0xFFEDF5F1,
                "on_background": 0xFF071C13,
                "surface": 0xFFEDF5F1,
                "on_surface": 0xFF071C13,
                "text_subtle": 0xFF1F4E3A,
                "text_muted": 0xFF4E7866,
                "surface_dim": 0xFFDDEAE3,
                "surface_bright": 0xFFF7FBF9,
                "surface_container_lowest": 0xFFF6FBF8,
                "surface_container_low": 0xFFE8F2ED,
                "surface_container": 0xFFE0ECE6,
                "surface_container_high": 0xFFD5E4DC,
                "surface_container_highest": 0xFFC9DDD3,
                "inverse_surface": 0xFF071C13,
                "inverse_on_surface": 0xFFEDF5F1,
                "surface_variant": 0xFFD2E4DB,
                "on_surface_variant": 0xFF285944,
                "outline": 0x99007A3D,
                "outline_variant": 0xFFA8C6B7,
                "shadow": 0xFF000000,
                "scrim": 0xFF000000,
                "surface_tint": 0xFF007A3D,
                "notif": 0xFFE8F2ED,
            }
        else:
            img = Image.open(image_path)
            img = img.convert("RGBA")
            img.thumbnail((128, 128))

            pixels = list(img.getdata())
            pixel_list = [list(p) for p in pixels]

            colors = QuantizeCelebi(pixel_list, 128)
            top_colors = Score.score(colors)

            if not top_colors:
                return

            source_color_int = top_colors[0]
            hct = Hct.from_int(source_color_int)
            scheme = SchemeTonalSpot(hct, is_dark, 0.0)

            p_primary = getattr(scheme, 'primary_palette', None)
            p_secondary = getattr(scheme, 'secondary_palette', None)
            p_tertiary = getattr(scheme, 'tertiary_palette', None) or p_primary
            p_neutral = getattr(scheme, 'neutral_palette', None)
            p_neutral_variant = getattr(scheme, 'neutral_variant_palette', None)
            p_error = TonalPalette.from_int(0xFFB3261E)

            if not p_primary: return

            # color harmony accents derived from wallpaper with high chroma
            base_hue = hct.hue
            base_chroma = max(hct.chroma, 60.0)

            acc_cyan = Hct.from_hct((base_hue + 180) % 360, max(base_chroma * 1.3, 75.0), 80 if is_dark else 32).to_int()
            acc_sapphire = Hct.from_hct((base_hue + 215) % 360, max(base_chroma * 1.3, 75.0), 80 if is_dark else 32).to_int()
            acc_mauve = Hct.from_hct((base_hue + 290) % 360, max(base_chroma * 1.3, 75.0), 80 if is_dark else 34).to_int()
            acc_peach = Hct.from_hct((base_hue + 35) % 360, max(base_chroma * 1.3, 75.0), 82 if is_dark else 36).to_int()
            acc_yellow = Hct.from_hct((base_hue + 75) % 360, max(base_chroma * 1.3, 75.0), 84 if is_dark else 34).to_int()
            acc_green = Hct.from_hct((base_hue + 130) % 360, max(base_chroma * 1.3, 75.0), 80 if is_dark else 30).to_int()
            acc_red = Hct.from_hct(20.0, 85.0, 80 if is_dark else 34).to_int()

            prim_dark = Hct.from_hct(base_hue, max(base_chroma * 1.25, 75.0), 78).to_int()
            prim_light = Hct.from_hct(base_hue, max(base_chroma * 1.25, 80.0), 36).to_int()
            sec_dark = Hct.from_hct((base_hue + 30) % 360, max(base_chroma * 1.15, 70.0), 78).to_int()
            sec_light = Hct.from_hct((base_hue + 30) % 360, max(base_chroma * 1.15, 75.0), 36).to_int()
            tert_dark = Hct.from_hct((base_hue + 60) % 360, max(base_chroma * 1.15, 70.0), 78).to_int()
            tert_light = Hct.from_hct((base_hue + 60) % 360, max(base_chroma * 1.15, 75.0), 36).to_int()

            if is_dark:
                palette = {
                    "source_color": source_color_int,
                    "is_dark": True,
                    "primary": prim_dark,
                    "on_primary": Hct.from_hct(base_hue, 40.0, 10).to_int(),
                    "primary_container": Hct.from_hct(base_hue, max(base_chroma * 0.9, 50.0), 28).to_int(),
                    "on_primary_container": Hct.from_hct(base_hue, 30.0, 92).to_int(),
                    "inverse_primary": prim_light,
                    "primary_fixed": Hct.from_hct(base_hue, max(base_chroma * 1.1, 65.0), 90).to_int(),
                    "primary_fixed_dim": prim_dark,
                    "on_primary_fixed": Hct.from_hct(base_hue, 50.0, 10).to_int(),
                    "on_primary_fixed_variant": Hct.from_hct(base_hue, 40.0, 30).to_int(),
                    "secondary": sec_dark,
                    "on_secondary": Hct.from_hct(base_hue, 40.0, 10).to_int(),
                    "secondary_container": Hct.from_hct((base_hue + 30) % 360, 45.0, 28).to_int(),
                    "on_secondary_container": Hct.from_hct((base_hue + 30) % 360, 30.0, 92).to_int(),
                    "secondary_fixed": Hct.from_hct((base_hue + 30) % 360, 65.0, 90).to_int(),
                    "secondary_fixed_dim": sec_dark,
                    "on_secondary_fixed": Hct.from_hct((base_hue + 30) % 360, 50.0, 10).to_int(),
                    "on_secondary_fixed_variant": Hct.from_hct((base_hue + 30) % 360, 40.0, 30).to_int(),
                    "tertiary": tert_dark,
                    "on_tertiary": Hct.from_hct(base_hue, 40.0, 10).to_int(),
                    "tertiary_container": Hct.from_hct((base_hue + 60) % 360, 45.0, 28).to_int(),
                    "on_tertiary_container": Hct.from_hct((base_hue + 60) % 360, 30.0, 92).to_int(),
                    "tertiary_fixed": Hct.from_hct((base_hue + 60) % 360, 65.0, 90).to_int(),
                    "tertiary_fixed_dim": tert_dark,
                    "on_tertiary_fixed": Hct.from_hct((base_hue + 60) % 360, 50.0, 10).to_int(),
                    "on_tertiary_fixed_variant": Hct.from_hct((base_hue + 60) % 360, 40.0, 30).to_int(),
                    "error": Hct.from_hct(20.0, 85.0, 80).to_int(),
                    "on_error": Hct.from_hct(20.0, 60.0, 10).to_int(),
                    "error_container": Hct.from_hct(20.0, 70.0, 30).to_int(),
                    "on_error_container": Hct.from_hct(20.0, 30.0, 92).to_int(),
                    "accent_cyan": acc_cyan,
                    "accent_sapphire": acc_sapphire,
                    "accent_mauve": acc_mauve,
                    "accent_peach": acc_peach,
                    "accent_yellow": acc_yellow,
                    "accent_green": acc_green,
                    "accent_red": acc_red,
                    "background": Hct.from_hct(base_hue, 8.0, 2).to_int(),
                    "on_background": Hct.from_hct(base_hue, 6.0, 98).to_int(),
                    "surface": Hct.from_hct(base_hue, 10.0, 3).to_int(),
                    "on_surface": Hct.from_hct(base_hue, 6.0, 98).to_int(),
                    "text_subtle": Hct.from_hct(base_hue, 15.0, 88).to_int(),
                    "text_muted": Hct.from_hct(base_hue, 18.0, 75).to_int(),
                    "surface_dim": Hct.from_hct(base_hue, 10.0, 2).to_int(),
                    "surface_bright": Hct.from_hct(base_hue, 12.0, 16).to_int(),
                    "surface_container_lowest": Hct.from_hct(base_hue, 10.0, 1).to_int(),
                    "surface_container_low": Hct.from_hct(base_hue, 10.0, 4).to_int(),
                    "surface_container": Hct.from_hct(base_hue, 10.0, 7).to_int(),
                    "surface_container_high": Hct.from_hct(base_hue, 12.0, 11).to_int(),
                    "surface_container_highest": Hct.from_hct(base_hue, 14.0, 16).to_int(),
                    "inverse_surface": Hct.from_hct(base_hue, 8.0, 92).to_int(),
                    "inverse_on_surface": Hct.from_hct(base_hue, 10.0, 10).to_int(),
                    "surface_variant": Hct.from_hct(base_hue, 25.0, 15).to_int(),
                    "on_surface_variant": Hct.from_hct(base_hue, 20.0, 75).to_int(),
                    "outline": Hct.from_hct(base_hue, 30.0, 50).to_int(),
                    "outline_variant": Hct.from_hct(base_hue, 25.0, 25).to_int(),
                    "shadow": p_neutral.tone(0),
                    "scrim": p_neutral.tone(0),
                    "surface_tint": prim_dark,
                    "notif": Hct.from_hct(base_hue, 10.0, 4).to_int(),
                }
            else:
                palette = {
                    "source_color": source_color_int,
                    "is_dark": False,
                    "primary": prim_light,
                    "on_primary": Hct.from_hct(base_hue, 10.0, 100).to_int(),
                    "primary_container": Hct.from_hct(base_hue, max(base_chroma * 0.9, 45.0), 92).to_int(),
                    "on_primary_container": Hct.from_hct(base_hue, 60.0, 8).to_int(),
                    "inverse_primary": prim_dark,
                    "primary_fixed": Hct.from_hct(base_hue, max(base_chroma * 1.1, 65.0), 90).to_int(),
                    "primary_fixed_dim": prim_light,
                    "on_primary_fixed": Hct.from_hct(base_hue, 50.0, 8).to_int(),
                    "on_primary_fixed_variant": Hct.from_hct(base_hue, 40.0, 25).to_int(),
                    "secondary": sec_light,
                    "on_secondary": Hct.from_hct((base_hue + 30) % 360, 10.0, 100).to_int(),
                    "secondary_container": Hct.from_hct((base_hue + 30) % 360, 45.0, 92).to_int(),
                    "on_secondary_container": Hct.from_hct((base_hue + 30) % 360, 60.0, 8).to_int(),
                    "secondary_fixed": Hct.from_hct((base_hue + 30) % 360, 65.0, 90).to_int(),
                    "secondary_fixed_dim": sec_light,
                    "on_secondary_fixed": Hct.from_hct((base_hue + 30) % 360, 50.0, 8).to_int(),
                    "on_secondary_fixed_variant": Hct.from_hct((base_hue + 30) % 360, 40.0, 25).to_int(),
                    "tertiary": tert_light,
                    "on_tertiary": Hct.from_hct((base_hue + 60) % 360, 10.0, 100).to_int(),
                    "tertiary_container": Hct.from_hct((base_hue + 60) % 360, 45.0, 92).to_int(),
                    "on_tertiary_container": Hct.from_hct((base_hue + 60) % 360, 60.0, 8).to_int(),
                    "tertiary_fixed": Hct.from_hct((base_hue + 60) % 360, 65.0, 90).to_int(),
                    "tertiary_fixed_dim": tert_light,
                    "on_tertiary_fixed": Hct.from_hct((base_hue + 60) % 360, 50.0, 8).to_int(),
                    "on_tertiary_fixed_variant": Hct.from_hct((base_hue + 60) % 360, 40.0, 25).to_int(),
                    "error": Hct.from_hct(20.0, 90.0, 36).to_int(),
                    "on_error": Hct.from_hct(20.0, 10.0, 100).to_int(),
                    "error_container": Hct.from_hct(20.0, 60.0, 92).to_int(),
                    "on_error_container": Hct.from_hct(20.0, 70.0, 8).to_int(),
                    "accent_cyan": acc_cyan,
                    "accent_sapphire": acc_sapphire,
                    "accent_mauve": acc_mauve,
                    "accent_peach": acc_peach,
                    "accent_yellow": acc_yellow,
                    "accent_green": acc_green,
                    "accent_red": acc_red,
                    "background": Hct.from_hct(base_hue, 6.0, 98).to_int(),
                    "on_background": Hct.from_hct(base_hue, 20.0, 2).to_int(),
                    "surface": Hct.from_hct(base_hue, 8.0, 98).to_int(),
                    "on_surface": Hct.from_hct(base_hue, 20.0, 2).to_int(),
                    "text_subtle": Hct.from_hct(base_hue, 25.0, 14).to_int(),
                    "text_muted": Hct.from_hct(base_hue, 25.0, 28).to_int(),
                    "surface_dim": Hct.from_hct(base_hue, 8.0, 88).to_int(),
                    "surface_bright": Hct.from_hct(base_hue, 8.0, 99).to_int(),
                    "surface_container_lowest": Hct.from_hct(base_hue, 6.0, 100).to_int(),
                    "surface_container_low": Hct.from_hct(base_hue, 8.0, 96).to_int(),
                    "surface_container": Hct.from_hct(base_hue, 8.0, 93).to_int(),
                    "surface_container_high": Hct.from_hct(base_hue, 10.0, 89).to_int(),
                    "surface_container_highest": Hct.from_hct(base_hue, 12.0, 84).to_int(),
                    "inverse_surface": Hct.from_hct(base_hue, 10.0, 15).to_int(),
                    "inverse_on_surface": Hct.from_hct(base_hue, 6.0, 96).to_int(),
                    "surface_variant": Hct.from_hct(base_hue, 18.0, 88).to_int(),
                    "on_surface_variant": Hct.from_hct(base_hue, 25.0, 16).to_int(),
                    "outline": Hct.from_hct(base_hue, 25.0, 40).to_int(),
                    "outline_variant": Hct.from_hct(base_hue, 15.0, 75).to_int(),
                    "shadow": p_neutral.tone(0),
                    "scrim": p_neutral.tone(0),
                    "surface_tint": prim_light,
                    "notif": Hct.from_hct(base_hue, 8.0, 96).to_int(),
                }

        # --- Write Hyprland Colors ---
        os.makedirs(os.path.dirname(HYPR_COLORS_FILE), exist_ok=True)
        with open(HYPR_COLORS_FILE, "w") as f:
            f.write(f"$is_dark = {'true' if is_dark else 'false'}\n\n")
            for name, value in sorted(palette.items()):
                if name == "is_dark": continue
                make_transparent = (name == "background")
                color_str = hex_from_argb(value, force_transparent=make_transparent)
                f.write(f"$image = {image_path}\n")
                f.write(f"${name} = {color_str}\n")
                f.write("\n")
            f.write(f"$clock_x = {clock_x}\n")
            f.write(f"$clock_y = {clock_y}\n")

        # --- Write Hyprland Lua Colors ---
        with open(HYPR_LUA_COLORS_FILE, "w") as f:
            f.write("return {\n")
            f.write(f"    is_dark = {'true' if is_dark else 'false'},\n")
            for name, value in sorted(palette.items()):
                if name == "is_dark": continue
                color_str = hex_from_argb(value, force_transparent=False)
                f.write(f"    {name} = \"{color_str}\",\n")
            f.write("}\n")

        # --- Write Quickshell Colors ---
        os.makedirs(os.path.dirname(QS_COLORS_FILE), exist_ok=True)
        json_data = {}
        for name, value in palette.items():
            if name == "is_dark":
                json_data["is_dark"] = value
                continue
            make_transparent = (name == "background")
            json_data[name] = qt_hex_from_argb(value, force_transparent=make_transparent)

        json_data["suggested_clock_x"] = clock_x
        json_data["suggested_clock_y"] = clock_y

        with open(QS_COLORS_FILE, "w") as f:
            json.dump(json_data, f, indent=4)

        if skin_pal:
            def _argb(hx):
                h = hx.lstrip("#")
                if len(h) == 6:
                    return int("FF" + h, 16)
                return int(h, 16)
            for k, v in skin_pal.items():
                palette[k] = _argb(v)
            if "surface" in skin_pal:
                palette["background"] = _argb(skin_pal["surface"])
            if "accent_cyan" in skin_pal:
                palette["secondary"] = _argb(skin_pal["accent_cyan"])
            if "accent_red" in skin_pal:
                palette["error"] = _argb(skin_pal["accent_red"])

        # --- Write Kitty Colors ---
        os.makedirs(os.path.dirname(KITTY_COLORS_FILE), exist_ok=True)

        if False:
            kitty_map = {
                "background": 0xFF05080A,
                "foreground": 0xFFD8FFE4,
                "selection_foreground": 0xFF05080A,
                "selection_background": 0xFF00FF41,
                "cursor": 0xFF00FF41,
                "cursor_text_color": 0xFF05080A,
                "color0": 0xFF0A0F0D,
                "color1": 0xFFFF2A6D,
                "color2": 0xFF00FF41,
                "color3": 0xFFFFB000,
                "color4": 0xFF00C896,
                "color5": 0xFF00F0FF,
                "color6": 0xFF00F0FF,
                "color7": 0xFFD8FFE4,
                "color8": 0xFF4F7D65,
                "color9": 0xFFFF5588,
                "color10": 0xFF55FF7A,
                "color11": 0xFFFFCC44,
                "color12": 0xFF33FFD1,
                "color13": 0xFF66F6FF,
                "color14": 0xFF66F6FF,
                "color15": 0xFFFFFFFF,
            }
        elif cyberdeck and not is_dark:
            kitty_map = {
                "background": 0xFFEDF5F1,
                "foreground": 0xFF071C13,
                "selection_foreground": 0xFFF5FAF7,
                "selection_background": 0xFF007A3D,
                "cursor": 0xFF007A3D,
                "cursor_text_color": 0xFFF5FAF7,
                "color0": 0xFFE0ECE6,
                "color1": 0xFFC4184F,
                "color2": 0xFF007A3D,
                "color3": 0xFFB05C00,
                "color4": 0xFF006E5B,
                "color5": 0xFF00708A,
                "color6": 0xFF00708A,
                "color7": 0xFF1F4E3A,
                "color8": 0xFF4E7866,
                "color9": 0xFFD92B63,
                "color10": 0xFF00964B,
                "color11": 0xFFC96B00,
                "color12": 0xFF008A73,
                "color13": 0xFF008AA8,
                "color14": 0xFF008AA8,
                "color15": 0xFF071C13,
            }
        else:
            extracted_hcts = [Hct.from_int(c) for c in top_colors]
            avg_chroma = sum([c.chroma for c in extracted_hcts]) / len(extracted_hcts) if extracted_hcts else 40.0
            theme_chroma = max(avg_chroma, 48.0)

            ansi_targets = [25.0, 140.0, 85.0, 260.0, 320.0, 195.0]

            generated_pairs = []
            kitty_tone = 80.0 if is_dark else 40.0
            kitty_bright_tone = 90.0 if is_dark else 30.0

            for target_hue in ansi_targets:
                best_match = None
                min_dist = 360.0

                for cand in extracted_hcts:
                    dist = abs(cand.hue - target_hue)
                    if dist > 180: dist = 360 - dist
                    if dist < min_dist:
                        min_dist = dist
                        best_match = cand

                if best_match and min_dist < 45:
                    acc = Hct.from_hct(best_match.hue, max(best_match.chroma, 40.0), kitty_tone).to_int()
                    bright_acc = Hct.from_hct(best_match.hue, max(best_match.chroma, 40.0), kitty_bright_tone).to_int()
                else:
                    acc = Hct.from_hct(target_hue, theme_chroma, kitty_tone).to_int()
                    bright_acc = Hct.from_hct(target_hue, theme_chroma, kitty_bright_tone).to_int()

                generated_pairs.append((acc, bright_acc))

            random.shuffle(generated_pairs)

            kitty_map = {}
            kitty_map["background"] = palette["background"]
            kitty_map["foreground"] = palette["on_background"]
            kitty_map["selection_foreground"] = palette["on_primary"]
            kitty_map["selection_background"] = palette["primary_fixed_dim"]
            kitty_map["cursor"] = palette["primary"]
            kitty_map["cursor_text_color"] = palette["on_primary"]

            kitty_map["color0"] = palette["surface_container"]
            kitty_map["color7"] = palette["on_surface"]
            kitty_map["color8"] = palette["surface_variant"]
            kitty_map["color15"] = palette["inverse_surface"]

            for i in range(6):
                normal, bright = generated_pairs[i]
                kitty_map[f"color{i+1}"] = normal
                kitty_map[f"color{i+9}"] = bright

        with open(KITTY_COLORS_FILE, "w") as f:
            f.write("# Core Colors\n")
            for key in ["background", "foreground", "selection_foreground", "selection_background", "cursor", "cursor_text_color"]:
                f.write(f"{key:<21} {simple_hex_from_argb(kitty_map[key])}\n")

            f.write("\n# Regular Colors\n")
            for i in range(0, 8):
                key = f"color{i}"
                f.write(f"{key:<7} {simple_hex_from_argb(kitty_map[key])}\n")

            f.write("\n# Bright Colors\n")
            for i in range(8, 16):
                key = f"color{i}"
                f.write(f"{key:<7} {simple_hex_from_argb(kitty_map[key])}\n")

        generate_rofi_theme(image_path, is_dark=is_dark, cyberdeck=False)
        rofi_colors_file = os.path.expanduser("~/.config/rofi/shared/colors.rasi")
        os.makedirs(os.path.dirname(rofi_colors_file), exist_ok=True)
        bg = simple_hex_from_argb(palette["background"])
        bg_alt = simple_hex_from_argb(palette["surface_container"])
        fg = simple_hex_from_argb(palette["on_surface"])
        sel = simple_hex_from_argb(palette["primary"])
        act = simple_hex_from_argb(palette.get("accent_cyan", palette["secondary"]))
        urg = simple_hex_from_argb(palette.get("accent_red", palette["error"]))
        with open(rofi_colors_file, "w") as rf:
            rf.write(
                f"* {{\n"
                f"    background:     {bg}F5;\n"
                f"    background-alt: {bg_alt}FF;\n"
                f"    foreground:     {fg}FF;\n"
                f"    selected:       {sel}FF;\n"
                f"    active:         {act}FF;\n"
                f"    urgent:         {urg}FF;\n"
                f"}}\n"
            )
        generate_gtk_theme(palette, is_dark=is_dark)
        generate_qt_theme(palette, is_dark=is_dark)
        update_settings_file(is_dark=is_dark)
        
        # reload live components
        subprocess.run(["hyprctl", "reload"], check=False)
        subprocess.run(["killall", "-SIGUSR1", "kitty"], check=False)
        subprocess.run(["quickshell", "ipc", "call", "wallpaper", "reload"], check=False)
        
        print(f"Success! Mode: {'dark' if is_dark else 'light'}")

    except Exception as e:
        print(f"Error processing image: {e}")
        import traceback
        traceback.print_exc()

def rgb_tuple_from_argb(argb):
    if isinstance(argb, (list, tuple)):
        return int(argb[0]), int(argb[1]), int(argb[2])
    return (argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF

def generate_qt_theme(palette, is_dark=True):
    kde_globals = os.path.expanduser("~/.config/kdeglobals")
    os.makedirs(os.path.dirname(kde_globals), exist_ok=True)
    
    color_scheme = "BreezeDark" if is_dark else "BreezeLight"
    icon_theme = "breeze-dark" if is_dark else "breeze"
    
    w_bg = rgb_tuple_from_argb(palette["surface"])
    w_fg = rgb_tuple_from_argb(palette["on_surface"])
    v_bg = rgb_tuple_from_argb(palette["surface_container_lowest"])
    v_fg = rgb_tuple_from_argb(palette["on_surface"])
    b_bg = rgb_tuple_from_argb(palette["surface_container"])
    b_fg = rgb_tuple_from_argb(palette["on_surface"])
    s_bg = rgb_tuple_from_argb(palette["primary"])
    s_fg = rgb_tuple_from_argb(palette["on_primary"])
    
    content = f"""[General]
ColorScheme={color_scheme}

[Icons]
Theme={icon_theme}

[Colors:Window]
BackgroundNormal={w_bg[0]},{w_bg[1]},{w_bg[2]}
ForegroundNormal={w_fg[0]},{w_fg[1]},{w_fg[2]}

[Colors:View]
BackgroundNormal={v_bg[0]},{v_bg[1]},{v_bg[2]}
ForegroundNormal={v_fg[0]},{v_fg[1]},{v_fg[2]}

[Colors:Button]
BackgroundNormal={b_bg[0]},{b_bg[1]},{b_bg[2]}
ForegroundNormal={b_fg[0]},{b_fg[1]},{b_fg[2]}

[Colors:Selection]
BackgroundNormal={s_bg[0]},{s_bg[1]},{s_bg[2]}
ForegroundNormal={s_fg[0]},{s_fg[1]},{s_fg[2]}

[Colors:Tooltip]
BackgroundNormal={b_bg[0]},{b_bg[1]},{b_bg[2]}
ForegroundNormal={b_fg[0]},{b_fg[1]},{b_fg[2]}

[Colors:Complementary]
BackgroundNormal={w_bg[0]},{w_bg[1]},{w_bg[2]}
ForegroundNormal={w_fg[0]},{w_fg[1]},{w_fg[2]}

[Colors:Header]
BackgroundNormal={w_bg[0]},{w_bg[1]},{w_bg[2]}
ForegroundNormal={w_fg[0]},{w_fg[1]},{w_fg[2]}
"""
    with open(kde_globals, "w") as f:
        f.write(content)

def update_settings_file(is_dark=True):
    settings_file = os.path.expanduser("~/.config/quickshell/settings.json")
    try:
        data = {}
        if os.path.exists(settings_file):
            with open(settings_file, "r") as f:
                data = json.load(f)
        data["is_dark"] = is_dark
        with open(settings_file, "w") as f:
            json.dump(data, f, indent=4)
    except Exception:
        pass

def generate_gtk_theme(palette, is_dark=True):
    gtk3_dir = os.path.expanduser("~/.config/gtk-3.0")
    gtk4_dir = os.path.expanduser("~/.config/gtk-4.0")
    os.makedirs(gtk3_dir, exist_ok=True)
    os.makedirs(gtk4_dir, exist_ok=True)

    color_scheme = "prefer-dark" if is_dark else "prefer-light"
    gtk_theme = "Adwaita-dark" if is_dark else "Adwaita"
    icon_theme = "breeze-dark" if is_dark else "breeze"

    try:
        subprocess.run(["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", color_scheme], check=False)
        subprocess.run(["gsettings", "set", "org.gnome.desktop.interface", "gtk-theme", gtk_theme], check=False)
        subprocess.run(["gsettings", "set", "org.gnome.desktop.interface", "icon-theme", icon_theme], check=False)
    except Exception:
        pass

    try:
        subprocess.run(["dconf", "write", "/org/gnome/desktop/interface/color-scheme", f"'{color_scheme}'"], check=False)
        subprocess.run(["dconf", "write", "/org/gnome/desktop/interface/gtk-theme", f"'{gtk_theme}'"], check=False)
        subprocess.run(["dconf", "write", "/org/gnome/desktop/interface/icon-theme", f"'{icon_theme}'"], check=False)
    except Exception:
        pass

    try:
        subprocess.run(["hyprctl", "setenv", "COLOR_SCHEME", color_scheme], check=False)
        subprocess.run(["hyprctl", "setenv", "GTK_THEME", gtk_theme], check=False)
        subprocess.run(["hyprctl", "setenv", "QT_QPA_PLATFORMTHEME", "gtk3"], check=False)
        subprocess.run([
            "dbus-update-activation-environment", "--systemd",
            f"COLOR_SCHEME={color_scheme}",
            f"GTK_THEME={gtk_theme}",
            "QT_QPA_PLATFORMTHEME=gtk3",
        ], check=False)
    except Exception:
        pass

    prefer_dark_val = "1" if is_dark else "0"
    ini_content = f"""[Settings]
gtk-theme-name={gtk_theme}
gtk-application-prefer-dark-theme={prefer_dark_val}
gtk-icon-theme-name={icon_theme}
gtk-font-name=Cantarell 11
gtk-cursor-theme-name=Adwaita
gtk-cursor-theme-size=24
"""
    for d in [gtk3_dir, gtk4_dir]:
        with open(os.path.join(d, "settings.ini"), "w") as f:
            f.write(ini_content)

    bg_hex = simple_hex_from_argb(palette["surface"])
    base_hex = simple_hex_from_argb(palette["surface_container_lowest"])
    card_hex = simple_hex_from_argb(palette["surface_container"])
    hover_hex = simple_hex_from_argb(palette["surface_container_high"])
    active_hex = simple_hex_from_argb(palette["surface_container_highest"])
    fg_hex = simple_hex_from_argb(palette["on_surface"])
    primary_hex = simple_hex_from_argb(palette["primary"])
    on_primary_hex = simple_hex_from_argb(palette["on_primary"])
    border_hex = simple_hex_from_argb(palette["outline_variant"])

    gtk_css = f"""/* Generated GTK Material Theme */
@define-color theme_bg_color {bg_hex};
@define-color theme_fg_color {fg_hex};
@define-color theme_base_color {base_hex};
@define-color theme_text_color {fg_hex};
@define-color theme_selected_bg_color {primary_hex};
@define-color theme_selected_fg_color {on_primary_hex};
@define-color theme_view_hover_decoration_color {hover_hex};
@define-color theme_view_active_decoration_color {active_hex};
@define-color borders {border_hex};
@define-color unfocused_borders {border_hex};
@define-color headerbar_bg_color {bg_hex};
@define-color headerbar_fg_color {fg_hex};
@define-color headerbar_border_color {border_hex};
@define-color popover_bg_color {card_hex};
@define-color popover_fg_color {fg_hex};
@define-color dialog_bg_color {bg_hex};
@define-color dialog_fg_color {fg_hex};
@define-color view_bg_color {base_hex};
@define-color view_fg_color {fg_hex};
@define-color card_bg_color {card_hex};
@define-color card_fg_color {fg_hex};
@define-color sidebar_bg_color {card_hex};
@define-color sidebar_fg_color {fg_hex};
@define-color window_bg_color {bg_hex};
@define-color window_fg_color {fg_hex};
@define-color accent_bg_color {primary_hex};
@define-color accent_fg_color {on_primary_hex};
@define-color accent_color {primary_hex};

:root {{
    --window-bg-color: {bg_hex};
    --window-fg-color: {fg_hex};
    --view-bg-color: {base_hex};
    --view-fg-color: {fg_hex};
    --headerbar-bg-color: {bg_hex};
    --headerbar-fg-color: {fg_hex};
    --headerbar-border-color: {border_hex};
    --card-bg-color: {card_hex};
    --card-fg-color: {fg_hex};
    --popover-bg-color: {card_hex};
    --popover-fg-color: {fg_hex};
    --dialog-bg-color: {bg_hex};
    --dialog-fg-color: {fg_hex};
    --sidebar-bg-color: {card_hex};
    --sidebar-fg-color: {fg_hex};
    --accent-bg-color: {primary_hex};
    --accent-fg-color: {on_primary_hex};
    --accent-color: {primary_hex};
}}

window, .background, window.thunar, .thunar {{
    background-color: @theme_bg_color;
    color: @theme_fg_color;
}}

view, textview, treeview, iconview, .view {{
    background-color: @theme_base_color;
    color: @theme_text_color;
}}

headerbar, .titlebar, headerbar.titlebar, toolbar, .toolbar, menubar, .menubar {{
    background-color: @headerbar_bg_color;
    color: @headerbar_fg_color;
    border-color: @headerbar_border_color;
}}

menubar > menuitem, .menubar > menuitem {{
    color: @headerbar_fg_color;
}}

.sidebar, .source-list, placessidebar, placessidebar list, placessidebar .view, .thunar .standard-view .view {{
    background-color: @sidebar_bg_color;
    color: @sidebar_fg_color;
}}

.path-bar-box, .location-bar, .path-bar, pathbar {{
    background-color: @headerbar_bg_color;
    color: @headerbar_fg_color;
}}

pathbar button, .path-bar button {{
    background-color: @card_bg_color;
    color: @theme_fg_color;
    border-color: @borders;
}}

entry, .entry {{
    background-color: @theme_base_color;
    color: @theme_text_color;
    border-color: @borders;
}}

button, .button {{
    background-color: @card_bg_color;
    color: @theme_fg_color;
    border-color: @borders;
}}

button:hover, .button:hover {{
    background-color: @theme_view_hover_decoration_color;
}}

notebook, notebook tab, notebook > header {{
    background-color: @theme_bg_color;
    color: @theme_fg_color;
}}

/* Context Menus and Popovers */
window.popup,
window.popup.background,
window.background.popup {{
    background-color: transparent;
}}

menu,
.menu,
.context-menu,
menu.context-menu,
window.popup menu,
popover,
.popover,
popover.menu,
popover > contents {{
    background-color: @card_bg_color;
    color: @theme_fg_color;
    border: 1px solid @borders;
    border-radius: 8px;
    padding: 4px;
}}

menuitem,
.menuitem,
menu menuitem,
.menu menuitem {{
    background-color: transparent;
    color: @theme_fg_color;
    padding: 6px 10px;
    border-radius: 4px;
    min-height: 20px;
}}

menuitem:hover,
menuitem:selected,
.menuitem:hover,
.menuitem:selected,
menu menuitem:hover,
menu menuitem:selected {{
    background-color: @theme_selected_bg_color;
    color: @theme_selected_fg_color;
}}

menuitem:disabled,
menuitem:insensitive,
.menuitem:disabled,
.menuitem:insensitive,
menu menuitem:disabled,
menu menuitem:insensitive {{
    color: @unfocused_borders;
    background-color: transparent;
}}

menu separator,
.menu separator,
popover separator {{
    background-color: @borders;
    min-height: 1px;
    margin: 4px 0;
}}

/* File Chooser Dialogs & Popups */
dialog,
window.dialog,
filechooserdialog,
.dialog,
messagedialog {{
    background-color: @theme_bg_color;
    color: @theme_fg_color;
}}

dialog .dialog-action-area,
dialog .action-area,
actionbar,
.actionbar,
.action-bar {{
    background-color: @headerbar_bg_color;
    color: @theme_fg_color;
    border-color: @borders;
}}

filechooser,
filechooser .view,
filechooser treeview,
filechooser list,
filechooser .sidebar {{
    background-color: @theme_base_color;
    color: @theme_text_color;
}}

filechooser .path-bar {{
    background-color: @headerbar_bg_color;
    color: @theme_fg_color;
}}

/* Dropdowns, Comboboxes, Lists */
combobox,
combobox button,
.combo {{
    background-color: @card_bg_color;
    color: @theme_fg_color;
    border-color: @borders;
}}

combobox window.popup,
combobox menu,
combobox popover {{
    background-color: @card_bg_color;
    color: @theme_fg_color;
}}

list,
listbox,
.list {{
    background-color: @theme_base_color;
    color: @theme_text_color;
}}

row,
list row,
listbox row {{
    color: @theme_text_color;
}}

row:hover,
list row:hover,
listbox row:hover {{
    background-color: @theme_view_hover_decoration_color;
}}

row:selected,
list row:selected,
listbox row:selected,
treeview:selected {{
    background-color: @theme_selected_bg_color;
    color: @theme_selected_fg_color;
}}

/* Tooltips and Scrollbars */
tooltip,
tooltip.background,
.tooltip {{
    background-color: @card_bg_color;
    color: @theme_fg_color;
    border: 1px solid @borders;
    border-radius: 6px;
    padding: 4px 8px;
}}

scrollbar slider {{
    background-color: @borders;
    border-radius: 4px;
    min-width: 6px;
    min-height: 6px;
}}

scrollbar slider:hover {{
    background-color: @theme_view_hover_decoration_color;
}}

scrollbar slider:active {{
    background-color: @theme_selected_bg_color;
}}
"""
    for d in [gtk3_dir, gtk4_dir]:
        with open(os.path.join(d, "gtk.css"), "w") as f:
            f.write(gtk_css)

if __name__ == "__main__":
    wp_path = None
    mode = "dark"

    # read existing theme mode
    if os.path.exists(THEME_MODE_FILE):
        try:
            with open(THEME_MODE_FILE, "r") as f:
                saved = f.read().strip().lower()
                if saved in ["cyberdeck", "dark", "light"]:
                    mode = saved
        except Exception:
            mode = "cyberdeck"

    # parse arguments
    toggled = False
    skin = current_skin()
    skin_changed = False
    args = iter(sys.argv[1:])
    for arg in args:
        if arg == "--skin":
            requested = next(args, "")
            if requested in SKIN_WALLS:
                skin, skin_changed = requested, True
            continue
        if arg == "--toggle":
            mode = "light" if mode in ["cyberdeck", "dark"] else "cyberdeck"
            toggled = True
        elif arg == "--cyberdeck":
            mode = "cyberdeck"
        elif arg == "--dark":
            mode = "dark"
        elif arg == "--light":
            mode = "light"
        elif os.path.exists(arg):
            wp_path = os.path.abspath(arg)

    write_skin_files(skin)

    # save active mode
    os.makedirs(os.path.dirname(THEME_MODE_FILE), exist_ok=True)
    with open(THEME_MODE_FILE, "w") as f:
        f.write(mode + "\n")

    is_dark_mode = (mode != "light")

    # Swap to the skin's wallpaper on skin change, mode toggle, or when a generated wall is active
    cur_wall = get_wallpaper_path(HYPRPAPER_CONF)
    prefixes = tuple(prefix + "_" for prefix, _ in SKIN_WALLS.values())
    using_generated = (not cur_wall) or (not os.path.exists(cur_wall)) or os.path.basename(cur_wall).startswith(prefixes)
    if not wp_path and (skin_changed or toggled or using_generated or mode in ["cyberdeck", "light"]):
        wp_path = ensure_skin_wallpaper(skin, is_dark=is_dark_mode)
        write_hyprpaper_conf(wp_path)
    elif not wp_path:
        wp_path = cur_wall

    if wp_path and os.path.exists(wp_path):
        generate_palette(wp_path, is_dark=is_dark_mode, cyberdeck=(mode in ["cyberdeck", "light"]))
    else:
        print(f"Error: No valid wallpaper found. Checked {wp_path} and {HYPRPAPER_CONF}")
