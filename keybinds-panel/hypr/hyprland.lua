-- monitors
hl.monitor({
    output   = "eDP-1",
    mode     = "2560x1600@240",
    position = "0x0",
    scale    = 1.667,
})
hl.monitor({
    output   = "HDMI-A-1",
    mode     = "3840x2160@30",
    position = "1536x0",
    scale    = 1,
})
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = 1,
})

-- programs
local terminal    = "kitty"
local fileManager = "thunar"
local menu        = os.getenv("HOME") .. "/.config/hypr/scripts/toggle_applauncher.sh"
local browser     = "brave"

local script_dir  = (debug.getinfo(1, "S").source:match("^@(.*/)") or (os.getenv("HOME") .. "/.config/hypr/"))
local shader_toggle = script_dir .. "scripts/toggle_shader.sh"
local dim_toggle    = script_dir .. "scripts/toggle_dim.sh"
local shader_file   = script_dir .. "shaders/cyberdeck.frag"

-- autostart
hl.on("hyprland.start", function ()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP GTK_THEME QT_QPA_PLATFORMTHEME COLOR_SCHEME")
    hl.exec_cmd("hyprpolkitagent")
    hl.exec_cmd("xdg-desktop-portal-hyprland")
    hl.exec_cmd("command -v hypridle >/dev/null 2>&1 && hypridle")
    hl.exec_cmd("quickshell -d -n")
    hl.exec_cmd("blueman-applet")
    hl.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/wall.sh --startup")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")
    hl.exec_cmd("kdeconnectd")
end)

-- environment variables
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_DATA_DIRS", os.getenv("HOME") .. "/.local/share/flatpak/exports/share:/var/lib/flatpak/exports/share:/usr/local/share:/usr/share")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("GDK_BACKEND", "wayland,x11,*")
hl.env("GTK_THEME", "Adwaita-dark")
hl.env("COLOR_SCHEME", "prefer-dark")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "gtk3")
hl.env("SDL_VIDEODRIVER", "wayland")
hl.env("CLUTTER_BACKEND", "wayland")

-- dynamic theme
local colors_file = script_dir .. "conf/colors.lua"
local ok, dyn_colors = pcall(dofile, colors_file)
if not ok or type(dyn_colors) ~= "table" then
    ok, dyn_colors = pcall(dofile, os.getenv("HOME") .. "/.config/hypr/conf/colors.lua")
end
if not ok or type(dyn_colors) ~= "table" then
    dyn_colors = {}
end

-- cyberdeck palette
-- color.py regenerates conf/colors.lua from the wallpaper hue every time wall.sh runs.
-- With PIN_CYBER_PALETTE = true the compositor chrome (borders, shadows, groupbar) stays
-- phosphor green / electric cyan / warning crimson no matter which wallpaper is applied.
-- Set it to false to let the wallpaper-derived palette drive Hyprland again.
local PIN_CYBER_PALETTE = false

local function pick(key, fallback)
    if PIN_CYBER_PALETTE then return fallback end
    return dyn_colors[key] or fallback
end

local green  = pick("primary",         "rgba(00ff41ff)")  -- phosphor green
local cyan   = pick("secondary",       "rgba(00f0ffff)")  -- electric cyan
local crimson= pick("error",           "rgba(ff2a6dff)")  -- warning crimson
local amber  = pick("tertiary",        "rgba(ffb000ff)")  -- warning amber
local void   = pick("background",      "rgba(05080aff)")  -- dark void
local dimline= pick("outline_variant", "rgba(0e291dff)")  -- inactive frame

-- swap the alpha byte of an rgba(rrggbbaa) string, e.g. with_alpha(green, "b0")
local function with_alpha(col, aa)
    local rgb = tostring(col):match("^rgba%((%x%x%x%x%x%x)%x%x%)$")
    if rgb then return "rgba(" .. rgb .. aa .. ")" end
    return col
end

-- appearance and window layout
hl.config({
    general = {
        -- tight gaps: windows frame the Quickshell HUD instead of floating away from it
        gaps_in  = 4,
        gaps_out = {6, 10, 10, 10},
        border_size = 2,
        col = {
            -- fast 45deg rotation (see "borderangle" animation): green -> cyan -> green -> warning flash
            active_border   = {
                colors = { with_alpha(green, "ff"), with_alpha(cyan, "ff"), with_alpha(green, "ff"),
                           with_alpha(cyan, "ff"), with_alpha(green, "ff"), with_alpha(amber, "ff"),
                           with_alpha(crimson, "ff") },
                angle = 45,
            },
            inactive_border = with_alpha(dimline, "aa"),
        },
        resize_on_border = true,
        allow_tearing = false,
        layout = "dwindle",
    },

    decoration = {
        rounding         = 0,        -- sharp angular frames
        rounding_power   = 2,
        active_opacity   = 1.0,
        inactive_opacity = 0.88,
        dim_inactive     = true,
        dim_strength     = 0.25,

        -- tight, high-falloff colored glow instead of a soft drop shadow
        shadow = {
            enabled        = true,
            range          = 10,
            render_power   = 4,
            sharp          = false,
            color          = with_alpha(green, "59"),
            color_inactive = "rgba(05080a00)",
        },

        blur = {
            enabled           = true,
            size              = 4,
            passes            = 2,
            new_optimizations = true,
            noise             = 0.03,
            contrast          = 1.15,
            brightness        = 0.90,
            vibrancy          = 0.24,
        },
    },

    animations = {
        enabled = true,
    },
})

-- Optional extras. Each is its own pcall so an option your Hyprland build doesn't know
-- can never take the rest of the config down with it.

-- inner cyan glow on windows (decoration.glow, Hyprland 0.55+)
pcall(hl.config, {
    decoration = {
        glow = {
            enabled        = true,
            range          = 5,
            render_power   = 4,
            color          = with_alpha(cyan, "2e"),
            color_inactive = "rgba(05080a00)",
        },
    },
})

-- animate interactive moves/resizes too, and blur popups + special workspace
pcall(hl.config, { misc = { animate_manual_resizes = true, animate_mouse_windowdragging = true } })
pcall(hl.config, { decoration = { blur = { popups = true, special = true } } })

-- tactical groups: tabbed windows look like multiplexed tmux panes
pcall(hl.config, {
    group = {
        col = {
            border_active          = { colors = { with_alpha(green, "ff"), with_alpha(cyan, "ff") }, angle = 45 },
            border_inactive        = with_alpha(dimline, "ff"),
            border_locked_active   = { colors = { with_alpha(amber, "ff"), with_alpha(crimson, "ff") }, angle = 45 },
            border_locked_inactive = with_alpha(dimline, "ff"),
        },
        groupbar = {
            enabled       = true,
            font_family   = "Adwaita Mono",
            font_size     = 11,
            height        = 18,
            render_titles = true,
            gradients     = true,
            text_color    = with_alpha(void, "ff"),
            col = {
                active   = with_alpha(green, "ff"),
                inactive = with_alpha(void, "f2"),
            },
        },
    },
})
pcall(hl.config, {
    group = {
        groupbar = {
            rounding            = 0,
            gradient_rounding   = 0,
            text_color_inactive = with_alpha(green, "b0"),
            font_weight_active  = "bold",
            keep_upper_gap      = false,
        },
    },
})

-- kinetic cyberdeck curves: fast attack, hard stop, a hair of overshoot
hl.curve("cyberSnap",   { type = "bezier", points = { {0.05, 0.90}, {0.10, 1.05} } })
hl.curve("hardSnap",    { type = "bezier", points = { {0.18, 1.35}, {0.30, 1.00} } })  -- overshoot "clunk"
hl.curve("hyperSlide",  { type = "bezier", points = { {0.12, 1.00}, {0.22, 1.00} } })
hl.curve("crtFlicker",  { type = "bezier", points = { {0.20, 0.00}, {0.00, 1.00} } })  -- instant cut-out
hl.curve("linear",      { type = "bezier", points = { {0.00, 0.00}, {1.00, 1.00} } })
hl.curve("cyberSpring", { type = "spring", mass = 0.70, stiffness = 480, damping = 26 })

-- animations (speed unit = 100ms, lower = faster)
hl.animation({ leaf = "global",           enabled = true, speed = 10.0, bezier = "cyberSnap" })
hl.animation({ leaf = "border",           enabled = true, speed = 5.0,  bezier = "cyberSnap" })
hl.animation({ leaf = "borderangle",      enabled = true, speed = 7.0,  bezier = "linear",     style = "loop" })
hl.animation({ leaf = "windows",          enabled = true, speed = 4.0,  spring = "cyberSpring" })
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 3.6,  bezier = "hardSnap",   style = "popin 70%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 2.0,  bezier = "crtFlicker", style = "popin 60%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 3.4,  bezier = "cyberSnap" })
hl.animation({ leaf = "fadeIn",           enabled = true, speed = 3.0,  bezier = "hyperSlide" })
hl.animation({ leaf = "fadeOut",          enabled = true, speed = 2.2,  bezier = "crtFlicker" })
hl.animation({ leaf = "fade",             enabled = true, speed = 3.0,  bezier = "cyberSnap" })
hl.animation({ leaf = "fadeDim",          enabled = true, speed = 2.5,  bezier = "cyberSnap" })
hl.animation({ leaf = "layers",           enabled = true, speed = 3.2,  bezier = "cyberSnap" })
hl.animation({ leaf = "layersIn",         enabled = true, speed = 3.0,  bezier = "cyberSnap",  style = "slide top" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 2.0,  bezier = "crtFlicker", style = "slide top" })
hl.animation({ leaf = "fadeLayersIn",     enabled = true, speed = 2.6,  bezier = "hyperSlide" })
hl.animation({ leaf = "fadeLayersOut",    enabled = true, speed = 1.8,  bezier = "crtFlicker" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 3.0,  bezier = "hardSnap",   style = "slidefade 35%" })
hl.animation({ leaf = "workspacesIn",     enabled = true, speed = 3.0,  bezier = "hardSnap",   style = "slidefade 35%" })
hl.animation({ leaf = "workspacesOut",    enabled = true, speed = 3.0,  bezier = "hardSnap",   style = "slidefade 35%" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3.2,  bezier = "cyberSnap",  style = "slidevert" })
hl.animation({ leaf = "fadeSwitch",       enabled = true, speed = 2.5,  bezier = "cyberSnap" })
hl.animation({ leaf = "fadeShadow",       enabled = true, speed = 3.5,  bezier = "cyberSnap" })
hl.animation({ leaf = "fadePopups",       enabled = true, speed = 2.5,  bezier = "cyberSnap" })
hl.animation({ leaf = "fadePopupsIn",     enabled = true, speed = 2.5,  bezier = "hyperSlide" })
hl.animation({ leaf = "fadePopupsOut",    enabled = true, speed = 1.8,  bezier = "crtFlicker" })
hl.animation({ leaf = "specialWorkspaceIn",  enabled = true, speed = 3.2, bezier = "hardSnap",  style = "slidefadevert 30%" })
hl.animation({ leaf = "specialWorkspaceOut", enabled = true, speed = 2.6, bezier = "crtFlicker", style = "slidefadevert 30%" })
hl.animation({ leaf = "zoomFactor",       enabled = true, speed = 6.0,  bezier = "cyberSnap" })

-- per-skin window motion, written by scripts/color.py from quickshell/lingo.json
pcall(dofile, os.getenv("HOME") .. "/.config/hypr/conf/skin.lua")

-- layouts
hl.config({
    dwindle = {
        preserve_split = true,
    },
    master = {
        new_status = "master",
    },
    scrolling = {
        fullscreen_on_one_column = true,
    },
})

-- misc
hl.config({
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
    },
    xwayland = {
        force_zero_scaling = true,
    },
})

-- input devices
hl.config({
    input = {
        kb_layout  = "us",
        kb_variant = "",
        kb_model   = "",
        kb_options = "",
        kb_rules   = "",
        follow_mouse = 1,
        sensitivity = 0,
        touchpad = {
            natural_scroll = true,
        },
    },
})

-- gestures
hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
})

-- per device config
hl.device({
    name        = "epic-mouse-v1",
    sensitivity = -0.5,
})

-- keybindings
local mainMod = "SUPER"

-- launcher
hl.bind(mainMod .. " + SUPER_L", hl.dsp.exec_cmd(menu), { release = true })

-- core apps
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + C", hl.dsp.window.close())
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd(browser))

-- lock screen
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/lock.sh"))

-- clipboard
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/clipboard.sh"))
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + SPACE", hl.dsp.window.float({ action = "toggle" }))

-- voxtype
hl.bind(mainMod .. " + H", hl.dsp.exec_cmd("voxtype record start"))
hl.bind(mainMod .. " + H", hl.dsp.exec_cmd("voxtype record stop"), { release = true })

-- screenshot shortcuts
hl.bind("Print", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/screenshot.sh"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/screenshot.sh full"))
hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/screenshot.sh full"))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))

-- fullscreen
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen())

-- focus movement
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

-- workspace navigation
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- special workspace
hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

-- workspace scrolling
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- window dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- audio and brightness keys
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),  { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),       { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),      { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),    { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                   { locked = true, repeating = true })

-- media controls
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

-- wallpaper picker
hl.bind("ALT + W", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/wall.sh"))

-- tv mode toggle
hl.bind(mainMod .. " + ALT + T", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/toggle_hdmi.sh"))

-- cyberdeck crt shader toggle (SUPER+ALT+S), focus dim toggle (SUPER+ALT+D), welcome replay (SUPER+ALT+W), hud graph editor (SUPER+ALT+N)
hl.bind(mainMod .. " + ALT + S", hl.dsp.exec_cmd(shader_toggle))
hl.bind(mainMod .. " + ALT + D", hl.dsp.exec_cmd(dim_toggle))
hl.bind(mainMod .. " + ALT + W", hl.dsp.exec_cmd("quickshell ipc call welcome replay"))
hl.bind(mainMod .. " + ALT + N", hl.dsp.exec_cmd("quickshell ipc call panel toggle hudconfig"))

-- keybind cheat sheet
hl.bind(mainMod .. " + period", hl.dsp.exec_cmd("quickshell ipc call panel toggle keybinds"))

-- quickshell fx engine: SUPER+ALT+F = all motion on/off, SUPER+ALT+G = always-on loops on/off
hl.bind(mainMod .. " + ALT + F", hl.dsp.exec_cmd("quickshell ipc call fx toggle"))
hl.bind(mainMod .. " + ALT + G", hl.dsp.exec_cmd("quickshell ipc call fx continuous"))

-- desktop HUD cards: SUPER+LMB drag moves the clock / stats / audio cards sitting on the wallpaper.
-- window.drag() above keeps working for real windows; these two extra binds just tell Quickshell
-- when the button goes down and up (Quickshell tracks the pointer itself and ignores the press
-- unless it is over a card). SUPER+ALT+R puts every card back to its default spot.
hl.bind(mainMod .. " + mouse:272", hl.dsp.exec_cmd("quickshell ipc call hud grab 1"))
hl.bind(mainMod .. " + mouse:272", hl.dsp.exec_cmd("quickshell ipc call hud grab 0"), { release = true })
hl.bind(mainMod .. " + ALT + R", hl.dsp.exec_cmd("quickshell ipc call hud reset"))

-- window rules
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

hl.window_rule({
    name = "picture-in-picture",
    match = {
        title = "^([Pp]icture[-\\s]?[Ii]n[-\\s]?[Pp]icture)(.*)$",
    },
    float = true,
    pin = true,
    keep_aspect_ratio = true,
    size = "(monitor_w*0.25) (monitor_h*0.25)",
    move = "(monitor_w*0.73) (monitor_h*0.72)",
})

hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },
    move  = "20 monitor_h-120",
    float = true,
})

-- cyberdeck terminal glass: slight translucency over crisp blur (blur noise/contrast/brightness
-- are global decoration.blur settings in Hyprland, they cannot be set per window)
hl.window_rule({
    name    = "cyber-terminal-glass",
    match   = { class = "(?i)^(kitty|alacritty|foot|footclient|wezterm|org\\.wezfurlong\\.wezterm)$" },
    opacity = "0.90 0.82",
})

-- media players and games stay fully opaque and never get dimmed when unfocused
hl.window_rule({
    name   = "cyber-media-opaque",
    match  = { class = "(?i)^(mpv|io\\.mpv\\.mpv|vlc|org\\.videolan\\.vlc|celluloid|io\\.github\\.celluloid_player\\.celluloid|haruna|org\\.kde\\.haruna|jellyfinmediaplayer|com\\.github\\.iwalton3\\.jellyfin-media-player|com\\.obsproject\\.studio|obs|steam_app_.*|gamescope|lutris|heroic|minecraft.*|org\\.godotengine\\..*)$" },
    opaque = true,
    no_dim = true,
})

-- anything fullscreen is opaque and undimmed
hl.window_rule({
    name   = "cyber-fullscreen-opaque",
    match  = { fullscreen = true },
    opaque = true,
    no_dim = true,
})

-- layer rules: blur + ignore_alpha (the old "ignorezero") for the Quickshell HUD and Rofi
local hud_layers = "^(quickshell-bar|quickshell-toasts|qs-audio-panel|qs-brightness-panel|qs-wifi-panel|qs-bluetooth-panel|qs-calendar-panel|qs-notification-center|qs-power-panel|qs-media-panel|qs-windows-panel|qs-hudconfig-panel|qs-keybinds-panel|qs-volume-osd|qs-brightness-osd|rofi)$"

hl.layer_rule({
    name         = "cyber-hud-blur",
    match        = { namespace = hud_layers },
    blur         = true,
    blur_popups  = true,
    ignore_alpha = 0.05,
})

hl.layer_rule({
    name      = "cyber-rofi-popin",
    match     = { namespace = "^rofi$" },
    animation = "popin 80%",
})

-- Quickshell panels, OSDs and toasts animate themselves (QML power-on / pop / wipe),
-- so the compositor only fades them to avoid double motion
hl.layer_rule({
    name      = "cyber-qs-overlays-fade",
    match     = { namespace = "^(qs-(audio|brightness|wifi|bluetooth|calendar|power|media|windows|hudconfig|keybinds)-panel|qs-notification-center|qs-volume-osd|qs-brightness-osd|qs-welcome-boot|quickshell-toasts)$" },
    animation = "fade",
})

hl.layer_rule({
    name      = "cyber-bar-drop",
    match     = { namespace = "^quickshell-bar$" },
    animation = "slide top",
})
