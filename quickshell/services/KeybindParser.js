.pragma library

// turns the hl.bind(...) lines of hyprland.lua into rows for the keybind panel

const KEY_NAMES = {
    "SUPER_L": "(tap)", "period": ".", "SPACE": "Space", "Print": "PrtSc",
    "left": "←", "right": "→", "up": "↑", "down": "↓",
    "mouse:272": "LMB", "mouse:273": "RMB", "mouse_up": "Scroll ↑", "mouse_down": "Scroll ↓",
    "XF86AudioRaiseVolume": "Vol +", "XF86AudioLowerVolume": "Vol −", "XF86AudioMute": "Mute",
    "XF86AudioMicMute": "Mic mute", "XF86MonBrightnessUp": "Bright +", "XF86MonBrightnessDown": "Bright −",
    "XF86AudioNext": "Next", "XF86AudioPrev": "Prev", "XF86AudioPlay": "Play", "XF86AudioPause": "Pause"
};

// [pattern tested against the action, category, label]; first match wins
const RULES = [
    [/panel toggle keybinds/, "Shell", "Show this keybind list"],
    [/panel toggle hudconfig/, "Shell", "HUD graph editor"],
    [/welcome replay/, "Shell", "Replay welcome animation"],
    [/fx toggle/, "Shell", "All motion on/off"],
    [/fx continuous/, "Shell", "Looping effects on/off"],
    [/hud grab 1/, "Mouse", "Drag desktop HUD card"],
    [/hud grab 0/, null, ""],
    [/voxtype record stop/, null, ""],
    [/voxtype record start/, "Apps", "Voice typing (hold)"],
    [/hud reset/, "Shell", "Reset HUD card positions"],
    [/shader_toggle/, "Shell", "CRT shader on/off"],
    [/dim_toggle/, "Shell", "Focus dim on/off"],
    [/\bterminal\b/, "Apps", "Terminal"],
    [/\bfileManager\b/, "Apps", "File manager"],
    [/\bbrowser\b/, "Apps", "Browser"],
    [/\bmenu\b/, "Apps", "App launcher"],
    [/lock\.sh/, "System", "Lock screen"],
    [/hyprshutdown/, "System", "Exit Hyprland"],
    [/clipboard\.sh/, "Apps", "Clipboard history"],
    [/screenshot\.sh full/, "Capture", "Screenshot, full screen"],
    [/screenshot\.sh/, "Capture", "Screenshot, select area"],
    [/wall\.sh/, "System", "Wallpaper picker"],
    [/toggle_hdmi/, "System", "TV mode on/off"],
    [/window\.close/, "Windows", "Close window"],
    [/window\.float/, "Windows", "Float window on/off"],
    [/window\.pseudo/, "Windows", "Pseudo-tile"],
    [/window\.fullscreen/, "Windows", "Fullscreen"],
    [/window\.drag/, "Mouse", "Move window"],
    [/window\.resize/, "Mouse", "Resize window"],
    [/togglesplit/, "Windows", "Toggle split direction"],
    [/focus\(\{ *direction *= *"(\w+)"/, "Windows", "Focus $1"],
    [/toggle_special/, "Workspaces", "Toggle scratchpad"],
    [/window\.move\(\{ *workspace *= *"special/, "Workspaces", "Send window to scratchpad"],
    [/window\.move\(\{ *workspace *= *i\b/, "Workspaces", "Move window to workspace 1–10"],
    [/focus\(\{ *workspace *= *i\b/, "Workspaces", "Go to workspace 1–10"],
    [/workspace *= *"e\+1"/, "Workspaces", "Next workspace"],
    [/workspace *= *"e-1"/, "Workspaces", "Previous workspace"],
    [/set-volume.*%\+/, "Media", "Volume up"],
    [/set-volume.*%-/, "Media", "Volume down"],
    [/SOURCE@ toggle/, "Media", "Mute microphone"],
    [/set-mute/, "Media", "Mute audio"],
    [/brightnessctl.*%\+/, "Media", "Brightness up"],
    [/brightnessctl.*%-/, "Media", "Brightness down"],
    [/playerctl next/, "Media", "Next track"],
    [/playerctl previous/, "Media", "Previous track"],
    [/playerctl play-pause/, "Media", "Play / pause"]
];

const ORDER = ["Apps", "Windows", "Workspaces", "Shell", "System", "Capture", "Media", "Mouse", "Other"];

// split "keys, action, opts" at the first top-level comma
function splitArgs(s) {
    let depth = 0, quote = "";
    for (let i = 0; i < s.length; i++) {
        const c = s[i];
        if (quote) {
            if (c === "\\") i++;
            else if (c === quote) quote = "";
        } else if (c === '"' || c === "'") quote = c;
        else if (c === "(" || c === "{") depth++;
        else if (c === ")" || c === "}") depth--;
        else if (c === "," && depth === 0) return [s.slice(0, i), s.slice(i + 1)];
    }
    return [s, ""];
}

function keyList(expr, mainMod) {
    const text = expr.replace(/\bmainMod\b\s*\.\./, '"' + mainMod + '" ..')
        .replace(/\.\.\s*key\b/, '.. "1…0"')
        .split("..").map(p => p.trim().replace(/^"|"$/g, "")).join("");
    const keys = text.split("+").map(k => k.trim()).filter(k => k);
    return keys.map(k => KEY_NAMES[k] || k);
}

function parse(source) {
    const mod = source.match(/local\s+mainMod\s*=\s*"([^"]+)"/);
    const mainMod = mod ? mod[1] : "SUPER";
    const rows = [], seen = {};

    for (const raw of source.split("\n")) {
        const m = raw.match(/^\s*hl\.bind\((.*)\)\s*(--.*)?$/);
        if (!m) continue;
        const [keyExpr, rest] = splitArgs(m[1]);
        const action = splitArgs(rest)[0].trim();

        let category = "Other";
        let label = action.replace(/^hl\.dsp\./, "");
        for (const [re, cat, text] of RULES) {
            const hit = action.match(re);
            if (!hit) continue;
            category = cat;
            label = text.replace("$1", hit[1] || "");
            break;
        }
        if (category === null) continue;

        const keys = keyList(keyExpr, mainMod);
        const id = keys.join("+") + "|" + label;
        if (seen[id]) continue;
        seen[id] = true;
        rows.push({ category: category, keys: keys, label: label });
    }

    return rows.sort((a, b) => ORDER.indexOf(a.category) - ORDER.indexOf(b.category));
}

// pack the category groups, in order, into at most n columns of similar height
function columns(rows, n) {
    const groups = [];
    for (const row of rows) {
        const last = groups[groups.length - 1];
        if (last && last.name === row.category) last.rows.push(row);
        else groups.push({ name: row.category, rows: [row] });
    }
    for (let limit = 1; ; limit++) {
        const cols = [[]];
        let used = 0;
        for (const g of groups) {
            const size = g.rows.length + 1;
            if (used && used + size > limit) { cols.push([]); used = 0; }
            cols[cols.length - 1].push(g);
            used += size;
        }
        if (cols.length <= n) return cols;
    }
}
