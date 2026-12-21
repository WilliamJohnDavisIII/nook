import { sheet, text, logo, piece } from '../art.js'

// 27 by 18.8 by 6 cm.
export default {
    min: [-13.8, 0, -9.7], max: [13.8, 6.6, 9.9], el: 24, fov: 15,
    spots: { lid: [0, 6.0, -0.6], lidLeft: [-7.3, 6.0, -0.6], lidRight: [7.3, 6.0, -0.6], lidFront: [0, 6.0, 6.7], lidBack: [0, 6.0, -7.9] },
    decals: [
        sheet(100, 18, logo('Sony_logo.svg', 0, 0, 100, 18, '#3a393b')),
        sheet(100, 84, logo('Playstation_logo_colour.svg', 18, 0, 64, 52) + text(50, 72, 18.5, 'PlayStation', { fill: '#2e2d30', weight: 400 })),
        sheet(60, 16, text(30, 12, 11, 'POWER', { fill: '#2aa58c' }), 500),
        sheet(60, 16, text(30, 12, 11, 'OPEN', { fill: '#4b74b8' }), 500),
        sheet(60, 16, text(30, 12, 11, 'RESET', { fill: '#4a494c' }), 500),
        sheet(40, 40, text(20, 33, 34, '1', { fill: '#3a393b', weight: 400 }), 200),
        sheet(40, 40, text(20, 33, 34, '2', { fill: '#3a393b', weight: 400 }), 200),
        sheet(100, 12, text(50, 10, 10, 'MEMORY CARD', { fill: '#55545a', weight: 400, spacing: 1 }), 500)
    ],
    glsl: `
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    float ax = abs(p.x), sx = p.x > 0.0 ? 1.0 : -1.0;
    float taper = 0.05 * max(p.y - 2.2, 0.0) + 0.08 * max(2.2 - p.y, 0.0);
    float d = smax(box2(p.xz, vec2(13.5, 9.4), 0.35) + taper, abs(p.y - 2.95) - 2.45, 0.28);
    d = seam(d, p.y - 2.0, 0.04);
    // The middle stands a little proud of the wings.
    float mid = smax(box2(p.xz - vec2(0, 0.1), vec2(7.9, 9.42), 0.2) + taper * 0.6, abs(p.y - 3.05) - 2.5, 0.2);
    d = min(cut(d, abs(ax - 7.98) - 0.05 + 0.0, 0.05), mid);
    vec2 q = p.xz + vec2(0, 0.6); float ro = length(q);
    if (p.y > 3.0) {
        // The lid, domed a touch, in a round well.
        d = cut(d, max(ro - 7.45, 5.2 - p.y), 0.08);
        float dome = p.y - (5.98 - 0.0055 * ro * ro);
        float lid = smax(ro - 7.3, max(dome, 4.9 - p.y), 0.3);
        lid = seam(lid, abs(ro - 6.75) - 0.0, 0.02);
        add(r, lid * 0.95, 2.0);
        vec2 a = p.xz - vec2(sx * 10.75, 5.9);
        d = cut(d, max(length(a) - 1.78, 4.9 - p.y), 0.06);
        add(r, cyl(a, p.y - 5.12, 1.69, 0.42, 0.18), 3.0);
        vec2 b = p.xz - vec2(-10.75, 2.6);
        d = cut(d, max(length(b) - 0.82, 4.9 - p.y), 0.05);
        add(r, cyl(b, p.y - 5.12, 0.75, 0.4, 0.14), 3.0);
        // The little green light.
        d = cut(d, max(box2(p.xz - vec2(-10.75, 8.2), vec2(0.42, 0.1), 0.08), 5.3 - p.y), 0.02);
    }
    // A card slot over each controller port.
    if (p.z > 7.0) {
        vec2 f = vec2(ax - 4.0, p.y - 2.6);
        float bay = box2(f, vec2(2.95, 1.42), 0.12);
        d = cut(d, max(bay, 9.02 - p.z), 0.06);
        float slot = box2(f - vec2(0, 0.68), vec2(2.05, 0.34), 0.06), port = box4(f + vec2(0, 0.62), vec2(2.4, 0.56), vec4(0.2, 0.42, 0.2, 0.42));
        float in_ = max(slot, 7.6 - p.z);
        d = cut(d, in_, 0.05);
        d = cut(d, max(port, 8.0 - p.z), 0.05);
        add(r, box(vec3(f + vec2(0.0, -0.80), p.z - 8.65), vec3(2.0, 0.17, 0.25), 0.05), 4.0);
        float block = ext(box4(f + vec2(0, 0.62), vec2(2.1, 0.33), vec4(0.08, 0.3, 0.08, 0.3)), p.z - 8.2, 0.55, 0.05);
        float cell = clamp(floor(f.x / 1.38 + 0.5), -1.0, 1.0) * 1.38, u = f.x - cell; float k = clamp(floor(u / 0.42 + 0.5), -1.0, 1.0) * 0.42;
        block = cut(block, max(length(vec2(u - k, f.y + 0.62)) - 0.13, 8.3 - p.z), 0.02);
        add(r, block, 5.0);
    }
    // Ribs down both sides.
    if (ax > 12.4) { float k = clamp(floor(p.z / 0.62 + 0.5), -13.0, 9.0); d = cut(d, max(max(abs(p.z - k * 0.62) - 0.13, abs(p.y - 3.6) - 1.25), 13.08 - ax), 0.06); }
    add(r, d, 1.0);
    add(r, box(vec3(ax - 11.0, p.y - 0.3, abs(p.z) - 7.6), vec3(1.2, 0.3, 0.8), 0.12), 6.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    n += (vec3(noise(p * 24.0), noise(p * 24.0 + 7.0), noise(p * 24.0 + 13.0)) - 0.5) * 0.04;
    m.rough = 0.44; vec2 t = vec2(p.x, -p.z);
    if (id < 1.5) { m.col = hex(0xb9b7b4);
        if (n.z > 0.6 && p.y > 4.0) { ink(m, decal(D5, p.xy, vec2(-4.0, 4.55), vec2(0.62))); ink(m, decal(D6, p.xy, vec2(4.0, 4.55), vec2(0.62))); }
        if (n.z > 0.6 && p.z < 9.2) ink(m, decal(D7, vec2(abs(p.x), p.y), vec2(4.0, 2.69), vec2(2.4, 0.29)) * vec4(1, 1, 1, p.x > 0.0 ? 1.0 : 0.0));
        if (p.y > 5.25 && box2(p.xz - vec2(-10.75, 8.2), vec2(0.40, 0.09), 0.08) < 0.0) { m.col = hex(0x1f6b3a); m.emit = vec3(0.10, 1.5, 0.32); } }
    else if (id < 2.5) { m.col = hex(0xbbb9b6); ink(m, decal(D0, t, vec2(0, 5.9), vec2(3.4, 0.61))); ink(m, decal(D1, t, vec2(0, -4.15), vec2(3.5, 2.94))); }
    else if (id < 3.5) { m.col = hex(0xb3b1ae); m.rough = 0.36; ink(m, decal(D2, t, vec2(-10.75, -5.9), vec2(2.3, 0.61))); ink(m, decal(D3, t, vec2(10.75, -5.9), vec2(2.3, 0.61))); ink(m, decal(D4, t, vec2(-10.75, -2.6), vec2(1.15, 0.31))); }
    else if (id < 4.5) m.col = hex(0x4c4b50);
    else if (id < 5.5) m.col = hex(0x6b696c);
    else { m.col = hex(0x2a292c); m.rough = 0.6; }
}
`
}
