import { sheet, text, piece } from '../art.js'

// A Game Boy Advance cartridge: 5.7 by 3.5 by 0.8 cm, about its own middle.
export default {
    min: [-2.95, -1.85, -0.46], max: [2.95, 1.85, 0.46],
    label: [[-2.13, 0.88, 0.33], [2.13, 0.88, 0.33], [2.13, -1.27, 0.33], [-2.13, -1.27, 0.33]],
    decals: [
        sheet(100, 12, piece('Game_Boy_Advance_logo.svg', [0, 0, 1, 1], 0, 0, 100, 12, '#ffffff', 'light'), 1200),
        sheet(100, 30, text(50, 10, 7, 'MODEL NO. AGB-002', { weight: 400 }) + text(50, 22, 7, 'MADE IN JAPAN', { weight: 400 }), 900)
    ],
    glsl: `
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    // A wide head on a body a little narrower.
    float head = box4(p.xy - vec2(0, 1.0), vec2(2.87, 0.75), vec4(0.4, 0.12, 0.4, 0.12)), body = box2(p.xy + vec2(0, 0.3), vec2(2.66, 1.45), 0.1);
    float d = min(ext(head, p.z, 0.42, 0.1), ext(body, p.z, 0.37, 0.07));
    d = seam(d, max(abs(p.z) - 0.005, 2.4 - max(abs(p.x), abs(p.y) + 0.9)), 0.014);
    if (p.z > 0.0) {
        float pill = seg(p.xy, vec2(-1.75, 1.33), vec2(1.75, 1.33)) - 0.25;
        d = cut(d, max(pill, 0.385 - p.z), 0.02);
        d = cut(d, max(box2(p.xy - vec2(0, -0.195), vec2(2.18, 1.13), 0.14), 0.33 - p.z), 0.025);
    } else {
        vec2 s = p.xy - vec2(0, 0.55);
        d = cut(d, max(length(s) - 0.3, p.z + 0.16), 0.03); add(r, cyl(s, p.z + 0.2, 0.24, 0.08, 0.02), 3.0);
        d = seam(d, max(box2(p.xy - vec2(0, -0.6), vec2(1.7, 0.5), 0.08), 0.25 + p.z), 0.012);
    }
    d = cut(d, box(p - vec3(0, -1.75, -0.04), vec3(2.2, 0.5, 0.16), 0.03), 0.03);
    add(r, d, 1.0);
    add(r, box(p - vec3(0, -1.05, -0.04), vec3(2.15, 0.6, 0.045), 0.01), 4.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    if (id < 1.5) {
        m.col = hex(0x4d4e56); m.rough = 0.4; n += (vec3(noise(p * 46.0), noise(p * 46.0 + 7.0), noise(p * 46.0 + 13.0)) - 0.5) * 0.06;
        if (n.z > 0.8 && p.z < 0.345 && box2(p.xy - vec2(0, -0.195), vec2(2.12, 1.07), 0.11) < 0.0) { m.col = vec3(0.8); m.rough = 0.26; n = vec3(0, 0, 1); }
        else if (n.z > 0.6) mould(D0, p.xy, vec2(0, 1.33), vec2(3.1, 0.372), vec3(1, 0, 0), vec3(0, 1, 0), 0.9, n, m);
        else if (n.z < -0.6) mould(D1, vec2(-p.x, p.y), vec2(0, -0.6), vec2(3.0, 0.9), vec3(-1, 0, 0), vec3(0, 1, 0), 0.8, n, m);
    } else if (id < 3.5) { m.col = hex(0xb9b8b4); m.metal = 1.0; m.rough = 0.35; }
    else { m.col = hex(0x2c5a3c); m.rough = 0.4; if (abs(fract(p.x / 0.13) - 0.5) < 0.32 && p.y < -1.2) { m.col = hex(0xd9b25a); m.metal = 1.0; m.rough = 0.3; } }
}
`
}
