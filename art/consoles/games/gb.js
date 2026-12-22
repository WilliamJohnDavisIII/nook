import { sheet, text, logo, piece } from '../art.js'

// A Game Boy cartridge: 5.7 by 6.5 by 0.8 cm, about its own middle, label to the front.
export default {
    min: [-2.9, -3.3, -0.45], max: [2.9, 3.3, 0.45],
    // The label's corners, from its top left round.
    label: [[-2.06, 1.67, 0.36], [2.06, 1.67, 0.36], [2.06, -1.93, 0.36], [-2.06, -1.93, 0.36]],
    decals: [
        sheet(60, 13, piece('Nintendo.svg', [0.155, 0.3, 0.695, 0.36], 1, 3.6, 18, 6, '#ffffff', 'light') + logo('Nintendo_Game_Boy_Logo.svg', 21, 2.2, 37, 8.4, '#ffffff'), 1200),
        sheet(100, 34, text(50, 9, 6.4, 'MODEL NO. DMG-A', { weight: 400 }) + text(50, 19, 6.4, 'PAT. PEND.', { weight: 400 }) + text(50, 29, 6.4, 'MADE IN JAPAN', { weight: 400 }), 900)
    ],
    glsl: `
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    float d = ext(box4(p.xy, vec2(2.85, 3.25), vec4(0.12, 0.12, 0.22, 0.12)), p.z, 0.4, 0.07);
    // The corner the power switch slides into, and the join down the sides.
    d = cut(d, box2(p.xy - vec2(2.95, 3.3), vec2(0.34, 0.42), 0.05), 0.04);
    d = seam(d, max(abs(p.z) - 0.005, 2.6 - max(abs(p.x), abs(p.y) - 0.4)), 0.014);
    if (p.z > 0.0) {
        float pill = seg(p.xy, vec2(-1.55, 2.5), vec2(1.55, 2.5)) - 0.37;
        float k = clamp(floor((p.y - 2.5) / 0.19 + 0.5), -2.0, 2.0);
        d = cut(d, max(max(abs(p.y - 2.5 - k * 0.19) - 0.045, abs(p.x) - 2.55), max(0.33 - p.z, 0.09 - pill)), 0.035);
        d = cut(d, max(pill, 0.355 - p.z), 0.03);
        d = cut(d, max(box2(p.xy - vec2(0, -0.13), vec2(2.13, 1.87), 0.13), 0.36 - p.z), 0.025);
        vec2 a = p.xy - vec2(0, -2.55); float tri = max(abs(a.x) * 0.76 - a.y * 0.65 - 0.17, a.y - 0.17);
        d = cut(d, max(tri, 0.355 - p.z), 0.02);
    } else {
        vec2 s = p.xy - vec2(0, 1.0);
        d = cut(d, max(length(s) - 0.36, p.z + 0.16), 0.03);
        float bit = cyl(s, p.z + 0.2, 0.29, 0.08, 0.02), a = atan(s.y, s.x);
        bit = cut(bit, max(length(s) - 0.17 - 0.03 * cos(a * 6.0), p.z + 0.25), 0.01);
        add(r, bit * 0.8, 3.0);
        d = seam(d, max(box2(p.xy - vec2(0, -1.4), vec2(2.1, 0.75), 0.1), 0.3 + p.z), 0.012);
    }
    // Open underneath, with the contacts showing.
    d = cut(d, box(p - vec3(0, -3.2, -0.06), vec3(2.3, 0.62, 0.17), 0.04), 0.03);
    add(r, d, 1.0);
    add(r, box(p - vec3(0, -2.2, -0.06), vec3(2.25, 0.86, 0.045), 0.01), 4.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    if (id < 1.5) {
        m.col = hex(0xb1afa9); m.rough = 0.46; n += (vec3(noise(p * 46.0), noise(p * 46.0 + 7.0), noise(p * 46.0 + 13.0)) - 0.5) * 0.07;
        vec2 c = p.xy - vec2(0, -0.13);
        if (n.z > 0.8 && p.z < 0.375 && box2(c, vec2(2.06, 1.8), 0.1) < 0.0) { m.col = vec3(0.8); m.rough = 0.3; n = vec3(0, 0, 1); }
        else if (n.z > 0.6) mould(D0, p.xy, vec2(0, 2.5), vec2(3.0, 0.65), vec3(1, 0, 0), vec3(0, 1, 0), 0.9, n, m);
        else if (n.z < -0.6) mould(D1, vec2(-p.x, p.y), vec2(0, -1.4), vec2(3.6, 1.22), vec3(-1, 0, 0), vec3(0, 1, 0), 0.8, n, m);
    } else if (id < 3.5) { m.col = hex(0xb9b8b4); m.metal = 1.0; m.rough = 0.35; }
    else { m.col = hex(0x2c5a3c); m.rough = 0.4; float k = abs(fract(p.x / 0.142) - 0.5); if (k < 0.32 && p.y < -2.35) { m.col = hex(0xd9b25a); m.metal = 1.0; m.rough = 0.3; } }
}
`
}
