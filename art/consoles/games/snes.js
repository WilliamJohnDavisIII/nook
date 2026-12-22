import { sheet, text, logo } from '../art.js'

// A Super Nintendo cartridge: 13.5 by 8.7 by 1.9 cm, about its own middle.
export default {
    min: [-6.8, -4.4, -1.0], max: [6.8, 4.4, 1.0],
    label: [[-4.72, 3.42, 0.86], [4.72, 3.42, 0.86], [4.72, -2.02, 0.86], [-4.72, -2.02, 0.86]],
    decals: [sheet(100, 40, logo('SNES_logo.svg', 10, 2, 80, 22, '#ffffff') + text(50, 36, 6, 'MODEL NO. SNS-006   MADE IN JAPAN', { weight: 400 }), 1200)],
    glsl: `
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    float d = ext(box4(p.xy, vec2(6.75, 4.35), vec4(0.7, 0.1, 0.7, 0.1)), p.z, 0.93, 0.13);
    d = cut(d, max(abs(abs(p.x) - 5.55) - 0.05, 0.80 - p.z), 0.04);
    d = cut(d, max(abs(abs(p.x) - 6.0) - 0.05, 0.80 - p.z), 0.04);
    d = cut(d, max(box2(p.xy - vec2(0, 0.7), vec2(4.78, 2.78), 0.25), 0.86 - p.z), 0.03);
    // The join, and the two screws round the back.
    d = seam(d, max(abs(p.z + 0.1) - 0.005, 6.2 - max(abs(p.x), abs(p.y) + 2.4)), 0.02);
    vec2 s = vec2(abs(p.x) - 5.2, p.y + 2.6);
    if (p.z < 0.0) { d = cut(d, max(length(s) - 0.36, p.z + 0.4), 0.04); add(r, cyl(s, p.z + 0.45, 0.29, 0.1, 0.03), 3.0); }
    // Underneath it's three openings, with the board in them.
    float ax = abs(p.x), hole = min(box2(vec2(ax, p.z), vec2(3.25, 0.42), 0.05), box2(vec2(ax - 4.55, p.z), vec2(0.85, 0.42), 0.05));
    d = cut(d, max(hole, p.y + 3.3), 0.05);
    add(r, d, 1.0);
    add(r, box(vec3(ax, p.y + 3.2, p.z), vec3(3.1, 0.95, 0.08), 0.02), 4.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    if (id < 1.5) {
        m.col = hex(0xa3a1a6); m.rough = 0.42; n += (vec3(noise(p * 26.0), noise(p * 26.0 + 7.0), noise(p * 26.0 + 13.0)) - 0.5) * 0.045;
        if (n.z > 0.8 && p.z < 0.89 && box2(p.xy - vec2(0, 0.7), vec2(4.72, 2.72), 0.2) < 0.0) { m.col = vec3(0.8); m.rough = 0.26; n = vec3(0, 0, 1); }
        else if (n.z < -0.6) mould(D0, vec2(-p.x, p.y), vec2(0, 1.2), vec2(8.0, 3.2), vec3(-1, 0, 0), vec3(0, 1, 0), 0.8, n, m);
    } else if (id < 3.5) { m.col = hex(0x9a9996); m.metal = 1.0; m.rough = 0.35; }
    else { m.col = hex(0x23513a); m.rough = 0.4; if (abs(fract(p.x / 0.25) - 0.5) < 0.33 && p.y < -3.45) { m.col = hex(0xd9b25a); m.metal = 1.0; m.rough = 0.3; } }
}
`
}
