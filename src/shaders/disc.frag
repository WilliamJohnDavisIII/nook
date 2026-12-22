#version 440
// A disc, wherever it is in front of the console's camera: this follows the line
// of sight for each point until it meets it. The same three lamps are on it as
// on the console.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float black;      // a PlayStation's
    float printed;    // whether there's a cover to print on it
    float turn;       // how far it's spun, in radians
    float blur;       // how much of a turn it's smeared over
    float seated;     // whether the console's light and shade is on it
    float unlit;
    vec4 pane;        // from here to the camera's pane: offset, then scale
    vec4 well;        // from the camera's pane to a picture in the light sheet
    vec4 cell;        // that picture in the sheet
    vec4 eyeAt;
    vec4 eyeRight;
    vec4 eyeUp;
    vec4 eyeFwd;
    vec4 centre;
    vec4 axisU;       // across the printed side, and up it
    vec4 axisV;
    vec4 tint;
    float hide;       // whether the console can cover it
    vec4 ahead;       // from here to the picture of what's in front
};
layout(binding = 1) uniform sampler2D printing;
layout(binding = 2) uniform sampler2D light;
layout(binding = 3) uniform sampler2D mask;

const float TAU = 6.2831853;
vec3 rainbow(float t) { return clamp(vec3(abs(t * 6.0 - 3.0) - 1.0, 2.0 - abs(t * 6.0 - 2.0), 2.0 - abs(t * 6.0 - 4.0)), 0.0, 1.0); }

void main() {
    vec2 at = pane.xy + qt_TexCoord0 * pane.zw;
    vec3 d = normalize(eyeFwd.xyz + eyeRight.xyz * at.x + eyeUp.xyz * at.y);
    vec3 n = cross(axisU.xyz, axisV.xyz);
    float s = dot(centre.xyz - eyeAt.xyz, n) / dot(d, n);
    vec3 hit = eyeAt.xyz + d * s, off = hit - centre.xyz;
    vec2 p = vec2(dot(off, axisU.xyz), dot(off, axisV.xyz)) / radius;
    float r = length(p), px = max(fwidth(r), 1e-4);
    if (r > 1.0 + px) { fragColor = vec4(0.0); return; }

    bool front = dot(d, n) < 0.0;
    vec3 face = front ? n : -n;
    float a = atan(p.y, p.x) - turn;
    // Which way the grooves run here.
    vec3 along = normalize(axisV.xyz * p.x - axisU.xyz * p.y);
    vec3 lamp[3] = vec3[3](normalize(vec3(-0.62, 0.95, 0.62)), normalize(vec3(0.95, 0.42, -0.75)), normalize(vec3(0.75, 0.32, 1.0)));
    float power[3] = float[3](1.0, 0.8, 0.45);
    vec3 sheen = vec3(0.0);
    float soft = 0.0;
    for (int i = 0; i < 3; i++) {
        vec3 h = normalize(lamp[i] - d);
        float t = dot(along, h), up_ = max(dot(face, lamp[i]), 0.0);
        float streak = pow(max(1.0 - t * t, 0.0), 90.0) * smoothstep(0.0, 0.25, dot(face, lamp[i]) + 0.12) * power[i];
        float spread = dot(lamp[i] - d, normalize(axisU.xyz * p.x + axisV.xyz * p.y));
        sheen += streak * mix(vec3(1.0), rainbow(fract(abs(spread) * 1.7 + 0.1)) * 1.7, 0.62);
        soft += up_ * power[i];
    }

    vec3 metal = black > 0.5 ? vec3(0.018, 0.018, 0.026) : vec3(0.40, 0.41, 0.43);
    vec3 c;
    if (front && printed > 0.5) {
        vec3 ink = vec3(0.0);
        // Smeared round while it's spinning.
        int steps = blur > 0.01 ? 12 : 1;
        vec2 dx = dFdx(p) * 0.5, dy = dFdy(p) * 0.5;
        for (int i = 0; i < steps; i++) {
            float b = a + (steps > 1 ? (float(i) / 11.0 - 0.5) * blur : 0.0);
            ink += pow(textureGrad(printing, vec2(cos(b), -sin(b)) * r * 0.5 + 0.5, dx, dy).rgb, vec3(2.2));
        }
        c = ink / float(steps) * (0.62 + 0.30 * soft) + sheen * 0.05 + 0.01;
        float rim = smoothstep(0.972 - px, 0.972 + px, r);
        c = mix(c, metal * 0.8 + sheen * 0.35, rim);
    } else {
        c = metal * (0.55 + 0.4 * soft) + sheen * (black > 0.5 ? 0.42 : 0.75);
        if (front) c = mix(c, pow(tint.rgb, vec3(2.2)) * (0.5 + 0.35 * soft), 0.75);
        // Where the tracks stop.
        c *= 1.0 - 0.25 * smoothstep(px, 0.0, abs(r - 0.955)) - 0.3 * smoothstep(px * 1.5, 0.0, abs(r - 0.40));
    }
    // The clear middle, with its moulded ring, and the hole.
    float clear_ = smoothstep(0.335 + px, 0.335 - px, r);
    vec3 hub = (black > 0.5 ? vec3(0.03) : vec3(0.42, 0.43, 0.45)) * (0.5 + 0.35 * soft);
    hub += 0.18 * smoothstep(px * 2.0, 0.0, abs(r - 0.285)) + 0.10 * smoothstep(px * 2.0, 0.0, abs(r - 0.315)) + sheen * 0.10;
    c = mix(c, hub, clear_);
    float alpha = mix(1.0, black > 0.5 ? 0.97 : 0.86, clear_);
    // Its edge catches the light, and so does the edge of the hole.
    c += 0.22 * smoothstep(px * 1.6, 0.0, abs(r - 0.994)) + 0.16 * smoothstep(px * 1.6, 0.0, abs(r - 0.128));
    alpha *= smoothstep(1.0 + px, 1.0 - px, r) * smoothstep(0.125 - px, 0.125 + px, r);

    if (seated > 0.0) {
        vec2 w = well.xy + at * well.zw;
        vec4 l = w == clamp(w, 0.0, 1.0) ? texture(light, cell.xy + w * cell.zw) : vec4(0.0);
        // How it's lit in there, against how it'd be lit in the open.
        vec3 shade = l.a > 0.01 ? pow(l.rgb / l.a, vec3(2.2)) / 0.80 : vec3(0.0);
        c *= mix(vec3(1.0), shade, seated);
        alpha *= mix(1.0, l.a, seated);
    }
    if (hide > 0.5) {
        vec2 m = ahead.xy + qt_TexCoord0 * ahead.zw;
        if (m == clamp(m, 0.0, 1.0)) alpha *= 1.0 - texture(mask, m).r;
    }
    c *= 1.0 - unlit;
    c = c / (1.0 + max(c - 0.75, 0.0));
    fragColor = vec4(pow(clamp(c, 0.0, 1.0), vec3(1.0 / 2.2)) * alpha, alpha) * qt_Opacity;
}
