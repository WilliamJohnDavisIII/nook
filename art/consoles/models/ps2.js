import { sheet, text, logo, piece } from '../art.js'

// 7.8 by 30.1 by 18.2 cm, on end in its blue stand.
export default {
    min: [-6.4, 0, -9.6], max: [6.4, 31.6, 9.6], el: -0.6, yaw: -34, fov: 9, long: 'height', exposure: 1.9,
    show: { kind: 'lid', way: 'tray', reach: [6.4, 31.6, 24.2], disc: [-2.32, 20.05, 1.9, 6.0], discU: [0, 0, 1], discV: [0, 1, 0], discFrom: [-7.5, 0.6, 1.0], ride: [0, 0, 14.2],
        lid: { frames: 48, ease: 1, box: [[-4.1, 12.5, 7.6], [0.2, 27.6, 24.0]] } },
    decals: [
        sheet(100, 52, '<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3f63c4"/><stop offset="1" stop-color="#2fb4d8"/></linearGradient></defs>' +
            '<g fill="none" stroke="url(#g)" stroke-width="2.4"><path d="M1 20V12H29V2H1M37 20H51V2H68M99 20H72V11H99V2H72"/></g>' + text(50, 40, 11, 'PlayStation 2', { fill: '#59607a', weight: 400 })),
        sheet(100, 18, logo('Sony_logo.svg', 0, 0, 100, 18, '#dcdce2')),
        sheet(67, 51, logo('Playstation_logo_colour.svg', 0, 0, 67, 51), 700)
    ],
    glsl: `
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    // Two slabs: the wide one, and a narrower one set back from the front.
    float y = p.y - 15.95;
    float a = box(vec3(p.x + 1.05, y, p.z), vec3(2.85, 15.05, 9.1), 0.1);
    float b = box(vec3(p.x - 2.6, y + 0.35, p.z + 1.0), vec3(1.3, 14.7, 8.1), 0.1);
    // Deep ribs up the front, over the top and down the back.
    float gx = p.x + 1.05, k = clamp(floor(gx / 0.95 + 0.5), -2.0, 2.0);
    float rib = max(abs(gx - k * 0.95) - 0.17, -max(p.z - 8.35, y - 14.35));
    float plain = box2(vec2(gx - k * 0.95, 0.0), vec2(0.17), 0.0);
    a = smax(a, -max(abs(gx - k * 0.95) - 0.17, -max(p.z - 8.3, y - 14.3)), 0.07);
    a = seam(a, p.y - 11.6, 0.03);
    // The tray: two of the slats, and all that's behind them.
    a = cut(a, box(p - vec3(-2.0, 20.05, 2.6), vec3(0.94, 7.14, 8.0), 0.03), 0.02);
    add(r, a, 1.0);
    vec3 t = p - vec3(0, 0, 14.2 * uLid);
    float tray = box(t - vec3(-2.0, 20.05, 8.72), vec3(0.91, 7.1, 0.38), 0.05);
    tray = smax(tray, -max(abs(t.x + 2.0) - 0.17, 8.3 - t.z), 0.05);
    vec2 w = t.zy - vec2(1.9, 20.05); float rw = length(w);
    float plate = box(t - vec3(-2.0, 20.05, 1.7), vec3(0.6, 6.8, 6.9), 0.1);
    plate = cut(plate, max(rw - 6.18, t.x + 2.14), 0.05);
    plate = cut(plate, max(rw - 4.12, t.x + 2.06), 0.04);
    plate = cut(plate, max(rw - 1.7, -5.0 - t.x), 0.05);
    plate = cut(plate, box2(w + vec2(3.2, 0.0), vec2(3.3, 1.5), 0.3), 0.05);
    // Little hooks that hold it in while it's on end.
    float hook = length(vec3(abs(w) - vec2(4.52, 4.0), t.x + 2.6)) - 0.26;
    add(r, min(tray, min(plate, hook)) * 0.95, 8.0);
    // Vents and sockets on the set back part.
    if (p.x > 1.0) {
        vec2 v = vec2(p.x - 2.62, y - 4.6); float kv = clamp(floor(v.y / 0.55 + 0.5), -15.0, 15.0);
        b = cut(b, max(box2(vec2(v.x, v.y - kv * 0.55), vec2(0.85, 0.15), 0.05), 6.7 - p.z), 0.03);
        for (int i = 0; i < 2; i++) b = cut(b, max(box2(vec2(p.x - 2.62, y + 8.6 + 1.9 * float(i)), vec2(0.28, 0.68), 0.05), 6.2 - p.z), 0.03);
    }
    add(r, b, 2.0);
    // Standby and eject, at the head of the ribs.
    add(r, box(vec3(p.x + 2.48, y - 12.35, p.z - 8.88), vec3(0.42, 0.62, 0.3), 0.06), 3.0);
    add(r, box(vec3(p.x - 0.38, y - 12.35, p.z - 8.88), vec3(0.42, 0.62, 0.3), 0.06), 4.0);
    // The drawer front.
    add(r, box(vec3(p.x + 1.05, y - 13.95, p.z - 8.85), vec3(2.8, 0.62, 0.28), 0.05), 5.0);
    add(r, box(vec3(p.x + 0.55, y - 6.0, p.z - 8.8), vec3(0.62, 0.62, 0.32), 0.05), 6.0);
    // Ports low down: a card slot and a socket, twice.
    if (p.y < 11.0 && p.z > 6.0) for (int i = 0; i < 2; i++) {
        float py = p.y - 8.7 + 4.3 * float(i);
        float plate = box(vec3(p.x + 0.12, py, p.z - 8.8), vec3(1.35, 1.95, 0.3), 0.06);
        plate = cut(plate, max(box2(vec2(p.x + 0.72, py), vec2(0.2, 1.35), 0.05), 8.6 - p.z), 0.03);
        plate = cut(plate, max(box4(vec2(p.x - 0.5, py), vec2(0.4, 1.6), vec4(0.3, 0.3, 0.06, 0.06)), 8.7 - p.z), 0.03);
        add(r, plate, 5.0);
    }
    // The stand: a sloping foot either side.
    float ax = abs(p.x - 0.1);
    float foot = smax(smax((ax - 6.1 + p.y * 0.62) * 0.85, abs(p.z) - 8.2, 0.08), max(p.y - 3.9, -p.y + 0.02), 0.08);
    foot = cut(foot, ax - 4.0, 0.05);
    add(r, foot, 7.0);
    add(r, box(p - vec3(0, 0.45, 0), vec3(4.4, 0.43, 8.1), 0.1), 7.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    m.rough = 0.36; m.col = hex(0x232327); m.f0 = 0.05;
    if (id < 5.5) n += (vec3(noise(p * 26.0), noise(p * 26.0 + 7.0), noise(p * 26.0 + 13.0)) - 0.5) * 0.05;
    if (id < 1.5) { if (n.x < -0.7) ink(m, decal(D0, vec2(p.z, p.y), vec2(-0.4, 17.4), vec2(10.4, 5.4))); }
    else if (id < 2.5) { m.col = hex(0x1e1e22); if (n.z > 0.5 && p.y < 9.4 && p.y > 3.6) { m.col = hex(0x1d4f9c); m.rough = 0.3; } }
    else if (id < 3.5) { m.col = hex(0x26262b); if (n.z > 0.7) { float l = length(p.xy - vec2(-2.48, 28.3)); m.emit = mix(vec3(1.5, 0.08, 0.04), vec3(0.05, 1.3, 0.45), uPower) * smoothstep(0.17, 0.12, l); } }
    else if (id < 4.5) { m.col = hex(0x26262b); if (n.z > 0.7) { float l = length(p.xy - vec2(0.38, 28.3)); m.emit = vec3(0.08, 0.35, 1.5) * smoothstep(0.17, 0.12, l) * uPower; } }
    else if (id < 5.5) { m.col = hex(0x1d1d21); if (n.z > 0.7 && p.y > 20.0) ink(m, decal(D1, p.xy, vec2(-1.05, 29.9), vec2(3.6, 0.65))); }
    else if (id < 6.5) { m.col = hex(0x141417); m.rough = 0.2; if (n.z > 0.7) ink(m, decal(D2, p.xy, vec2(-0.55, 21.95), vec2(1.1, 0.84))); }
    else if (id > 7.5) m.col = hex(0x26262a);
    else { m.col = mix(hex(0x0f86cc), hex(0x1c2f86), smoothstep(0.2, 3.7, p.y)); m.rough = 0.24; }
}
`
}
