#version 300 es

precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;

layout(location = 0) out vec4 fragColor;

void main() {
    vec2 uv = v_texcoord;

    // subtle horizontal chromatic aberration at screen edges
    float edge = length(uv - vec2(0.5));
    float aberr = 0.00055 * (0.35 + edge);
    float r = texture(tex, clamp(uv + vec2(aberr, 0.0), 0.0, 1.0)).r;
    float g = texture(tex, uv).g;
    float b = texture(tex, clamp(uv - vec2(aberr, 0.0), 0.0, 1.0)).b;
    vec4 color = vec4(r, g, b, texture(tex, uv).a);

    // crisp pixel-locked crt scanlines using screen-space derivative
    float pxStep = max(abs(dFdy(uv.y)), 0.0004);
    float lineIdx = uv.y / pxStep;
    float scan = 0.94 + 0.06 * sin(lineIdx * 3.14159265);
    color.rgb *= scan;

    // subtle phosphor contrast & vignette
    float vig = 1.0 - 0.14 * dot(uv - 0.5, uv - 0.5) * 2.2;
    color.rgb *= clamp(vig, 0.80, 1.0);
    color.g *= 1.02;

    fragColor = color;
}
