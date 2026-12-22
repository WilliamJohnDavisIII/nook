import { sheet, text, logo, piece } from '../art.js'

// A Nintendo 64 cartridge: 11.6 by 7.6 by 1.9 cm, about its own middle.
export default {
    min: [-5.85, -4.1, -1.02], max: [5.85, 3.75, 1.02], step: '0.8',
    label: [[-3.7, 2.5, 0.86], [3.7, 2.5, 0.86], [3.7, -1.8, 0.86], [-3.7, -1.8, 0.86]],
    decals: [sheet(100, 46, piece('Nintendo.svg', [0.07, 0.17, 0.86, 0.66], 24, 4, 52, 13, '#ffffff', 'light', 'none') + text(50, 29, 6, 'MODEL NO. NUS-006 (USA)', { weight: 400 }) + text(50, 39, 6, 'MADE IN JAPAN', { weight: 400 }), 1200)],
    glsl: `
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    float ax = abs(p.x), bow = 3.6 - 0.016 * p.x * p.x;
    float d = max(smax(ax - 5.75, p.y - bow, 1.3), -4.0 - p.y);
    d = ext(d, p.z, 0.95, 0.2);
    d = seam(d, ax - 4.25, 0.035);
    if (p.z > 0.0) d = cut(d, max(box2(p.xy - vec2(0, 0.35), vec2(3.75, 2.2), 0.3), 0.86 - p.z), 0.03);
    else {
        d = seam(d, max(box2(p.xy - vec2(0, 0.3), vec2(3.6, 2.4), 0.25), 0.7 + p.z), 0.025);
        // Grips down both sides, and two screws.
        float k = clamp(floor(p.y / 0.5 + 0.5), -4.0, 3.0);
        d = cut(d, max(max(abs(p.y - k * 0.5) - 0.09, abs(ax - 5.0) - 0.42), 0.88 + p.z), 0.04);
        vec2 s = vec2(ax - 3.6, p.y + 3.0);
        d = cut(d, max(length(s) - 0.36, p.z + 0.4), 0.04); add(r, cyl(s, p.z + 0.46, 0.29, 0.1, 0.03), 3.0);
    }
    // Open underneath, with the board in it.
    d = cut(d, max(box2(vec2(p.x, p.z), vec2(4.0, 0.46), 0.06), p.y + 3.1), 0.05);
    add(r, d * 0.95, 1.0);
    add(r, box(p - vec3(0, -2.95, 0), vec3(3.8, 0.85, 0.07), 0.02), 4.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    if (id < 1.5) {
        m.col = hex(0x8c8b92); m.rough = 0.42; n += (vec3(noise(p * 26.0), noise(p * 26.0 + 7.0), noise(p * 26.0 + 13.0)) - 0.5) * 0.045;
        if (n.z > 0.8 && p.z < 0.89 && box2(p.xy - vec2(0, 0.35), vec2(3.7, 2.15), 0.25) < 0.0) { m.col = vec3(0.8); m.rough = 0.24; n = vec3(0, 0, 1); }
        else if (n.z < -0.6) mould(D0, vec2(-p.x, p.y), vec2(0, 0.4), vec2(6.4, 2.94), vec3(-1, 0, 0), vec3(0, 1, 0), 0.8, n, m);
    } else if (id < 3.5) { m.col = hex(0x9a9996); m.metal = 1.0; m.rough = 0.35; }
    else { m.col = hex(0x23513a); m.rough = 0.4; if (abs(fract(p.x / 0.25) - 0.5) < 0.33 && p.y < -3.3) { m.col = hex(0xd9b25a); m.metal = 1.0; m.rough = 0.3; } }
}
`
}
