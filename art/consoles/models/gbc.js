import { sheet, text, piece, window_, badge } from '../art.js'
import { hills, day } from '../scenes.js'

// 7.8 by 13.3 by 2.7 cm, in teal.
export default {
    min: [-4.1, 0, -1.6], max: [4.1, 13.6, 1.9], el: 1.5, yaw: -22, fov: 9, long: 'height',
    show: { kind: 'cart', game: 'gbc', spin: 180, seat: [0, 9.8, -0.75], from: [0, 18.0, -0.75], face: -0.35 },
    decals: [
        sheet(64, 62, piece('Game_Boy_Color_logo.svg', [0.03, 0, 0.605, 0.27], 10.4, 52.4, 24, 5, '#c9ccd6') + window_('Game_Boy_Color_logo.svg', [0, 0.28, 1, 0.72], 35.5, 51.4, 17, 6.6) +
            text(6.1, 20.6, 1.9, 'POWER', { fill: '#c9ccd6', weight: 400 }) + '<path d="M6.3 14.9a2 2 0 0 1 0 2.4M7.4 14.4a3 3 0 0 1 0 3.4M8.5 13.9a4 4 0 0 1 0 4.4" fill="none" stroke="#c9ccd6" stroke-width=".5"/>', 1800),
        sheet(44, 40, hills(88, 80, day, 44), 880),
        badge(),
        sheet(78, 40, text(21.6, 33.4, 2.3, 'SELECT', { fill: '#0b4f52', weight: 700 }) + text(35.4, 33.4, 2.3, 'START', { fill: '#0b4f52', weight: 700 }), 1200),
        sheet(20, 20, text(10, 15, 14, 'A', { weight: 400 }), 160), sheet(20, 20, text(10, 15, 14, 'B', { weight: 400 }), 160)
    ],
    glsl: `
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    vec2 f = p.xy - vec2(0, 6.65);
    // Straight sides, the bottom swelling out in a shallow curve.
    float plan = box4(f, vec2(3.9, 6.65), vec4(0.55, 1.1, 0.55, 1.1));
    plan = smax(plan, length(f - vec2(0, 7.2)) - 13.83, 0.3);
    float d = ext(plan, p.z, 1.28, 0.34);
    d = seam(d, p.z - 0.05, 0.022);
    d = seam(d, max(abs(f.y - 6.0), 0.5 - p.z), 0.022);
    vec2 b = f - vec2(0, 2.75);
    float lens = smax(box4(b, vec2(3.2, 3.1), vec4(0.4, 0.9, 0.4, 0.9)), length(b - vec2(0, 6.0)) - 9.08, 0.4);
    d = cut(d, max(lens, 1.2 - p.z), 0.05);
    vec2 c = f - vec2(-2.25, -1.95);
    d = cut(d, length(vec3(c, p.z - 3.6)) - 2.52, 0.05);
    // Holes over the speaker, in rings.
    vec2 q = f - vec2(2.35, -5.0); float ring = clamp(floor(length(q) / 0.27 + 0.5), 0.0, 3.0), count = max(ring * 6.0, 1.0), a = atan(q.y, q.x), s = 2.0 * PI / count; a -= s * floor(a / s + 0.5);
    vec2 h = ring < 0.5 ? q : length(q) * vec2(cos(a), sin(a)) - vec2(ring * 0.27, 0.0);
    d = cut(d, max(length(h) - 0.075, 0.9 - p.z), 0.03);
    add(r, d, 1.0);
    if (lens < 0.3) add(r, ext(lens + 0.04, p.z - 1.1, 0.19, 0.05), 2.0);
    add(r, dpad(vec3(c, p.z - 1.36), 1.02, 0.35, 0.3), 3.0);
    for (int i = 0; i < 2; i++) { vec2 e = f - (i == 0 ? vec2(1.15, -2.25) : vec2(2.65, -1.75)); d = cyl(e, p.z - 1.32, 0.52, 0.32, 0.14); add(r, smax(d, -(length(vec3(e, p.z - 4.35)) - 2.8), 0.1), i == 0 ? 5.0 : 4.0); }
    for (int i = 0; i < 2; i++) add(r, max(seg3(vec3(f - vec2(-1.75 + 1.4 * float(i), -4.28), p.z - 1.25), vec3(-0.26, 0, 0), vec3(0.26, 0, 0)) - 0.17, -p.z), 3.0);
    // The window for the infra-red.
    add(r, box(p - vec3(0, 13.1, 0.2), vec3(1.0, 0.24, 0.55), 0.1), 6.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    vec2 f = p.xy - vec2(0, 6.65);
    if (id < 1.5) { m.col = hex(0x12999b); m.rough = 0.3; n += (vec3(noise(p * 30.0), noise(p * 30.0 + 7.0), noise(p * 30.0 + 13.0)) - 0.5) * 0.02;
        if (n.z > 0.7) { mould(D2, f, vec2(0, -0.82), vec2(1.9, 0.48), vec3(1, 0, 0), vec3(0, 1, 0), 0.4, n, m); ink(m, decal(D3, f, vec2(0, -3.45), vec2(7.8, 4.0))); } }
    else if (id < 2.5) { m.col = hex(0x121217); m.rough = 0.07; vec2 b = f - vec2(0, 2.75); ink(m, decal(D0, b, vec2(0), vec2(6.4, 6.2)));
        vec2 s = b - vec2(0.12, 0.55); if (box2(s, vec2(2.2, 2.0), 0.02) < 0.0) { vec4 g = decal(D1, s, vec2(0), vec2(4.4, 4.0)); m.col = mix(hex(0x5c625c) * 0.6, g.rgb * g.rgb * 0.3, uPower); m.emit = g.rgb * g.rgb * 0.62 * uPower; }
        float l = length(b - vec2(-2.72, 1.5)); if (l < 0.11) { m.col = mix(hex(0x3a0d0f), hex(0x7a1010), uPower); m.emit = vec3(1.8, 0.08, 0.05) * uPower; } }
    else if (id < 5.5) { m.col = hex(0x1c1c21); m.rough = 0.28; if (id > 3.5) { vec4 g = id < 4.5 ? decal(D4, f, vec2(2.65, -1.75), vec2(0.8)) : decal(D5, f, vec2(1.15, -2.25), vec2(0.8)); m.col = mix(m.col, hex(0x55555c), g.a); } }
    else { m.col = hex(0x2a0c14); m.rough = 0.08; }
}
`
}
