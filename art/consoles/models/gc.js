import { sheet, text, piece, badge } from '../art.js'

// 15 by 16.1 by 11 cm, in indigo, with its handle behind.
export default {
    min: [-7.8, 0, -10.6], max: [7.8, 11.6, 8.6], el: 28, fov: 15,
    show: { kind: 'lid', press: true, reach: [7.8, 22.6, 8.6], disc: [0, 8.8, 0.7, 4.0], lid: { frames: 28, box: [[-6.4, 7.8, -7.6], [6.4, 22.6, 7.6]] } },
    decals: [
        sheet(100, 34, piece('Nintendo_GameCube_Official_Logo.svg', [0.245, 0, 0.755, 1], 0, 0, 100, 34, '#d9d8de')),
        badge(),
        sheet(60, 16, text(30, 12, 11, 'POWER', { fill: '#fff' }), 400),
        sheet(60, 16, text(30, 12, 11, 'RESET', { fill: '#fff' }), 400),
        sheet(60, 16, text(30, 12, 11, 'OPEN', { fill: '#fff' }), 400)
    ],
    glsl: `
// Where a point would be if the lid were shut: it's hinged along the back.
vec3 shut(vec3 p) { vec3 h = p - vec3(0, 10.5, -4.8); h.yz = rot(1.2 * uLid) * h.yz; return h + vec3(0, 10.5, -4.8); }
float door(vec2 a) { return smin(length(a - vec2(0, 0.7)) - 5.35, box2(a - vec2(0, 5.2), vec2(2.1, 1.5), 0.5), 0.8); }
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    float ax = abs(p.x);
    vec3 c = p - vec3(0, 5.75, 0);
    float d = box(c, vec3(7.5, 5.25, 8.0), 0.34);
    // The base, a separate moulding.
    d = seam(d, p.y - 2.35, 0.045);
    vec2 q = vec2(p.x, p.z - 0.7);
    float round_ = length(q);
    // The lid: a round door with a tongue to the front, and a dish round its badge.
    if (p.y > 6.5) {
        d = cut(d, max(door(p.xz), 9.1 - p.y), 0.05);
        // Under it: a dish for the disc, the spindle and the laser.
        d = cut(d, max(round_ - 4.55, 8.15 - p.y), 0.08);
        d = cut(d, max(box2(rot(0.7) * q - vec2(0, 2.3), vec2(0.8, 1.5), 0.2), 7.5 - p.y), 0.05);
        add(r, cyl(q, p.y - 8.42, 1.25, 0.25, 0.06), 8.0);
        float third = atan(q.y, q.x); third = (fract(third / 2.0944) - 0.5) * 2.0944;
        add(r, min(cyl(q, p.y - 8.7, 0.73, 0.38, 0.16), length(vec3(round_ * cos(third) - 0.68, round_ * sin(third), p.y - 8.92)) - 0.12), 9.0);
        vec3 eye = vec3(rot(0.7) * q - vec2(0, 2.2), p.y - 7.85);
        add(r, box(eye, vec3(0.68, 0.55, 0.22), 0.08), 8.0);
        add(r, cyl(eye.xy, eye.z - 0.25, 0.28, 0.08, 0.05), 10.0);
        // The three buttons, each in its own ring: power at the back, then reset and open.
        for (int i = 0; i < 3; i++) {
            vec2 at = i == 0 ? vec2(-5.75, 6.1) : i == 1 ? vec2(5.75, 6.1) : vec2(-5.75, -5.7);
            float b = length(p.xz - at);
            d = cut(d, max(b - 1.0, 10.72 - p.y), 0.04);
            add(r, cyl(p.xz - at, p.y - 10.7 + (i == 2 ? 0.3 * uPower : i == 1 ? 0.3 * uPress : 0.0), 0.94, 0.42, 0.14), i == 2 ? 4.0 : 5.0);
        }
    }
    {
        vec3 l = shut(p); float rl = length(l.xz - vec2(0, 0.7));
        float lid = smax(door(l.xz) + 0.05, abs(l.y - 10.1) - 0.9, 0.1);
        lid = min(lid, smax(rl - 5.2, abs(l.y - 10.5) - 0.59, 0.14));
        lid = cut(lid, max(rl - 3.42, 10.98 - l.y), 0.05);
        lid = cut(lid, length(vec3(l.x, l.y - 11.9, l.z - 6.15) * vec3(0.55, 1.0, 1.0)) - 1.05, 0.14);
        // Hollow beneath, with what holds the disc down.
        lid = cut(lid, max(rl - 4.75, l.y - 10.35), 0.08);
        add(r, lid * 0.9, 7.0);
        add(r, cyl(l.xz - vec2(0, 0.7), l.y - 10.9, 3.38, 0.16, 0.06), 3.0);
        add(r, cyl(l.xz - vec2(0, 0.7), l.y - 10.28, 1.2, 0.16, 0.06) * 0.95, 8.0);
    }
    // The face: a pale panel with four sockets over two card doors.
    vec2 f = vec2(p.x, p.y - 6.05);
    float plate = box4(f, vec2(6.1, 2.75), vec4(0.9, 0.35, 0.9, 0.35));
    d = cut(d, max(plate - 0.05, 7.86 - p.z), 0.04);
    float bow = 8.22 - 0.0042 * p.x * p.x;
    float pl = smax(plate, abs(p.z - bow + 0.35) - 0.35, 0.22);
    if (p.z > 6.5) {
        float sx = clamp(floor(p.x / 2.85 + 1.0) - 0.5, -1.5, 1.5) * 2.85;
        vec2 s = vec2(p.x - sx, f.y - 1.05);
        float hole = length(s) - 0.86;
        pl = min(pl, smax(abs(hole - 0.04) - 0.10, abs(p.z - bow) - 0.1, 0.06));
        pl = cut(pl, max(hole, 7.0 - p.z), 0.06);
        d = cut(d, max(hole, 6.9 - p.z), 0.03);
        add(r, cyl(s, p.z - 7.35, 0.5, 0.45, 0.06), 6.0);
        vec2 k = vec2(ax - 2.95, f.y + 1.45);
        pl = seam(pl, max(box2(k, vec2(2.35, 0.62), 0.12), 7.6 - p.z), 0.045);
        pl = cut(pl, max(box2(k - vec2(0, 0.24), vec2(1.7, 0.13), 0.1), bow - 0.22 - p.z), 0.04);
    }
    add(r, pl, 2.0);
    // Grilles down the sides.
    if (ax > 6.8) { vec2 g = vec2(p.y - 6.4, p.z + 0.4), k = clamp(floor(g / 0.62 + 0.5), vec2(-4.0, -5.0), vec2(4.0, 5.0));
        d = cut(d, max(box2(g - k * 0.62, vec2(0.23), 0.04), 7.1 - ax), 0.03); }
    add(r, d, 1.0);
    // The handle.
    vec3 h = p - vec3(0, 10.1, -8.2);
    float arc = abs(box2(h.xz + vec2(0, 0.1), vec2(5.6, 2.1), 1.9)) - 0.32;
    add(r, ext(arc, h.y, 0.75, 0.2), 6.0);
    add(r, box(vec3(ax - 6.1, p.y - 0.3, abs(p.z) - 6.4), vec3(0.6, 0.3, 0.6), 0.1), 6.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    n += (vec3(noise(p * 24.0), noise(p * 24.0 + 7.0), noise(p * 24.0 + 13.0)) - 0.5) * 0.03;
    m.rough = 0.36; vec2 t = vec2(p.x, -p.z);
    if (id > 6.5 && id < 7.5) m.col = hex(0x574a9c);
    else if (id < 1.5) { m.col = hex(0x574a9c); if (p.z > 6.0 && p.z < 7.8 && abs(p.y - 7.1) < 0.95 && abs(p.x) < 5.4) { m.col = hex(0x141318); m.rough = 0.5; }
        if (n.y > 0.6) { vec2 c = vec2(4.9, 7.0), z = vec2(3.3, 0.86); float e = 0.03;
            float a = decal(D1, t, c, z).a, b = decal(D1, t + vec2(e, 0), c, z).a, g = decal(D1, t + vec2(0, e), c, z).a;
            n += vec3(a - b, 0.0, g - a) * 0.5; m.col *= 1.0 - 0.18 * a;
            float w = max(max(decal(D2, t, vec2(-5.75, 7.0), vec2(1.6, 0.43)).a, decal(D3, t, vec2(-5.75, -4.75), vec2(1.6, 0.43)).a), decal(D4, t, vec2(5.75, -4.75), vec2(1.6, 0.43)).a); m.col *= 1.0 - 0.45 * w;
            // The light: a sliver along the lid's front edge.
            if (p.y > 10.0 && p.z > 6.72 && length(vec2(p.x, p.z - 4.35)) < 2.86) { m.col = mix(hex(0x7a5f6a), hex(0x7a2a04), uPower); m.rough = 0.2; m.emit = vec3(0.95, 0.24, 0.0) * uPower; } } }
    else if (id < 2.5) { m.col = hex(0xbdbcc6); m.rough = 0.32; m.f0 = 0.07; }
    else if (id < 3.5) { m.col = hex(0x111014); m.rough = 0.2; vec3 l = shut(p); ink(m, decal(D0, vec2(l.x, -l.z), vec2(0, -0.7), vec2(4.6, 1.56))); }
    else if (id < 4.5) { m.col = hex(0xd4d3da); m.rough = 0.3; }
    else if (id < 5.5) { m.col = hex(0x5d50a4); m.rough = 0.28; }
    else if (id < 8.5) { m.col = hex(0x1c1b20); m.rough = 0.42; }
    else if (id < 9.5) { m.col = hex(0xc9c8c6); m.rough = 0.25; }
    else { m.col = hex(0x1b2c55); m.rough = 0.06; m.f0 = 0.1; }
}
`
}
