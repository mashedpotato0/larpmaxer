#version 300 es
// cyberdeck.frag - Hyprland screen_shader (GLSL ES 3.00)
// CRT scanlines + rare horizontal sync jitter + edge chromatic aberration + vignette.
// Uses only `tex` and `time`, which Hyprland supplies to screen shaders.
// Resolution independent (pixel rows come from derivatives), so it behaves the
// same on the 2560x1600 panel and the 4K HDMI output.
//
// NOTE: reading `time` makes Hyprland redraw every frame while this shader is
// enabled. Toggle it off (SUPER+ALT+S) for gaming, video, or battery life.

precision highp float;

in vec2 v_texcoord;
uniform sampler2D tex;
uniform float time;

layout(location = 0) out vec4 fragColor;

// ---- tunables --------------------------------------------------------------
const float SCAN_PERIOD   = 3.0;     // physical pixels per scanline cycle
const float SCAN_DEPTH    = 0.07;    // scanline darkness (0 = off)
const float CA_STRENGTH   = 0.0028;  // chromatic aberration at the extreme corners
const float VIGNETTE      = 0.30;    // edge darkening
const float JITTER_BURST  = 0.0016;  // horizontal shift during a sync glitch (uv units)
const float JITTER_IDLE   = 0.00012; // always-on faint line wobble (uv units)
const vec3  PHOSPHOR_TINT = vec3(0.985, 1.015, 0.99);
const float BLOOM         = 0.40;    // glow bleeding off bright text (0 = off)
const float GRAIN         = 0.022;   // analog noise
const float FLICKER       = 0.010;   // global brightness shimmer
const float ROLL_BAND     = 0.050;   // slow dark refresh band rolling down the screen
// ----------------------------------------------------------------------------

float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

vec3 sampleRGB(vec2 uv, vec2 caDir) {
    float r = texture(tex, clamp(uv + caDir, 0.0, 1.0)).r;
    float g = texture(tex, clamp(uv,         0.0, 1.0)).g;
    float b = texture(tex, clamp(uv - caDir, 0.0, 1.0)).b;
    return vec3(r, g, b);
}

void main() {
    vec2 uv = v_texcoord;

    // physical pixel row (derivative-based, so it is monitor independent)
    float rowStep = max(abs(dFdy(uv.y)), 1e-5);
    float row = uv.y / rowStep;

    // ---- horizontal sync jitter -------------------------------------------
    // Idle: a barely-there wobble so static text still feels "live".
    float wobble = sin(row * 0.35 + time * 6.0) * JITTER_IDLE;

    // Burst: ~every few seconds a short glitch band rolls down the screen.
    float slot    = floor(time * 0.5);               // new decision every 2 s
    float fire    = step(0.62, hash11(slot));        // ~38% of slots glitch
    float local   = fract(time * 0.5);               // 0..1 inside the slot
    float glitch  = fire * step(local, 0.12);        // first ~0.24 s of the slot
    float bandY   = fract(hash11(slot + 7.0) + local * 2.5);
    float inBand  = smoothstep(0.10, 0.0, abs(uv.y - bandY));
    float tear    = (hash11(floor(row / 2.0) + slot * 13.0) - 0.5) * 2.0;
    float shiftX  = wobble + glitch * inBand * tear * JITTER_BURST;

    uv.x += shiftX;

    // ---- chromatic aberration (radial, grows toward the corners) ----------
    vec2  c       = uv - 0.5;
    float edge    = dot(c, c) * 4.0;                 // 0 centre -> ~2 corners
    vec2  caDir   = c * edge * CA_STRENGTH;
    vec3  col     = sampleRGB(uv, caDir);

    // a little extra channel split inside the glitch band
    col.r = mix(col.r, texture(tex, clamp(uv + vec2(0.0035, 0.0) * glitch * inBand, 0.0, 1.0)).r, glitch * inBand);

    // ---- phosphor bloom: cheap 4-tap cross, only bright areas bleed ----------
    vec2 bpx = vec2(abs(dFdx(uv.x)), abs(dFdy(uv.y))) * 2.0;
    vec3 halo = texture(tex, clamp(uv + vec2(bpx.x, 0.0), 0.0, 1.0)).rgb
              + texture(tex, clamp(uv - vec2(bpx.x, 0.0), 0.0, 1.0)).rgb
              + texture(tex, clamp(uv + vec2(0.0, bpx.y), 0.0, 1.0)).rgb
              + texture(tex, clamp(uv - vec2(0.0, bpx.y), 0.0, 1.0)).rgb;
    halo *= 0.25;
    col += max(halo - 0.50, 0.0) * BLOOM * vec3(0.55, 1.0, 0.75);

    // ---- slow rolling refresh band ------------------------------------------
    float rollPos = fract(uv.y - time * 0.045);
    float band    = smoothstep(0.0, 0.30, rollPos) * (1.0 - smoothstep(0.30, 0.60, rollPos));
    col *= 1.0 - ROLL_BAND * band;

    // ---- scanlines ---------------------------------------------------------
    float scan = 0.5 + 0.5 * sin(row * 6.28318530718 / SCAN_PERIOD);
    col *= 1.0 - SCAN_DEPTH * scan;

    // ---- vignette + phosphor tint -----------------------------------------
    float vig = 1.0 - VIGNETTE * smoothstep(0.35, 1.9, edge);
    col *= vig * PHOSPHOR_TINT;

    // ---- analog grain + global flicker -------------------------------------------
    float grain = fract(sin(dot(gl_FragCoord.xy + fract(time) * 91.7, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
    col += grain * GRAIN;
    col *= 1.0 + FLICKER * (hash11(floor(time * 60.0)) - 0.5) * 2.0;

    fragColor = vec4(col, texture(tex, clamp(v_texcoord, 0.0, 1.0)).a);
}
