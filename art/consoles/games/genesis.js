import { sheet, text, piece } from '../art.js'

// A Genesis cartridge: 10.6 by 8.4 by 1.6 cm, about its own middle, with rounded shoulders.
export default {
    min: [-5.4, -4.3, -0.86], max: [5.4, 4.3, 0.86],
    label: [[-4.68, 3.02, 0.72], [4.68, 3.02, 0.72], [4.68, -1.92, 0.72], [-4.68, -1.92, 0.72]],
    decals: [sheet(100, 40, piece('Sega_logo.svg', [0, 0, 1, 1], 25, 3, 50, 16, '#ffffff', 'dark') + text(50, 34, 6, 'MADE IN JAPAN', { weight: 400 }), 1200)],
    glsl: `
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    float d = ext(box4(p.xy, vec2(5.3, 4.2), vec4(1.25, 0.1, 1.25, 0.1)), p.z, 0.8, 0.22);
    if (p.z > 0.0) {
        d = cut(d, max(box2(p.xy - vec2(0.0, 0.55), vec2(4.72, 2.5), 0.2), 0.72 - p.z), 0.03);
        // Ribs across the foot.
        float k = clamp(floor((p.y + 3.1) / 0.3 + 0.5), -2.0, 2.0);
        d = cut(d, max(max(abs(p.y + 3.1 - k * 0.3) - 0.07, abs(p.x) - 3.6), 0.74 - p.z), 0.03);
    } else {
        d = seam(d, max(box2(p.xy - vec2(0, 0.6), vec2(3.9, 1.7), 0.2), 0.6 + p.z), 0.02);
        vec2 s = p.xy + vec2(0, 2.6);
        d = cut(d, max(length(s) - 0.36, p.z + 0.3), 0.04); add(r, cyl(s, p.z + 0.36, 0.29, 0.1, 0.03), 3.0);
    }
    d = seam(d, max(abs(p.z) - 0.005, 4.7 - max(abs(p.x), abs(p.y) + 1.0)), 0.018);
    d = cut(d, max(box2(p.xz, vec2(3.9, 0.36), 0.05), p.y + 3.2), 0.05);
    add(r, d, 1.0);
    add(r, box(p - vec3(0, -3.0, 0), vec3(3.7, 0.95, 0.07), 0.02), 4.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    if (id < 1.5) {
        m.col = hex(0x222226); m.rough = 0.34; n += (vec3(noise(p * 26.0), noise(p * 26.0 + 7.0), noise(p * 26.0 + 13.0)) - 0.5) * 0.03;
        if (n.z > 0.8 && p.z < 0.75 && box2(p.xy - vec2(0, 0.55), vec2(4.66, 2.45), 0.15) < 0.0) { m.col = vec3(0.8); m.rough = 0.26; n = vec3(0, 0, 1); }
        else if (n.z < -0.6) mould(D0, vec2(-p.x, p.y), vec2(0, 0.6), vec2(7.0, 2.8), vec3(-1, 0, 0), vec3(0, 1, 0), 0.8, n, m);
    } else if (id < 3.5) { m.col = hex(0x9a9996); m.metal = 1.0; m.rough = 0.35; }
    else { m.col = hex(0x23513a); m.rough = 0.4; if (abs(fract(p.x / 0.25) - 0.5) < 0.33 && p.y < -3.35) { m.col = hex(0xd9b25a); m.metal = 1.0; m.rough = 0.3; } }
}
`
}
