import { sheet, text, logo, piece } from '../art.js'
import { hills, map, day, dusk } from '../scenes.js'

// 14.9 by 8.5 cm open on the shelf, its lid leaning back. The first, chunky one.
export default {
    min: [-7.7, 0, -7.4], max: [7.7, 10.6, 5.2], el: 27, fov: 13,
    shown: 1,
    show: { kind: 'cart', way: 'nds', game: 'nds', spin: 180, hand: 1.25, seat: [0, 6.6, 3.45], from: [0, 12.4, 3.45], plane: [0, 0, 1, 3.68], reach: [7.7, 10.6, 5.75], onLid: 1, lid: { frames: 40, ease: 1 } },
    decals: [
        sheet(62, 46.5, hills(124, 93, dusk, 62), 1240),
        sheet(62, 46.5, map(124, 93, day, 62), 1240),
        sheet(100, 16, piece('Nintendo_DS_Logo.svg', [0, 0, 0.965, 1], 0, 0, 100, 16, '#c3c5cd'), 1200),
        sheet(20, 20, text(10, 15, 14, 'A', { weight: 400 }), 160), sheet(20, 20, text(10, 15, 14, 'B', { weight: 400 }), 160),
        sheet(20, 20, text(10, 15, 14, 'X', { weight: 400 }), 160), sheet(20, 20, text(10, 15, 14, 'Y', { weight: 400 }), 160),
        sheet(60, 10, text(14, 8, 7, 'SELECT') + text(46, 8, 7, 'START'), 500)
    ],
    glsl: `
// Shut, and stood on its front edge with the slot at the top, when uLid is 0. It's
// tipped down onto its back by 0.45, and open at 1.
float tipped() { return 1.0 - smoothstep(0.0, 0.45, uLid); }
float opened() { return clamp((uLid - 0.4) / 0.6, 0.0, 1.0); }
vec3 laid(vec3 p) { float s = tipped(), a = 1.5708 * s; vec2 q = vec2(p.y, p.z + 2.0 * s - 4.65); return vec3(p.x, q.x * cos(a) + q.y * sin(a), 4.65 - q.x * sin(a) + q.y * cos(a)); }
// The lid's own space: standing back when it's open, flat on the lower half when it's not.
vec3 up(vec3 p) { float o = opened(); p -= vec3(0, 1.75 + 0.64 * (1.0 - smoothstep(0.0, 0.5, o)), -3.45); p.yz = rot(mix(-1.5708, 0.33, o)) * p.yz; return p; }
vec2 map(vec3 p) {
    p = laid(p);
    vec2 r = vec2(1e3, 0.0);
    float ax = abs(p.x);
    // The lower half.
    vec3 b = p - vec3(0, 0.95, 0.4);
    float d = ext(box2(b.xz, vec2(7.45, 4.25), 0.7), b.y, 0.85, 0.3);
    d = seam(d, b.y - 0.1, 0.025);
    vec2 t = vec2(b.x, -b.z);
    float bay = box2(t - vec2(0, -0.05), vec2(3.65, 2.85), 0.18);
    d = cut(d, max(bay, 0.79 - b.y), 0.04);
    float wing = box2(vec2(ax - 5.6, t.y + 0.1), vec2(1.62, 3.1), 0.3);
    d = seam(d, max(abs(wing), 0.0), 0.02);
    vec2 c = t - vec2(-5.6, 0.75);
    d = cut(d, length(vec3(c, b.y - 3.1)) - 2.42, 0.04);
    // Room for the hinge.
    float hy = length(p.yz - vec2(1.75, -3.45));
    d = cut(d, max(hy - 0.86, ax - 5.7), 0.04);
    // The slot for the card, in the back edge.
    d = cut(d, box(p - vec3(0, 0.8, -2.6), vec3(1.76, 0.24, 1.6), 0.04), 0.03);
    add(r, d, 1.0);
    if (bay < 0.3) add(r, ext(bay + 0.04, b.y - 0.70, 0.14, 0.03), 2.0);
    add(r, dpad(vec3(c, b.y - 0.93), 0.92, 0.31, 0.26), 4.0);
    vec2 g = t - vec2(5.6, -0.25);
    for (int i = 0; i < 4; i++) { vec2 o = i == 0 ? vec2(0.88, 0) : i == 1 ? vec2(0, -0.88) : i == 2 ? vec2(0, 0.88) : vec2(-0.88, 0); add(r, smax(cyl(g - o, b.y - 0.92, 0.41, 0.24, 0.11), -(length(vec3(g - o, b.y - 3.6)) - 2.51), 0.08), 5.0 + float(i)); }
    for (int i = 0; i < 2; i++) add(r, box(vec3(t - vec2(5.15 + 0.95 * float(i), 1.95), b.y - 0.86), vec3(0.36, 0.15, 0.12), 0.06), 4.0);
    add(r, box(vec3(t - vec2(-5.6, 2.4), b.y - 0.86), vec3(0.4, 0.15, 0.12), 0.06), 4.0);
    // The lid.
    vec3 u = up(p); vec2 f = u.xy - vec2(0, 4.25);
    float l = ext(box4(f, vec2(7.45, 3.95), vec4(0.7, 0.3, 0.7, 0.3)), u.z, 0.55, 0.22);
    float top = box2(f - vec2(0, 0.1), vec2(3.65, 2.95), 0.18);
    l = cut(l, max(top, 0.47 - u.z), 0.04);
    // Speakers either side.
    vec2 q = vec2(ax - 5.55, f.y + 0.3), kq = clamp(floor(q / 0.42 + 0.5), vec2(-2.0), vec2(2.0));
    if (abs(kq.x) + abs(kq.y) > 3.5) kq.x -= sign(kq.x);
    l = cut(l, max(length(q - kq * 0.42) - 0.085, 0.2 - u.z), 0.03);
    // Little rubber feet that meet the lower half.
    add(r, cyl(vec2(ax - 6.75, f.y - 3.25), u.z - 0.55, 0.17, 0.09, 0.05), 4.0);
    add(r, l, 1.0);
    if (top < 0.3) add(r, ext(top + 0.04, u.z - 0.38, 0.14, 0.03), 3.0);
    // The barrel between them.
    float bar = ext(length(p.yz - vec2(1.75, -3.45)) - 0.72, p.x, 5.62, 0.1);
    bar = seam(bar, abs(ax - 3.9), 0.03);
    add(r, bar, 1.0);
    add(r, box(vec3(ax - 5.6, p.y - 0.1, abs(p.z - 0.4) - 2.9), vec3(0.6, 0.1, 0.4), 0.05), 4.0);
    return r;
}
void screen(sampler2D s, vec2 p, inout Mat m) { m.col = hex(0x101014); m.rough = 0.1; if (box2(p, vec2(3.12, 2.34), 0.02) < 0.0) { vec4 g = decal(s, p, vec2(0), vec2(6.24, 4.68)); m.col = mix(hex(0x232529), g.rgb * g.rgb * 0.3, uPower); m.emit = g.rgb * g.rgb * 0.6 * uPower; } }
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    p = laid(p);
    vec2 t = vec2(p.x, -(p.z - 0.4)); vec3 u = up(p);
    if (id < 1.5) { m.col = hex(0x575a64); m.rough = 0.34; m.f0 = 0.09; n += (vec3(noise(p * 40.0), noise(p * 40.0 + 7.0), noise(p * 40.0 + 13.0)) - 0.5) * 0.05;
        if (u.z < -0.5 && uLid < 0.99) ink(m, decal(D2, vec2(p.x, -u.y), vec2(0, -4.3), vec2(4.4, 0.7)) * vec4(1, 1, 1, 0.8));
        if (p.y < 1.84 && p.y > 1.7 && p.z > 3.0) ink(m, decal(D2, t, vec2(2.05, -3.45), vec2(3.0, 0.48)));
        if (p.y < 1.84 && p.y > 1.7 && p.z > -3.0 && p.x > 4.0) ink(m, decal(D7, t, vec2(5.62, 2.36), vec2(1.7, 0.28)));
        for (int i = 0; i < 2; i++) { float l = length(vec2(p.x - 4.3 - 0.45 * float(i), p.z - 3.95)); if (p.y < 1.84 && p.y > 1.7 && l < 0.09) { m.col = hex(0x202020); m.emit = i == 0 ? vec3(0.15, 1.8, 0.3) * uPower : vec3(0.0); } } }
    else if (id < 2.5) screen(D1, t - vec2(0, -0.05), m);
    else if (id < 3.5) screen(D0, u.xy - vec2(0, 4.35), m);
    else { m.col = hex(0x1e1f24); m.rough = 0.3; if (id > 4.5) { vec2 g = t - vec2(5.6, -0.25); float a = id < 5.5 ? decal(D3, g, vec2(0.88, 0), vec2(0.62)).a : id < 6.5 ? decal(D4, g, vec2(0, -0.88), vec2(0.62)).a : id < 7.5 ? decal(D5, g, vec2(0, 0.88), vec2(0.62)).a : decal(D6, g, vec2(-0.88, 0), vec2(0.62)).a; m.col = mix(m.col, hex(0xa6a8b2), a); } }
}
`
}
