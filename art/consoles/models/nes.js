import { sheet, text, piece } from '../art.js'

// 25.6 by 20.3 by 8.9 cm. The flap's up when uLid is 1, for a game to go in.
export default {
    min: [-13.1, 0, -10.6], max: [13.1, 14.2, 10.8], el: 20, fov: 15,
    show: { kind: 'cart', way: 'nes', game: 'nes', turn: { axis: [0, 1, 1], by: 180 }, from: [-2.8, 7.0, 21.5], slot: [-2.8, 7.0, 2.4], seat: [-2.8, 6.0, 2.4], late: 1, plane: [0, 1, 0, 7.9], frontLid: 1,
        lid: { frames: 24, box: [[-10.9, 4.0, 5.2], [5.3, 14.2, 10.8]], mask: [0, 0, 1, 9.2] } },
    spots: { mouthTop: [-2.8, 8.15, 9.6], mouthBottom: [-2.8, 4.75, 9.6], mouthLeft: [-9.2, 6.4, 9.6], mouthRight: [3.6, 6.4, 9.6] },
    decals: [
        sheet(200, 50, piece('NES_logo.svg', [0.15, 0.13, 0.70, 0.33], 0, 2, 114, 25, '#c5262b', 'dark', 'xMinYMid meet') +
            piece('NES_logo.svg', [0, 0.61, 1, 0.2], 2, 33, 122, 12, '#c5262b', 'dark', 'none') + piece('NES_logo.svg', [0.262, 0.825, 0.485, 0.175], 130, 33, 60, 11, '#c5262b', 'dark', 'none')),
        sheet(60, 16, text(30, 12, 11, 'POWER', { fill: '#b3292c', spacing: 1 }), 400),
        sheet(60, 16, text(30, 12, 11, 'RESET', { fill: '#b3292c', spacing: 1 }), 400),
        sheet(60, 16, text(9, 12, 11, '1', { fill: '#c5262b' }) + text(51, 12, 11, '2', { fill: '#c5262b' }), 400)
    ],
    glsl: `
float lid(vec3 p) {
    // The flap: the front of the case and a little of its top, hinged at the back.
    p.yz -= vec2(8.55, 6.4); p.yz = rot(1.42 * uLid) * p.yz; p.yz += vec2(8.55, 6.4);
    float d = box(p - vec3(-2.8, 6.55, 8.35), vec3(7.75, 2.32, 1.75), 0.2);
    d = cut(d, box(p - vec3(-2.8, 5.9, 7.9), vec3(7.5, 2.65, 1.95), 0.1), 0.05);
    d = cut(d, box(p - vec3(-2.8, 4.2, 10.2), vec3(2.6, 0.14, 0.4), 0.1), 0.05);
    return d;
}
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    // Upper half.
    float up = box(p - vec3(0, 6.5, 0), vec3(12.75, 2.42, 10.15), 0.24);
    float band = abs(p.x - 7.25) - 1.95;
    float trough = max(band, max(p.z - 7.0, -6.6 - p.z));
    up = cut(up, max(trough, 8.55 - p.y), 0.05);
    up = cut(up, max(band, 8.78 - p.y), 0.04);
    up = cut(up, max(band, 9.98 - p.z), 0.04);
    float room = box(p - vec3(-2.8, 6.55, 8.4), vec3(7.82, 2.4, 1.86), 0.16);
    up = cut(up, room, 0.05);
    float hold = box(p - vec3(-2.8, 6.45, 3.75), vec3(6.5, 1.72, 8.25), 0.12);
    up = cut(up, hold, 0.08);
    add(r, up, 1.0);
    add(r, lid(p) * 0.9, 2.0);
    // The spring tray that takes the game down.
    add(r, box(p - vec3(-2.8, 5.0, 2.6), vec3(6.1, 0.12, 6.4), 0.06), 6.0);
    add(r, box(p - vec3(-2.8, 6.45, -4.4), vec3(6.6, 1.8, 0.3), 0.05), 5.0);
    // Slats across the trough.
    float k = clamp(floor(p.z / 0.68 + 0.5), -9.0, 9.0);
    add(r, box(p - vec3(7.25, 8.6, k * 0.68 + 0.2), vec3(1.9, 0.24, 0.21), 0.07), 1.0);
    // Lower half, leaning in towards the floor.
    float in_ = (4.05 - p.y) * 0.27;
    float low = max(max(abs(p.x) - 12.6 + in_, abs(p.z) - 10.0 + in_) * 0.965, abs(p.y - 2.2) - 1.82);
    low = smax(smax(abs(p.x) - 12.6 + in_, abs(p.z) - 10.0 + in_, 0.3) * 0.965, abs(p.y - 2.2) - 1.82, 0.16);
    float front = p.z - 10.0 + in_;
    // Power and reset, sat in one surround.
    vec2 b = vec2(p.x + 8.4, p.y - 2.65);
    low = cut(low, max(box2(b, vec2(2.1, 0.62), 0.08), -front - 0.10), 0.03);
    low = cut(low, max(box2(p.xy - vec2(-11.15, 2.75), vec2(0.2, 0.2), 0.04), -front - 0.12), 0.02);
    // The black panel with the ports.
    float panel = box2(p.xy - vec2(7.25, 2.35), vec2(1.95, 1.72), 0.05);
    low = cut(low, max(panel, -front - 0.75), 0.04);
    add(r, low, 3.0);
    add(r, max(box2(vec2(abs(b.x) - 1.03, b.y), vec2(0.92, 0.5), 0.08), abs(front - 0.05 + (b.x < 0.0 ? 0.22 * uPower : 0.0)) - 0.24) * 0.9, 4.0);
    if (p.x > 4.0) {
        float face = max(panel + 0.05, abs(front + 0.38) - 0.34);
        for (int i = 0; i < 2; i++) {
            vec2 q = p.xy - vec2(6.35 + 1.8 * float(i), 2.2);
            // Seven pins, one corner cut away.
            float hole = max(box2(q, vec2(0.56, 0.94), 0.08), (q.x + q.y) * 0.707 - 0.86);
            face = cut(face, max(hole, -front - 0.6), 0.03);
            vec2 c = vec2(abs(q.x) - 0.24, abs(q.y) < 0.28 ? abs(q.y) : abs(q.y) - 0.56);
            add(r, max(length(c) - 0.15, abs(front + 0.45) - 0.3), 7.0);
        }
        add(r, face * 0.95, 5.0);
        // The band over the front and the ends of the top.
        add(r, box(p - vec3(7.25, 6.5, 8.55), vec3(1.93, 2.31, 1.5), 0.12), 5.0);
        add(r, box(p - vec3(7.25, 6.5, -8.3), vec3(1.93, 2.31, 1.65), 0.12), 5.0);
    }
    add(r, box(p - vec3(0, 0.25, 0), vec3(10.8, 0.25, 8.4), 0.1), 5.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    n += (vec3(noise(p * 24.0), noise(p * 24.0 + 7.0), noise(p * 24.0 + 13.0)) - 0.5) * 0.04;
    m.rough = 0.46;
    if (id < 1.5) m.col = hex(0xcfcdc8);
    else if (id < 2.5) {
        m.col = hex(0xcfcdc8);
        vec3 q = p; q.yz -= vec2(8.55, 6.4); q.yz = rot(1.42 * uLid) * q.yz; q.yz += vec2(8.55, 6.4);
        if (q.z > 9.9) ink(m, decal(D0, q.xy, vec2(-6.35, 5.35), vec2(7.6, 1.9)));
    } else if (id < 3.5) { m.col = hex(0x7d7b7a); if (length(p.xy - vec2(-11.15, 2.75)) < 0.26) { m.col = hex(0x5a1010); m.emit = vec3(1.6, 0.10, 0.06) * smoothstep(0.24, 0.05, length(p.xy - vec2(-11.15, 2.75))) * uPower; } }
    else if (id < 4.5) { m.col = hex(0x8b8988); m.rough = 0.38; ink(m, decal(D1, p.xy, vec2(-9.43, 2.5), vec2(1.6, 0.44))); ink(m, decal(D2, p.xy, vec2(-7.37, 2.5), vec2(1.6, 0.44))); }
    else if (id < 5.5) { m.col = hex(0x232225); m.rough = 0.4; if (p.y < 4.2) ink(m, decal(D3, p.xy, vec2(7.25, 3.6), vec2(2.6, 0.55))); }
    else if (id > 6.5) m.col = hex(0x4a494e);
    else { m.col = hex(0x9a9aa0); m.metal = 1.0; m.rough = 0.4; }
}
`
}
