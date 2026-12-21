import { sheet, text, logo, piece } from '../art.js'

// 19 by 19.5 by 7.6 cm: a white square, its big round lid sunk in a top that
// climbs to the back.
export default {
    min: [-9.8, 0, -10.0], max: [9.8, 7.9, 10.3], el: 28, fov: 15, small: 1.0,
    spots: { lid: [0, 6.95, -1.0], lidLeft: [-6.9, 6.95, -1.0], lidRight: [6.9, 6.95, -1.0], lidFront: [0, 6.3, 5.9], lidBack: [0, 7.5, -7.9] },
    decals: [
        sheet(100, 76, logo('Dreamcast_logo.svg', 0, 0, 100, 76)),
        sheet(120, 40, piece('Sega_logo.svg', [0, 0, 1, 1], 0, 0, 120, 40, '#8d8f94', 'dark')),
        sheet(60, 16, text(30, 12, 11, 'POWER', { spacing: 0.6 }), 600),
        sheet(60, 16, text(30, 12, 11, 'OPEN', { spacing: 0.6 }), 600),
        sheet(180, 12, ['A', 'B', 'C', 'D'].map((l, i) => text(22.5 + 45 * i, 10, 10.5, l, { fill: '#a3a5a9', weight: 400 })).join(''), 900)
    ],
    glsl: `
const vec2 C = vec2(0.0, -1.0);
float deck(float z) { return 6.72 - 0.105 * z - 0.0042 * z * z - 0.55 * smoothstep(6.8, 9.6, z); }
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    float ax = abs(p.x), sx = p.x > 0.0 ? 1.0 : -1.0;
    float w = 9.55 - 0.05 * max(p.y - 2.4, 0.0) - 0.1 * max(2.4 - p.y, 0.0), f = 9.75 - 0.05 * max(p.y - 2.4, 0.0) - 0.1 * max(2.4 - p.y, 0.0);
    float plan = box2(p.xz, vec2(w, f), 0.8);
    float dz = deck(p.z), top = (p.y - dz + 0.004 * ax * ax) * 0.92;
    float d = smax(smax(plan, top, 0.42), 1.1 - p.y, 0.25);
    d = seam(d, p.y - 2.35, 0.035);
    vec2 q = p.xz - C; float ro = length(q);
    // Two cuts from the lid to the back corners.
    vec2 c = vec2(ax, p.z) - vec2(4.6, -6.0), e = normalize(vec2(1.0, -0.86));
    if (p.y > 4.0) {
        float line = abs(dot(c, vec2(-e.y, e.x)));
        d = cut(d, max(max(line - 0.06, 7.0 - ro), dz - 0.55 - p.y), 0.04);
        // The lid sits in a round well, a hair below the rest.
        d = cut(d, max(ro - 7.22, dz - 0.75 - p.y), 0.07);
        float lid = smax(ro - 7.04, (p.y - dz - 0.05 + 0.0032 * ro * ro) * 0.95, 0.16); lid = smax(lid, dz - 1.2 - p.y, 0.1);
        // The arrowhead: grey, with a clear tip over the light.
        float tri = max((abs(q.x) * 0.905 + (q.y - 7.15) * 0.425), 4.45 - q.y);
        tri = max(tri, 4.55 - q.y + 0.05 * q.x * q.x);
        lid = seam(lid, tri, 0.025); lid = seam(lid, max(tri, abs(q.y - 5.85) - 0.02), 0.02);
        add(r, lid, 2.0);
        // Power and open.
        vec2 b = vec2(ax - 7.35, p.z - 6.75); float rb = length(b);
        d = cut(d, max(rb - 1.32, dz - 0.6 - p.y), 0.06);
        float key = smax(rb - 1.22, (p.y - dz - 0.12) * 0.95, 0.16); key = smax(key, dz - 0.9 - p.y, 0.05); add(r, key, 3.0);
        // Little ticks down each side.
        for (int i = 0; i < 5; i++) { vec2 k = vec2(ax - 8.35 + 0.10 * float(i), p.z - 3.9 + 1.75 * float(i)); d = min(d, box(vec3(k.x, p.y - deck(p.z) + 0.30, k.y), vec3(0.16, 0.04, 0.05), 0.02)); }
    }
    // Slats in the sides.
    if (ax > 8.6) { float k = clamp(floor((p.z - 2.6) / 0.62 + 0.5), -3.0, 3.0); d = cut(d, max(max(abs(p.z - 2.6 - k * 0.62) - 0.16, abs(p.y - 3.7) - 0.95), 9.0 - ax), 0.05); }
    // The port panel stands proud of the front, tipped back.
    if (p.z > 7.0) {
        float face = 10.0 - 0.10 * abs(p.y - 2.2);
        float panel = smax(box2(p.xy - vec2(0.0, 2.25), vec2(6.35, 1.62), 0.18), abs(p.z - 8.4) - face + 8.4, 0.12);
        float cell = clamp(floor(p.x / 3.05), -2.0, 1.0) * 3.05 + 1.525; vec2 o = vec2(p.x - cell, p.y - 2.1);
        // A round dish under each port, and the port.
        float dish = length(vec3(o.x, o.y + 0.28, p.z - 12.05)) - 2.36; panel = cut(panel, dish, 0.1);
        float port = box4(o, vec2(0.78, 0.6), vec4(0.12, 0.42, 0.12, 0.42));
        panel = cut(panel, max(port, 8.5 - p.z), 0.04); d = cut(d, max(port, 8.5 - p.z), 0.04);
        add(r, panel * 0.92, 4.0);
        float lining = max(max(abs(port + 0.05) - 0.05, 8.5 - p.z), p.z - 9.72); add(r, lining, 5.0);
        float plug = box(vec3(o.x, o.y + 0.1, p.z - 9.0), vec3(0.5, 0.22, 0.6), 0.05); add(r, plug, 6.0);
        float pin = 1e3; for (int i = 0; i < 3; i++) pin = min(pin, box(vec3(o.x + 0.26 - 0.26 * float(i), o.y - 0.17, p.z - 9.1), vec3(0.06, 0.06, 0.45), 0.02)); add(r, pin, 7.0);
    }
    add(r, d, 1.0);
    // A narrower base, so it seems to float.
    add(r, smax(box2(p.xz, vec2(8.5, 8.7), 0.7), abs(p.y - 0.75) - 0.7, 0.15), 8.0);
    add(r, box(vec3(ax - 7.0, p.y - 0.14, abs(p.z) - 7.4), vec3(0.8, 0.14, 0.5), 0.08), 9.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    vec2 q = p.xz - C, u = vec2(p.x, -p.z);
    m.rough = 0.4; m.col = hex(0xdfe0e0);
    vec3 grain = (vec3(noise(p * 26.0), noise(p * 26.0 + 7.0), noise(p * 26.0 + 13.0)) - 0.5);
    float line = abs(length(q) - 7.13);
    if (id < 1.5) { n += grain * 0.02; if (n.z > 0.45 && p.y > 3.9) ink(m, decal(D1, p.xy, vec2(0.0, 4.55), vec2(2.35, 0.783))); }
    else if (id < 2.5) {
        n += grain * 0.012; m.rough = 0.34;
        if (n.y > 0.5) {
            ink(m, decal(D0, u, vec2(0.0, 3.2), vec2(3.3, 2.5)));
            float tri = max(max((abs(q.x) * 0.905 + (q.y - 7.15) * 0.425), 4.45 - q.y), 4.55 - q.y + 0.05 * q.x * q.x);
            if (tri < 0.0) { m.col = hex(0xbfc1c4); m.rough = 0.25; if (q.y > 5.85) { m.col = hex(0xd07030); m.rough = 0.12; m.emit = vec3(0.62, 0.17, 0.02); } }
        }
    } else if (id < 3.5) { m.col = hex(0xd9dada); m.rough = 0.3; if (n.y > 0.5) { if (p.x < 0.0) mould(D2, u, vec2(-7.35, -6.75), vec2(1.9, 0.507), vec3(1, 0, 0), vec3(0, 0, -1), 1.8, n, m); else mould(D3, u, vec2(7.35, -6.75), vec2(1.9, 0.507), vec3(1, 0, 0), vec3(0, 0, -1), 1.8, n, m); } }
    else if (id < 4.5) { m.col = hex(0xd2d3d4); m.rough = 0.42; if (n.z > 0.5) ink(m, decal(D4, p.xy, vec2(0.0, 3.42), vec2(12.2, 0.813))); }
    else if (id < 5.5) { m.col = hex(0x232427); m.rough = 0.35; }
    else if (id < 6.5) { m.col = hex(0x3a3b3f); }
    else if (id < 7.5) { m.col = hex(0xd8b56a); m.metal = 1.0; m.rough = 0.3; }
    else { m.col = hex(id < 8.5 ? 0xcfd0d1 : 0x55565a); m.rough = 0.5; }
    if (id < 2.5 && p.y > 4.0) m.col *= mix(0.45, 1.0, smoothstep(0.05, 0.13, line));
}
`
}
