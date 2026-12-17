# larpmaxer — Hyprland & Quickshell Desktop Environment

A skinnable, shader-enhanced Hyprland and Quickshell desktop environment for Arch Linux featuring procedural wallpapers, real-time HUD telemetry, audio visualization, animated boot overlays, and dynamic Material You theming.

---


> [!NOTE]
> **Display Scaling**
> Default wallpaper and monitor settings are tuned for a 16" `2560x1600@240Hz` panel scaled at `1.667`.
> To adjust for your monitor, edit the `hl.monitor` block in `~/.config/hypr/hyprland.lua` and run `hyprctl reload`. You can also pass `--width` and `--height` to `./install.sh` when generating procedural wallpapers.
>
> **Light Mode**
> is still experimental and will be worked on later.
---

## Overview

- **Window Manager**: Hyprland (Lua-configured) with custom GLSL screen shaders (`cyberdeck.frag`, `crt_cyberdeck.frag`)
- **Shell & HUD**: Quickshell (QML top bar, telemetry & cyber ticker applets, audio visualizer, process logs, metric graphs, notification center, and animated boot overlays)
- **Skin Engine**: Switchable skins defined in `quickshell/lingo.json` controlling palettes, UI/lock/notification copy, FX styles, animations, boot sequences, and boot audio
- **Procedural Wallpapers**: Python generators for dark and light variants (`circuit`, `blackhole`, `submarine`)
- **Terminal & Launcher**: Kitty, Rofi (Wayland), and Cliphist clipboard manager
- **File Manager**: Thunar with thumbnail previews (`tumbler`, `ffmpegthumbnailer`)
- **Lock & Idle**: Hyprlock and Hypridle with media-playback suppression
- **Networking & VPN**: NetworkManager, Cloudflare WARP quick toggle, and interactive OpenVPN manager

---
## HUD Controls & Welcome FX

### `Super + Alt + N` — HUD Config & Skin Selector (`HudConfigPanel`)
Opens the interactive configuration panel for customizing the desktop shell on the fly:
- **Skin Switcher**: Switch between installed skins defined in `quickshell/lingo.json` — updates palettes, UI/lock/notification copy, FX styles, Hyprland animations, wallpapers, and boot overlays together.
- **HUD Layout**: Toggle and configure desktop telemetry modules (metric graphs, process logs, audio visualizer, ticker).

### `Super + Alt + W` — Welcome Boot Overlay FX
Replays the active skin's full-screen animated boot sequence (`WelcomeSkins.qml`) along with its paired boot sound (`quickshell/sounds/*.wav`). Useful for previewing a skin's boot animation and audio after switching skins or editing `boot` lines in `quickshell/lingo.json`.

---

## Current Skins

| Skin | Wallpaper Generator | Boot Overlay | Boot Sound | FX Style |
| --- | --- | --- | --- | --- |
| **Cyberdeck** | `gen_circuit_wall.py` (`circuit_dark/light.png`) | `WelcomeBootOverlay.qml` | `boot_master.wav` | `crt` |
| **Singularity** | `gen_blackhole_wall.py` (`blackhole_dark/light.png`) | `WelcomeBootOverlaySingularity.qml` | `singularity_boot.wav` | `warp` |
| **Abyss** | `gen_submarine_wall.py` (`submarine_dark/light.png`) | `WelcomeBootOverlayAbyss.qml` | `abyss_boot.wav` | `dive` |

### Screenshots

#### Cyberdeck 
![Cyberdeck Dark](assets/screenshots/cyberdeck_dark.png)
![Cyberdeck Light](assets/screenshots/cyberdeck_light.png)

#### Singularity
![Singularity Dark](assets/screenshots/singularity_dark.png)
![Singularity Light](assets/screenshots/singularity_light.png)

#### Abyss
![Abyss Dark](assets/screenshots/abyss_dark.png)
![Abyss Light](assets/screenshots/abyss_light.png)

## Repository Structure

```text
.
├── hypr/
│   ├── conf/            # colors.conf/lua, skin.conf/lua
│   ├── shaders/         # crt_cyberdeck.frag, cyberdeck.frag
│   ├── scripts/         # wallpaper generators, theme/color scripts, shader/dim/vpn/rofi helpers
│   ├── wallpapers/      # generated dark & light wallpapers (circuit, blackhole, submarine)
│   ├── hyprland.lua     # main Hyprland configuration
│   ├── hypridle.conf    # idle daemon config
│   ├── hyprlock.conf    # lock screen config
│   ├── hyprpaper.conf   # wallpaper daemon config
│   └── theme_mode       # active theme state
├── quickshell/
│   ├── bar/             # top bar applets (workspaces, media, telemetry, ticker, vpn, warp, etc.)
│   ├── components/      # AudioVizCard, MetricGraph, ProcessLogsCard, GlitchText, ScrambleText, etc.
│   ├── overlays/        # WelcomeBootOverlay*, WelcomeSkins, BootSlash, Volume/Brightness OSDs
│   ├── panels/          # HudConfigPanel, ControlPanels, Audio, Wifi, Bluetooth, Calendar, etc.
│   ├── services/        # hud_telemetry.py, AudioVisualizer, HudLayout, Lingo, MetricsHistory, etc.
│   ├── sounds/          # boot and dismiss WAV effects
│   ├── theme/           # Theme.qml
│   ├── background/      # desktop background layer
│   ├── toasts/          # notification toast overlay
│   ├── lingo.json       # skin definitions (meta, palette, fx, hypr, text, boot)
│   ├── colors.json      # active generated palette
│   ├── settings.json    # persisted user settings
│   └── shell.qml        # Quickshell entry point
├── extras/
│   ├── flags/           # brave/chromium/electron Wayland flags
│   ├── fontconfig/      # fonts.conf
│   ├── kitty/           # kitty.conf & colors.conf
│   ├── rofi/            # launcher & clipboard themes
│   └── wireplumber/     # ALSA/WirePlumber config (50-alsa-config.conf)
├── install.sh           # Arch Linux installer
└── README.md
```

---

## Installation

```bash
git clone <your-repo-url> ~/larpskin
cd ~/larpskin
chmod +x install.sh
./install.sh
```

### Installer Options

| Flag | Description |
| --- | --- |
| `--symlink` | Symlink `hypr/` and `quickshell/` from the repo into `~/.config` (default) |
| `--copy` | Copy `hypr/` and `quickshell/` into `~/.config` instead of symlinking |
| `--no-packages` | Skip `pacman`, AUR, and Python package installation |
| `--no-services` | Skip enabling systemd system and user services |
| `--skip-wallpapers` | Keep existing images in `hypr/wallpapers/` without regenerating |
| `--width N` / `--height N` | Override resolution for generated wallpapers |
| `--yes`, `-y` | Pass `--noconfirm` to `pacman` / AUR helper |
| `--dry-run` | Preview actions without modifying the system |

Existing configs in `~/.config` are automatically backed up to `~/.config/larpskin_backup_<timestamp>/`.

Companion configs in `extras/` (`kitty`, `rofi`, `fontconfig`, `wireplumber`, `*-flags.conf`) are copied rather than symlinked so runtime theme generators can update generated color files cleanly.

---

## Keybindings

### Core Navigation
| Shortcut | Action |
| --- | --- |
| `Super + .` | Open all-Keybinds pannel |
| `Super` (tap) | Toggle Rofi application launcher |
| `Super + T` | Open Kitty terminal |
| `Super + Q` / `Super + C` | Close active window |
| `Super + E` | Open Thunar file manager |
| `Super + W` | Open web browser |
| `Super + L` | Lock screen (Hyprlock) |
| `Super + V` | Open clipboard manager |
| `Alt + W` | Open wallpaper selector & theme generator |
| `Super + F` | Toggle fullscreen |
| `Super + Space` | Toggle floating window |
| `Super + Left/Right/Up/Down` | Move focus |
| `Super + [1-9]` | Switch to workspace 1–9 |
| `Super + Shift + [1-9]` | Move window to workspace 1–9 |

### Cyberdeck / HUD & Effects
| Shortcut | Action |
| --- | --- |
| `Super + Alt + N` | Open HUD Config & Skin selector (`HudConfigPanel`) |
| `Super + Alt + S` | Toggle CRT / Cyberdeck GLSL screen shader (`toggle_shader.sh`) |
| `Super + Alt + D` | Toggle screen dim overlay (`toggle_dim.sh`) |
| `Super + Alt + W` | Trigger welcome boot overlay FX |

### Media & Hardware
| Shortcut | Action |
| --- | --- |
| `Print` | Area screenshot |
| `Shift + Print` / `Super + Print` | Fullscreen screenshot |
| `XF86AudioRaiseVolume` / `LowerVolume` | Volume ±5% |
| `XF86AudioMute` / `MicMute` | Toggle output / mic mute |
| `XF86MonBrightnessUp` / `Down` | Brightness ±5% |
| `XF86AudioPlay` / `Next` / `Prev` | Media playback controls |

---

## Skins (`quickshell/lingo.json`)

Pick a skin in the `Super + Alt + N` panel. Each entry under `skins` holds:

| Block | What it controls |
| --- | --- |
| `meta` | Button label, wallpaper prefix and generator, boot overlay, boot sound |
| `palette` | `dark` / `light` colors (omit to derive from the active wallpaper) |
| `fx` | `style` (`crt`, `warp`, `dive`), corner radius, scramble and falling glyphs |
| `hypr` | Window, layer, and workspace animations |
| `text` | UI, lock screen, and notification strings |
| `boot` | Boot screen lines |

**Adding a skin:** copy an existing entry, rename its key, and customize it. Missing `text`, `fx`, `hypr`, and `meta` keys fall back to `hacker`. New wallpaper generators, boot sounds, or boot animations are separate files; a new boot overlay must also be registered in `quickshell/overlays/WelcomeSkins.qml`.

---

## VPN & Proxy Setup

### Cloudflare WARP
- Toggle via the **WARP** applet/tile in the bar or Control Center.
- If not registered yet, run:
  ```bash
  sudo systemctl enable --now warp-svc.service
  warp-cli registration new
  warp-cli mode warp
  ```

### OpenVPN Manager
- Place `.ovpn` profiles in `~/Downloads/vpn/` or `~/vpn/`.
- **Left-click** the VPN applet in the top bar to open the interactive server menu.
- **Right-click** the VPN applet to disconnect.
