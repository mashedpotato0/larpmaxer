# larpskin — Hyprland & Quickshell Desktop Environment

A skinnable, shader-enhanced Hyprland and Quickshell desktop environment for Arch Linux featuring procedural wallpapers, real-time HUD telemetry, audio visualization, animated boot overlays, and dynamic Material You theming.[cite: 3, 4]

---

> [!NOTE]
> **Display Scaling**
> Default wallpaper and monitor settings are tuned for a 16" `2560x1600@240Hz` panel scaled at `1.667`.[cite: 3]
> To adjust for your monitor, edit the `hl.monitor` block in `~/.config/hypr/hyprland.lua` and run `hyprctl reload`.[cite: 3] You can also pass `--width` and `--height` to `./install.sh` when generating procedural wallpapers.[cite: 1]

---

## Overview

- **Window Manager**: Hyprland (Lua-configured) with custom GLSL screen shaders (`cyberdeck.frag`, `crt_cyberdeck.frag`)[cite: 3, 4]
- **Shell & HUD**: Quickshell (QML top bar, telemetry & cyber ticker applets, audio visualizer, process logs, metric graphs, notification center, and animated boot overlays)[cite: 3, 4]
- **Skin Engine**: Switchable skins defined in `quickshell/lingo.json` controlling palettes, UI/lock/notification copy, FX styles, animations, boot sequences, and boot audio[cite: 3]
- **Procedural Wallpapers**: Python generators for dark and light variants (`circuit`, `blackhole`, `submarine`)[cite: 4]
- **Terminal & Launcher**: Kitty, Rofi (Wayland), and Cliphist clipboard manager[cite: 3]
- **File Manager**: Thunar with thumbnail previews (`tumbler`, `ffmpegthumbnailer`)[cite: 2, 3]
- **Lock & Idle**: Hyprlock and Hypridle with media-playback suppression[cite: 3]
- **Networking & VPN**: NetworkManager, Cloudflare WARP quick toggle, and interactive OpenVPN manager[cite: 3]

---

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
```[cite: 3, 4]

---

## Installation

```bash
git clone <your-repo-url> ~/larpskin
cd ~/larpskin
chmod +x install.sh
./install.sh
```[cite: 3]

### Installer Options

| Flag | Description |
| --- | --- |
| `--symlink` | Symlink `hypr/` and `quickshell/` from the repo into `~/.config` (default)[cite: 1] |
| `--copy` | Copy `hypr/` and `quickshell/` into `~/.config` instead of symlinking[cite: 1] |
| `--no-packages` | Skip `pacman`, AUR, and Python package installation[cite: 1] |
| `--no-services` | Skip enabling systemd system and user services[cite: 1] |
| `--skip-wallpapers` | Keep existing images in `hypr/wallpapers/` without regenerating |
| `--width N` / `--height N` | Override resolution for generated wallpapers[cite: 1] |
| `--yes`, `-y` | Pass `--noconfirm` to `pacman` / AUR helper[cite: 1] |
| `--dry-run` | Preview actions without modifying the system[cite: 1] |

Existing configs in `~/.config` are automatically backed up to `~/.config/larpskin_backup_<timestamp>/`.[cite: 1]

Companion configs in `extras/` (`kitty`, `rofi`, `fontconfig`, `wireplumber`, `*-flags.conf`) are copied rather than symlinked so runtime theme generators can update generated color files cleanly.[cite: 1]

---

## Keybindings

### Core Navigation
| Shortcut | Action |
| --- | --- |
| `Super` (tap) | Toggle Rofi application launcher[cite: 3] |
| `Super + T` | Open Kitty terminal[cite: 3] |
| `Super + Q` / `Super + C` | Close active window[cite: 3] |
| `Super + E` | Open Thunar file manager[cite: 3] |
| `Super + W` | Open web browser[cite: 3] |
| `Super + L` | Lock screen (Hyprlock)[cite: 3] |
| `Super + V` | Open clipboard manager[cite: 3] |
| `Alt + W` | Open wallpaper selector & theme generator[cite: 3] |
| `Super + F` | Toggle fullscreen[cite: 3] |
| `Super + Space` | Toggle floating window[cite: 3] |
| `Super + Left/Right/Up/Down` | Move focus[cite: 3] |
| `Super + [1-9]` | Switch to workspace 1–9[cite: 3] |
| `Super + Shift + [1-9]` | Move window to workspace 1–9[cite: 3] |

### Cyberdeck / HUD & Effects
| Shortcut | Action |
| --- | --- |
| `Super + Alt + N` | Open HUD Config & Skin selector (`HudConfigPanel`)[cite: 1, 3, 4] |
| `Super + Alt + S` | Toggle CRT / Cyberdeck GLSL screen shader (`toggle_shader.sh`)[cite: 1, 4] |
| `Super + Alt + D` | Toggle screen dim overlay (`toggle_dim.sh`)[cite: 1, 4] |
| `Super + Alt + W` | Trigger welcome boot overlay FX[cite: 1] |

### Media & Hardware
| Shortcut | Action |
| --- | --- |
| `Print` | Area screenshot[cite: 3] |
| `Shift + Print` / `Super + Print` | Fullscreen screenshot[cite: 3] |
| `XF86AudioRaiseVolume` / `LowerVolume` | Volume ±5%[cite: 3] |
| `XF86AudioMute` / `MicMute` | Toggle output / mic mute[cite: 3] |
| `XF86MonBrightnessUp` / `Down` | Brightness ±5%[cite: 3] |
| `XF86AudioPlay` / `Next` / `Prev` | Media playback controls[cite: 3] |

---

## Skins (`quickshell/lingo.json`)

Pick a skin in the `Super + Alt + N` panel.[cite: 3] Each entry under `skins` holds:[cite: 3]

| Block | What it controls |
| --- | --- |
| `meta` | Button label, wallpaper prefix and generator, boot overlay, boot sound[cite: 3] |
| `palette` | `dark` / `light` colors (omit to derive from the active wallpaper)[cite: 3] |
| `fx` | `style` (`crt`, `warp`, `dive`), corner radius, scramble and falling glyphs[cite: 3] |
| `hypr` | Window, layer, and workspace animations[cite: 3] |
| `text` | UI, lock screen, and notification strings[cite: 3] |
| `boot` | Boot screen lines[cite: 3] |

**Adding a skin:** copy an existing entry, rename its key, and customize it.[cite: 3] Missing `text`, `fx`, `hypr`, and `meta` keys fall back to `hacker`.[cite: 3] New wallpaper generators, boot sounds, or boot animations are separate files; a new boot overlay must also be registered in `quickshell/overlays/WelcomeSkins.qml`.[cite: 3, 4]

---

## VPN & Proxy Setup

### Cloudflare WARP
- Toggle via the **WARP** applet/tile in the bar or Control Center.[cite: 3, 4]
- If not registered yet, run:[cite: 3]
  ```bash
  sudo systemctl enable --now warp-svc.service
  warp-cli registration new
  warp-cli mode warp
  ```[cite: 3]

### OpenVPN Manager
- Place `.ovpn` profiles in `~/Downloads/vpn/` or `~/vpn/`.[cite: 3]
- **Left-click** the VPN applet in the top bar to open the interactive server menu.[cite: 3]
- **Right-click** the VPN applet to disconnect.[cite: 3]
