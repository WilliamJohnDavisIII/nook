import { sheet, text, logo, piece, badge } from '../art.js'
import { hills, green } from '../scenes.js'

const blue = '#33347f'
// 9 by 14.8 by 3.2 cm.
export default {
    min: [-4.7, 0, -1.8], max: [4.7, 15, 2.1], el: 1.5, yaw: -22, fov: 9, long: 'height',
    spots: { top: [0, 14.8, -0.8] },
    // The game goes down behind the back, label away from you.
    show: { kind: 'cart', game: 'gb', spin: 180, seat: [0, 11.4, -0.75], from: [0, 19.4, -0.75], face: -0.35 },
    decals: [
        sheet(76, 60, '<path d="M3 5.2H19M57.5 5.2H73" stroke="#8a2358" stroke-width=".9"/><path d="M3 7.2H19M57.5 7.2H73" stroke="#33347f" stroke-width=".9"/>' +
            text(38.2, 7, 2.15, 'DOT MATRIX WITH STEREO SOUND', { fill: '#d5d3da', weight: 400, spacing: 0.02 }) + text(7.4, 30, 2.6, 'BATTERY', { fill: '#d5d3da', weight: 400 }), 1800),
        sheet(47, 43, hills(94, 86, green, 47), 940),
        sheet(60, 9, piece('Nintendo.svg', [0.155, 0.3, 0.695, 0.36], 0, 2.4, 19, 6, blue, 'light') + logo('Nintendo_Game_Boy_Logo.svg', 20, 0, 39, 8, blue), 1400),
        sheet(90, 50, text(56, 21, 4, 'B', { fill: blue }) + text(72.5, 14, 4, 'A', { fill: blue }) + `<g transform="translate(1 -5) rotate(-24 27 36)">${text(27, 40, 3.4, 'SELECT', { fill: blue, spacing: 0.3 })}</g><g transform="translate(1 -5) rotate(-24 42 36)">${text(42, 40, 3.4, 'START', { fill: blue, spacing: 0.3 })}</g>`, 1600),
        badge()
    ],
    glsl: `
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    vec2 f = p.xy - vec2(0, 7.4);
    float d = ext(box4(f, vec2(4.5, 7.4), vec4(0.35, 2.1, 0.35, 0.35)), p.z, 1.55, 0.2);
    // The line round the top, where the game goes in, and the two halves.
    d = seam(d, max(abs(f.y - 6.55), 0.6 - p.z), 0.03);
    d = seam(d, max(abs(abs(f.x) - 3.95), 6.55 - f.y), 0.03);
    d = seam(d, p.z - 0.1, 0.025);
    // Grip ridges.
    if (abs(p.x) > 3.9) { float k = clamp(floor(f.y / 0.42 + 0.5), -9.0, -1.0); d = cut(d, max(max(abs(f.y - k * 0.42) - 0.08, abs(p.z + 0.85) - 0.55), 4.42 - abs(p.x)), 0.04); }
    vec2 b = f - vec2(0, 2.95);
    float bez = box4(b, vec2(3.8, 3.0), vec4(0.3, 1.5, 0.3, 0.3));
    d = cut(d, max(bez, 1.47 - p.z), 0.05);
    // Speaker slots.
    vec2 q = rot(0.45) * (f - vec2(2.55, -5.45)); float ks = clamp(floor(q.x / 0.46 + 0.5), -2.5, 2.5); ks = clamp(floor(q.x / 0.46), -3.0, 2.0) + 0.5;
    d = cut(d, max(seg(vec2(q.x - ks * 0.46, q.y), vec2(0, -0.75), vec2(0, 0.75)) - 0.085, 1.0 - p.z), 0.05);
    // Round the buttons.
    vec2 c = f - vec2(-2.75, -2.1);
    d = cut(d, length(vec3(c, p.z - 3.5)) - 2.2, 0.06);
    add(r, d, 1.0);
    if (bez < 0.3 && p.z > 0.8) { add(r, ext(bez + 0.04, p.z - 1.3, 0.2, 0.04), 2.0); }
    add(r, dpad(vec3(c, p.z - 1.62), 1.1, 0.37, 0.32), 3.0);
    for (int i = 0; i < 2; i++) { vec2 a = f - (i == 0 ? vec2(1.12, -2.55) : vec2(2.77, -1.85)); float u = cyl(a, p.z - 1.6, 0.56, 0.34, 0.14); u = smax(u, -(length(vec3(a, p.z - 4.7)) - 2.85), 0.1); add(r, u, 4.0); }
    for (int i = 0; i < 2; i++) { vec2 a = rot(-0.42) * (f - vec2(-1.8 + 1.5 * float(i), -4.2)); add(r, max(seg3(vec3(a, p.z - 1.52), vec3(-0.34, 0, 0), vec3(0.34, 0, 0)) - 0.19, -p.z), 5.0); }
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    vec2 f = p.xy - vec2(0, 7.4);
    if (id < 1.5) { m.col = hex(0xc6c2ba); m.rough = 0.42; n += (vec3(noise(p * 30.0), noise(p * 30.0 + 7.0), noise(p * 30.0 + 13.0)) - 0.5) * 0.05;
        if (n.z > 0.7) { ink(m, decal(D2, f, vec2(-0.75, -0.62), vec2(6.0, 0.9))); ink(m, decal(D3, f, vec2(0, -4.0), vec2(9.0, 5.0))); mould(D4, f, vec2(-2.9, 6.98), vec2(1.7, 0.36), vec3(1, 0, 0), vec3(0, 1, 0), 0.35, n, m); } }
    else if (id < 2.5) { m.col = hex(0x77747f); m.rough = 0.12; vec2 b = f - vec2(0, 2.95); ink(m, decal(D0, b, vec2(0), vec2(7.6, 6.0)));
        vec2 s = b - vec2(0.05, -0.2); if (box2(s, vec2(2.35, 2.15), 0.02) < 0.0) { vec4 g = decal(D1, s, vec2(0), vec2(4.7, 4.3)); m.col = mix(hex(0x8b9159) * 0.75, g.rgb * g.rgb * 0.55, uPower); m.emit = g.rgb * g.rgb * 0.34 * uPower; }
        float l = length(b - vec2(-3.05, 0.85)); if (l < 0.15) { m.col = mix(hex(0x3a0d0f), hex(0x7a1010), uPower); m.emit = vec3(1.8, 0.08, 0.05) * smoothstep(0.15, 0.06, l) * uPower; } }
    else if (id < 3.5) { m.col = hex(0x1b1b1f); m.rough = 0.34; }
    else if (id < 4.5) { m.col = hex(0x9c1f5c); m.rough = 0.22; }
    else { m.col = hex(0x8d8a90); m.rough = 0.5; }
}
`
}
