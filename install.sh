#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUP_DIR="$CONFIG_DIR/larpskin_backup_$(date +%Y%m%d_%H%M%S)"

MODE="symlink"
INSTALL_PKGS=1
ENABLE_SERVICES=1
AUTO_YES=0
DRY_RUN=0
WALL_W=0
WALL_H=0

usage() {
    cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Install the Cyberdeck Hyprland + Quickshell configuration on Arch Linux.

Options:
  --symlink          Symlink hypr/ and quickshell/ from repo (default)
  --copy             Copy hypr/ and quickshell/ into ~/.config instead of symlinking
  --no-packages      Skip pacman / AUR / pip package installation
  --no-services      Skip systemd system & user service enablement
  --width N          Override circuit wallpaper width (default: auto-detect)
  --height N         Override circuit wallpaper height (default: auto-detect)
  --yes, -y          Pass --noconfirm to pacman / AUR helper
  --dry-run          Print actions without modifying the system
  --help, -h         Show this help message
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --symlink) MODE="symlink" ;;
        --copy) MODE="copy" ;;
        --no-packages) INSTALL_PKGS=0 ;;
        --no-services) ENABLE_SERVICES=0 ;;
        --width) WALL_W="${2:-0}"; shift ;;
        --height) WALL_H="${2:-0}"; shift ;;
        --yes|-y) AUTO_YES=1 ;;
        --dry-run) DRY_RUN=1 ;;
        --help|-h) usage; exit 0 ;;
        *) echo "Unknown option: $1"; usage; exit 1 ;;
    esac
    shift
done

if [ "$(id -u)" -eq 0 ]; then
    echo "Error: run install.sh as your normal user (not root). sudo will be used where needed."
    exit 1
fi

log()  { printf '[INSTALL] %s\n' "$*"; }
warn() { printf '[WARN]    %s\n' "$*" >&2; }
run()  {
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[DRY-RUN] %s\n' "$*"
    else
        "$@"
    fi
}

PACMAN_PKGS=(
    hyprland hyprlock hypridle hyprpaper hyprpolkitagent
    xdg-desktop-portal xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
    qt5-wayland qt6-wayland
    quickshell rofi kitty thunar jq
    pipewire pipewire-audio pipewire-pulse pipewire-alsa pipewire-jack wireplumber
    playerctl cava
    grim slurp wl-clipboard cliphist libnotify brightnessctl
    networkmanager bluez bluez-utils blueman kdeconnect gnome-keyring
    python python-psutil python-pip
    adwaita-fonts adwaita-icon-theme breeze-icons gnome-themes-extra
    ttf-dejavu noto-fonts noto-fonts-emoji
)

OPTIONAL_AUR_PKGS=(
    voxtype-bin
    warp-cli
)

install_packages() {
    if ! command -v pacman >/dev/null 2>&1; then
        warn "pacman not found; skipping system package installation."
        return
    fi

    local pac_flags=(--needed)
    [ "$AUTO_YES" -eq 1 ] && pac_flags+=(--noconfirm)

    log "Installing core Arch packages via pacman..."
    run sudo pacman -S "${pac_flags[@]}" "${PACMAN_PKGS[@]}"

    local aur_helper=""
    for helper in paru yay; do
        if command -v "$helper" >/dev/null 2>&1; then
            aur_helper="$helper"
            break
        fi
    done

    if [ -n "$aur_helper" ]; then
        log "Checking optional AUR packages via $aur_helper..."
        for pkg in "${OPTIONAL_AUR_PKGS[@]}"; do
            if ! pacman -Qi "$pkg" >/dev/null 2>&1; then
                if [ "$AUTO_YES" -eq 1 ]; then
                    run "$aur_helper" -S --needed --noconfirm "$pkg" || warn "Optional AUR package $pkg failed; continuing."
                else
                    read -r -p "Install optional AUR package '$pkg'? [y/N] " ans || ans="n"
                    if [[ "$ans" =~ ^[Yy]$ ]]; then
                        run "$aur_helper" -S --needed "$pkg" || warn "Optional AUR package $pkg failed; continuing."
                    fi
                fi
            fi
        done
    else
        warn "No AUR helper (paru/yay) found; skipping optional AUR packages (${OPTIONAL_AUR_PKGS[*]})."
    fi
}

setup_python_venv() {
    local venv_dir="$REPO_DIR/hypr/scripts/.venv"
    log "Setting up Python venv at $venv_dir..."
    if [ ! -x "$venv_dir/bin/python" ]; then
        run python3 -m venv "$venv_dir"
    fi
    if [ "$DRY_RUN" -eq 0 ]; then
        "$venv_dir/bin/pip" install --upgrade pip >/dev/null
        "$venv_dir/bin/pip" install --quiet pillow numpy opencv-python-headless materialyoucolor
    else
        printf '[DRY-RUN] %s\n' "$venv_dir/bin/pip install pillow numpy opencv-python-headless materialyoucolor"
    fi
}

backup_target() {
    local target="$1"
    if [ -e "$target" ] || [ -L "$target" ]; then
        local rel="${target#"$CONFIG_DIR"/}"
        local dest="$BACKUP_DIR/$rel"
        run mkdir -p "$(dirname "$dest")"
        log "Backing up $target -> $dest"
        run mv "$target" "$dest"
    fi
}

deploy_dir() {
    local src="$1"
    local dst="$2"
    if [ "$MODE" = "symlink" ] && [ -L "$dst" ] && [ "$(readlink -f "$dst")" = "$(readlink -f "$src")" ]; then
        log "Symlink already in place: $dst -> $src"
        return
    fi
    backup_target "$dst"
    run mkdir -p "$(dirname "$dst")"
    if [ "$MODE" = "symlink" ]; then
        log "Symlinking $dst -> $src"
        run ln -s "$src" "$dst"
    else
        log "Copying $src -> $dst"
        run cp -a "$src" "$dst"
    fi
}

deploy_extra_file() {
    local src="$1"
    local dst="$2"
    backup_target "$dst"
    run mkdir -p "$(dirname "$dst")"
    run cp -a "$src" "$dst"
}

deploy_configs() {
    log "Deploying configs ($MODE mode)..."
    run mkdir -p "$CONFIG_DIR"

    deploy_dir "$REPO_DIR/hypr" "$CONFIG_DIR/hypr"
    deploy_dir "$REPO_DIR/quickshell" "$CONFIG_DIR/quickshell"

    # Companion configs (copied so runtime tools can update generated color files cleanly)
    if [ -d "$REPO_DIR/extras/kitty" ]; then
        backup_target "$CONFIG_DIR/kitty"
        run cp -a "$REPO_DIR/extras/kitty" "$CONFIG_DIR/kitty"
    fi
    if [ -d "$REPO_DIR/extras/rofi" ]; then
        backup_target "$CONFIG_DIR/rofi"
        run cp -a "$REPO_DIR/extras/rofi" "$CONFIG_DIR/rofi"
    fi
    if [ -d "$REPO_DIR/extras/fontconfig" ]; then
        backup_target "$CONFIG_DIR/fontconfig"
        run cp -a "$REPO_DIR/extras/fontconfig" "$CONFIG_DIR/fontconfig"
    fi
    if [ -f "$REPO_DIR/extras/wireplumber/wireplumber.conf.d/50-alsa-config.conf" ]; then
        deploy_extra_file \
            "$REPO_DIR/extras/wireplumber/wireplumber.conf.d/50-alsa-config.conf" \
            "$CONFIG_DIR/wireplumber/wireplumber.conf.d/50-alsa-config.conf"
    fi
    for f in "$REPO_DIR"/extras/flags/*-flags.conf; do
        [ -f "$f" ] && deploy_extra_file "$f" "$CONFIG_DIR/$(basename "$f")"
    done

    # Ensure script permissions
    if [ "$DRY_RUN" -eq 0 ]; then
        chmod +x "$REPO_DIR"/hypr/scripts/*.sh "$REPO_DIR"/hypr/scripts/*.py "$REPO_DIR"/quickshell/services/hud_telemetry.py 2>/dev/null || true
    fi
}

generate_wallpapers_and_theme() {
    local py_bin="$REPO_DIR/hypr/scripts/.venv/bin/python"
    [ -x "$py_bin" ] || py_bin="python3"

    local gen_args=(--mode both --out-dir "$CONFIG_DIR/hypr/wallpapers" --force)
    if [ "$WALL_W" -gt 0 ] && [ "$WALL_H" -gt 0 ]; then
        gen_args+=(--width "$WALL_W" --height "$WALL_H")
    fi

    log "Generating code-driven dark & light circuit wallpapers..."
    run "$py_bin" "$REPO_DIR/hypr/scripts/gen_circuit_wall.py" "${gen_args[@]}"

    if [ "$DRY_RUN" -eq 0 ]; then
        cat > "$CONFIG_DIR/hypr/hyprpaper.conf" <<EOCONF
\$wall = $CONFIG_DIR/hypr/wallpapers/circuit_dark.png
preload = \$wall
wallpaper = eDP-1,\$wall
splash = 0
EOCONF
        printf 'cyberdeck\n' > "$CONFIG_DIR/hypr/theme_mode"
        "$CONFIG_DIR/hypr/scripts/colr.sh" --cyberdeck || warn "colr.sh --cyberdeck returned non-zero (expected if no active Hyprland session)."
    else
        printf '[DRY-RUN] write %s/hypr/hyprpaper.conf & apply cyberdeck theme\n' "$CONFIG_DIR"
    fi
}

enable_services() {
    if ! command -v systemctl >/dev/null 2>&1; then
        warn "systemctl not found; skipping service setup."
        return
    fi

    log "Enabling required system services..."
    local sys_units=(NetworkManager.service bluetooth.service)
    if command -v lspci >/dev/null 2>&1 && lspci | grep -qi nvidia; then
        if systemctl list-unit-files nvidia-persistenced.service >/dev/null 2>&1; then
            sys_units+=(nvidia-persistenced.service)
        fi
    fi

    for unit in "${sys_units[@]}"; do
        if systemctl list-unit-files "$unit" >/dev/null 2>&1; then
            run sudo systemctl enable --now "$unit" || warn "Failed to enable $unit"
        fi
    done

    log "Enabling required user services..."
    local user_units=(
        pipewire.socket
        pipewire-pulse.socket
        wireplumber.service
        gnome-keyring-daemon.socket
        hypridle.service
        hyprpolkitagent.service
    )
    for unit in "${user_units[@]}"; do
        if systemctl --user list-unit-files "$unit" >/dev/null 2>&1; then
            run systemctl --user enable --now "$unit" 2>/dev/null || run systemctl --user enable "$unit" || warn "Could not enable user unit $unit"
        fi
    done

    if command -v dbus-update-activation-environment >/dev/null 2>&1 && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
        run dbus-update-activation-environment --systemd \
            GTK_THEME=Adwaita-dark \
            QT_QPA_PLATFORMTHEME=gtk3 \
            COLOR_SCHEME=prefer-dark || true
    fi
}

main() {
    log "Cyberdeck Hyprland + Quickshell Installer"
    log "Repo: $REPO_DIR -> Target: $CONFIG_DIR"

    [ "$INSTALL_PKGS" -eq 1 ] && install_packages
    setup_python_venv
    deploy_configs
    generate_wallpapers_and_theme
    [ "$ENABLE_SERVICES" -eq 1 ] && enable_services

    log "Installation complete."
    if [ -d "$BACKUP_DIR" ]; then
        log "Backups saved to: $BACKUP_DIR"
    fi
    log "Keybinds: SUPER+ALT+N (HUD Graph Matrix) | SUPER+ALT+S (CRT Shader) | SUPER+ALT+D (Dim) | SUPER+ALT+W (Welcome FX)"
}

main
