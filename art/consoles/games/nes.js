import { sheet, text, piece } from '../art.js'

// A Nintendo Entertainment System Game Pak: 12 by 13.3 by 1.7 cm, about its own middle.
export default {
    min: [-6.1, -6.75, -0.92], max: [6.1, 6.75, 0.92],
    label: [[-2.45, 6.1, 0.76], [5.15, 6.1, 0.76], [5.15, -3.6, 0.76], [-2.45, -3.6, 0.76]],
    decals: [sheet(100, 60, piece('Nintendo.svg', [0.07, 0.17, 0.86, 0.66], 26, 4, 48, 12, '#ffffff', 'light', 'none') + text(50, 28, 5, 'NES-GP', { weight: 400 }) + text(50, 38, 5, 'MADE IN JAPAN', { weight: 400 }), 1200)],
    glsl: `
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    float d = ext(box2(p.xy, vec2(6.0, 6.65), 0.16), p.z, 0.83, 0.1);
    d = seam(d, max(abs(p.z) - 0.005, 5.6 - max(abs(p.x), abs(p.y) - 0.65)), 0.02);
    if (p.z > 0.0) {
        // Grips down the left, an arrow under the label, and the label's place.
        float k = clamp(floor((p.y - 1.25) / 0.42 + 0.5), -11.0, 11.0);
        d = cut(d, max(max(abs(p.y - 1.25 - k * 0.42) - 0.12, abs(p.x + 4.25) - 1.35), 0.66 - p.z), 0.05);
        vec2 a = p.xy - vec2(1.35, -5.1); float tri = max(abs(a.x) * 0.8 - a.y * 0.6 - 0.42, a.y - 0.42);
        d = cut(d, max(tri, 0.74 - p.z), 0.03);
        d = cut(d, max(box2(p.xy - vec2(1.35, 1.25), vec2(3.86, 4.91), 0.12), 0.76 - p.z), 0.03);
    } else {
        vec2 s = vec2(abs(p.x) - 4.9, abs(p.y + 0.4) - 4.6);
        d = cut(d, max(length(s) - 0.34, p.z + 0.4), 0.04); add(r, cyl(s, p.z + 0.46, 0.27, 0.1, 0.03), 3.0);
        d = seam(d, max(box2(p.xy - vec2(0, 1.0), vec2(3.6, 2.2), 0.2), 0.6 + p.z), 0.02);
    }
    d = cut(d, max(box2(p.xz, vec2(5.0, 0.5), 0.05), p.y + 5.5), 0.05);
    add(r, d, 1.0);
    add(r, box(p - vec3(0, -5.3, 0), vec3(4.8, 1.0, 0.08), 0.02), 4.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    if (id < 1.5) {
        m.col = hex(0x9b9a97); m.rough = 0.46; n += (vec3(noise(p * 24.0), noise(p * 24.0 + 7.0), noise(p * 24.0 + 13.0)) - 0.5) * 0.06;
        if (n.z > 0.8 && p.z < 0.79 && box2(p.xy - vec2(1.35, 1.25), vec2(3.8, 4.85), 0.1) < 0.0) { m.col = vec3(0.8); m.rough = 0.26; n = vec3(0, 0, 1); }
        else if (n.z < -0.6) mould(D0, vec2(-p.x, p.y), vec2(0, 1.0), vec2(6.2, 3.72), vec3(-1, 0, 0), vec3(0, 1, 0), 0.8, n, m);
    } else if (id < 3.5) { m.col = hex(0x9a9996); m.metal = 1.0; m.rough = 0.35; }
    else { m.col = hex(0x23513a); m.rough = 0.4; if (abs(fract(p.x / 0.25) - 0.5) < 0.33 && p.y < -5.6) { m.col = hex(0xd9b25a); m.metal = 1.0; m.rough = 0.3; } }
}
`
}
