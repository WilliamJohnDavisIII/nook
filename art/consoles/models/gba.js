import { sheet, text, piece, badge } from '../art.js'
import { hills, day } from '../scenes.js'

// 14.5 by 8.2 by 2.45 cm, in indigo.
export default {
    min: [-7.6, 0, -1.5], max: [7.6, 8.5, 1.9], el: 2, yaw: -16, fov: 9,
    show: { kind: 'cart', game: 'gba', spin: 180, seat: [0, 6.25, -0.66], from: [0, 11.6, -0.66], face: -0.25 },
    decals: [
        sheet(100, 12, piece('Game_Boy_Advance_logo.svg', [0, 0, 1, 1], 0, 0, 100, 12, '#d9dae2', 'light'), 1200),
        sheet(60, 40, hills(120, 80, day, 60), 1200),
        badge(),
        sheet(60, 16, text(30, 12, 11, 'START'), 400), sheet(60, 16, text(30, 12, 11, 'SELECT'), 400),
        sheet(20, 20, text(10, 15, 14, 'A', { weight: 400 }), 160), sheet(20, 20, text(10, 15, 14, 'B', { weight: 400 }), 160)
    ],
    glsl: `
POLY(9)
const vec2 SIDE[9] = vec2[9](vec2(0, 2.55), vec2(3.5, 2.5), vec2(4.8, 1.92), vec2(5.5, 1.55), vec2(5.68, 0.5), vec2(5.5, -1.0), vec2(4.5, -1.95), vec2(2.9, -2.42), vec2(0, -2.55));
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    vec2 f = p.xy - vec2(0, 4.1); float ax = abs(p.x);
    float plan = poly(f, SIDE) - 1.55;
    float d = ext(plan, p.z, 1.12, 0.42);
    d = seam(d, p.z + 0.05, 0.022);
    // The shoulders, let into the top corners.
    float sh = max(max(4.35 - ax, 1.25 - f.y), abs(p.z + 0.35) - 0.55);
    float shoulder = smax(ext(plan - 0.05, p.z, 1.14, 0.42), max(max(4.42 - ax, 1.35 - f.y), abs(p.z + 0.35) - 0.5), 0.08);
    d = cut(d, max(sh, -plan - 0.6), 0.05);
    add(r, shoulder, 4.0);
    vec2 b = f - vec2(0, 0.25);
    float lens = box2(b, vec2(3.95 - 0.08 * b.y, 2.9), 0.55);
    d = cut(d, max(lens, 1.03 - p.z), 0.05);
    vec2 c = f - vec2(-5.45, 0.95);
    d = cut(d, length(vec3(c, p.z - 3.3)) - 2.38, 0.05);
    // Slits over the speaker.
    vec2 q = rot(-0.12) * (f - vec2(5.35, -1.75)); float k = clamp(floor(q.y / 0.27 + 0.5), -2.0, 3.0);
    d = cut(d, max(seg(vec2(q.x, q.y - k * 0.27), vec2(-0.75, 0), vec2(0.75, 0)) - 0.055, 0.7 - p.z), 0.03);
    add(r, d, 1.0);
    if (lens < 0.3) add(r, ext(lens + 0.04, p.z - 0.95, 0.19, 0.06), 2.0);
    add(r, dpad(vec3(c, p.z - 1.2), 0.92, 0.32, 0.28), 3.0);
    for (int i = 0; i < 2; i++) { vec2 a = f - (i == 0 ? vec2(4.85, 0.55) : vec2(6.12, 1.0)); add(r, smax(cyl(a, p.z - 1.16, 0.5, 0.3, 0.14), -(length(vec3(a, p.z - 4.2)) - 2.82), 0.1), i == 0 ? 6.0 : 5.0); }
    for (int i = 0; i < 2; i++) add(r, cyl(f - vec2(-4.65, -1.05 - 0.72 * float(i)), p.z - 1.08, 0.2, 0.22, 0.09), 3.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    vec2 f = p.xy - vec2(0, 4.1);
    if (id < 1.5) { m.col = hex(0x5748a3); m.rough = 0.32; n += (vec3(noise(p * 30.0), noise(p * 30.0 + 7.0), noise(p * 30.0 + 13.0)) - 0.5) * 0.025;
        if (n.z > 0.7) { mould(D2, f, vec2(0, 3.62), vec2(1.7, 0.42), vec3(1, 0, 0), vec3(0, 1, 0), 0.4, n, m);
            mould(D3, f, vec2(-5.4, -1.05), vec2(1.0, 0.27), vec3(1, 0, 0), vec3(0, 1, 0), 0.4, n, m); mould(D4, f, vec2(-5.45, -1.77), vec2(1.0, 0.27), vec3(1, 0, 0), vec3(0, 1, 0), 0.4, n, m);
            float l = length(f - vec2(4.75, 2.2)); if (l < 0.11) { m.col = mix(hex(0x1f3a26), hex(0x1d6b2c), uPower); m.emit = vec3(0.12, 1.7, 0.3) * uPower; } } }
    else if (id < 2.5) { m.col = hex(0x111116); m.rough = 0.07; vec2 b = f - vec2(0, 0.25); ink(m, decal(D0, b, vec2(0, -2.42), vec2(4.2, 0.5)));
        vec2 s = b - vec2(0, 0.3); if (box2(s, vec2(3.06, 2.04), 0.02) < 0.0) { vec4 g = decal(D1, s, vec2(0), vec2(6.12, 4.08)); m.col = mix(hex(0x3c423e) * 0.6, g.rgb * g.rgb * 0.3, uPower); m.emit = g.rgb * g.rgb * 0.62 * uPower; } }
    else if (id < 3.5) { m.col = hex(0xc9c9d2); m.rough = 0.3; }
    else if (id < 4.5) { m.col = hex(0xc4c4d2); m.rough = 0.24; }
    else { m.col = hex(0xc9c9d2); m.rough = 0.28; vec4 g = id < 5.5 ? decal(D5, f, vec2(6.12, 1.0), vec2(0.75)) : decal(D6, f, vec2(4.85, 0.55), vec2(0.75)); m.col = mix(m.col, hex(0x9292a0), g.a); }
}
`
}
