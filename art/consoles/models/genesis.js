import { sheet, text, logo } from '../art.js'

// The first one, 28 by 21.2 by 5.7 cm: a black slab with a big round deck set to
// the right, the cartridge standing in it when V is 1.
export default {
    min: [-14.3, 0, -10.9], max: [14.3, 13.2, 11.0], el: 27, fov: 15,
    variants: { '': 1 },
    spots: { slot: [2.6, 5.75, -3.1], slotLeft: [-2.9, 5.75, -3.1], slotRight: [8.1, 5.75, -3.1], lip: [2.6, 5.75, -2.2] },
    show: { kind: 'cart', game: 'genesis', seat: [2.6, 8.55, -3.1], from: [2.6, 18.4, -3.1], face: -2.33, casts: true },
    decals: [
        sheet(176, 42, logo('Genesis_logo.svg', 0, 0, 176, 42)),
        sheet(120, 30, text(60, 24, 25, '16-BIT', { fill: '#eceef0', spacing: 2, more: 'stroke="#eceef0" stroke-width="0.8"' })),
        sheet(120, 20, text(30, 14, 11, 'POWER', { fill: '#1b0605', weight: 700, spacing: 0.5 }) + '<path d="M66 10H78" stroke="#1b0605" stroke-width="1.6"/>' + text(94, 14, 11, 'ON', { fill: '#1b0605', weight: 700 })),
        // Round the back of the ring.
        sheet(400, 400, [...'HIGH DEFINITION GRAPHICS'].map((l, i, all) => `<g transform="rotate(${(i - (all.length - 1) / 2) * 5.1} 200 200)">${text(200, 43, 15.5, l, { fill: '#c9cbd0' })}</g>`).join(''), 1800),
        // The panel on the left: volume, power, reset.
        sheet(80, 70, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10].map(i => `<path d="M${i % 5 ? 13.6 : 12} ${40 - i * 3.2}H16" stroke="#e6e7ea" stroke-width="0.6"/>`).join('')
            + text(9, 42, 5, '0', { weight: 400 }) + text(9, 26, 5, '5', { weight: 400 }) + text(8, 10, 5, '10', { weight: 400 })
            + '<path d="M17.5 57.5v-2.2a4 4 0 0 1 8 0v2.2" fill="none" stroke="#fff" stroke-width="1"/><path d="M16.6 56h2.2v3.6h-2.2zM24.2 56h2.2v3.6h-2.2z" fill="#fff"/>'
            + text(21.5, 66.5, 5, 'VOLUME', { weight: 400 }) + text(42, 27.5, 5, 'ON', { weight: 400 }) + text(68, 27.5, 5, 'OFF', { weight: 400 }) + text(56, 64.5, 5, 'RESET', { weight: 400 })),
        sheet(120, 14, text(4, 11, 10, 'PHONES', { fill: '#7d7e84', anchor: 'start', weight: 400 }), 500),
        sheet(200, 14, text(2, 11, 8, 'CONTROL 1', { fill: '#7d7e84', anchor: 'start', weight: 400 }) + text(198, 11, 8, 'CONTROL 2', { fill: '#7d7e84', anchor: 'end', weight: 400 }), 700),
        // A game of our own.
        sheet(100, 52, '<defs><linearGradient id="s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1b2a6b"/><stop offset="0.6" stop-color="#e0567a"/><stop offset="1" stop-color="#ffc36b"/></linearGradient></defs><rect width="100" height="52" fill="url(#s)"/><circle cx="66" cy="27" r="11" fill="#ffe9a8"/><path d="M0 40 18 22 30 34 44 18 62 40 76 28 100 42V52H0Z" fill="#241a4d"/><path d="M0 52V45L22 38 50 46 78 40 100 47V52Z" fill="#120d2c"/>', 900)
    ],
    glsl: `
const vec2 C = vec2(2.6, -0.5);
// The top, back to front: flat, then falling away over the front edge.
float deck(float z) { return 4.35 - 0.95 * smoothstep(5.2, 7.4, z) - 0.018 * max(z - 7.4, 0.0) * max(z - 7.4, 0.0); }
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    float w = 13.95 - 0.22 * max(2.3 - p.y, 0.0) - 0.62 * max(p.y - 2.7, 0.0), f = 10.55 - 0.2 * max(2.3 - p.y, 0.0) - 0.16 * max(p.y - 2.7, 0.0);
    vec2 a = abs(p.xz);
    float plan = max(max(a.x - w, a.y - f), (a.x + a.y - w - f + 0.9) * 0.7071);
    vec2 q = p.xz - C; float ro = length(q);
    // The deck, with a skirt that carries the round part forward over the drop.
    float top = deck(p.z);
    float skirt = 4.35 - 1.6 * smoothstep(8.9, 10.9, ro);
    top = max(top, min(skirt, 4.35));
    float d = smax(plan, (p.y - top) * 0.55, 0.3);
    d = smax(d, 0.45 - p.y, 0.2);
    d = seam(d, p.y - 1.95, 0.035);
    // The round deck: a sloping rim, a step, and a shallow dome.
    float rim = 5.15 - 0.55 * smoothstep(7.75, 8.75, ro);
    float ring = smax(ro - 8.8, p.y - rim, 0.25);
    ring = smax(ring, 2.0 - p.y, 0.1);
    float dome = smax(ro - 6.95, p.y - (5.62 - 0.0065 * ro * ro), 0.16); dome = smax(dome, 4.4 - p.y, 0.1);
    float hump = 1e3;
    if (p.y > 3.0) {
        ring = seam(ring, ro - 7.05, 0.03);
        // The raised mouth of the slot, and the slot.
        vec2 s = q - vec2(0.0, -2.6);
        dome = cut(dome, max(box2(s, vec2(6.0, 1.05), 0.9), 5.05 - p.y), 0.16);
        float hole = max(box2(s, vec2(5.55, 0.86), 0.2), 2.4 - p.y);
        dome = cut(dome, hole, 0.05); ring = cut(ring, hole, 0.05); d = cut(d, hole, 0.05);
        // The glossy panel from the badge to the edge.
        float fan = max(abs(q.x) - 2.55 - 0.14 * (q.y - 1.0), 1.25 - q.y);
        dome = seam(dome, fan, 0.03); ring = seam(ring, max(fan, 7.0 - ro), 0.03);
        // Vents at the back left.
        vec2 v = p.xz - vec2(-10.35, -6.3);
        float bay = box2(v, vec2(2.75, 3.55), 0.15);
        d = cut(d, max(bay, 4.22 - p.y), 0.05);
        float k = clamp(floor(v.y / 0.58 + 0.5), -5.0, 5.0);
        if (bay < 0.4) d = cut(d, max(max(abs(v.y - k * 0.58) - 0.15, abs(v.x) - 2.55), 3.7 - p.y), 0.05);
        // The control panel, sunk a little.
        vec2 t = p.xz - vec2(-9.8, 2.35);
        float panel = box2(t, vec2(3.5, 3.05), 0.12);
        d = cut(d, max(panel, 4.2 - p.y), 0.05);
        float vol = box2(t - vec2(-1.7, -0.95), vec2(0.62, 1.65), 0.06), pow_ = box2(t - vec2(1.25, -1.45), vec2(1.25, 0.52), 0.06), res = box2(t - vec2(1.3, 1.35), vec2(1.05, 0.48), 0.06);
        d = cut(d, max(min(vol, min(pow_, res)), 3.45 - p.y), 0.04);
        vec3 h = vec3(t.x + 1.7, p.y - 4.15, t.y + 0.05);
        float knob = box(h, vec3(0.54, 0.62, 0.62), 0.12); knob = cut(knob, length((h - vec3(0, 1.05, 0.0)).yz) - 0.62, 0.08); add(r, knob, 3.0);
        vec3 o = vec3(t.x - mix(1.75, 0.75, uPower), p.y - 4.15, t.y + 1.45);
        float sw = box(o, vec3(0.62, 0.55, 0.45), 0.1); sw = cut(sw, length((o - vec3(0, 1.0, 0.0)).xy) - 0.58, 0.08); add(r, sw, 3.0);
        add(r, box(vec3(t.x - 1.3, p.y - 4.05, t.y - 1.35), vec3(0.97, 0.36, 0.4), 0.08) + 0.012 * sin(t.x * 20.0) * sin(t.y * 20.0), 4.0);
    }
    // The front: a headphone jack and two ports in a sunk bay.
    if (p.z > 8.0) {
        vec2 j = p.xy - vec2(-9.6, 1.35);
        d = cut(d, max(length(j) - 0.36, 9.5 - p.z), 0.03);
        float sock = max(abs(length(j) - 0.27) - 0.07, abs(p.z - 10.2) - 0.32); add(r, sock, 5.0);
        vec2 b = p.xy - vec2(5.2, 1.18);
        d = cut(d, max(box2(b, vec2(3.7, 0.72), 0.25), 10.1 - p.z), 0.05);
        vec2 c = vec2(abs(b.x) - 1.75, b.y);
        float hood = box4(c, vec2(1.0, 0.52) , vec4(0.2, 0.42, 0.2, 0.42));
        d = cut(d, max(hood, 9.2 - p.z), 0.04);
        float pin = 1e3; for (int i = 0; i < 5; i++) pin = min(pin, length(c - vec2(-0.56 + 0.28 * float(i), 0.16)) - 0.065);
        for (int i = 0; i < 4; i++) pin = min(pin, length(c - vec2(-0.42 + 0.28 * float(i), -0.14)) - 0.065);
        add(r, max(pin, abs(p.z - 9.4) - 0.5), 5.0);
        float shroud = max(abs(box4(c, vec2(0.86, 0.38), vec4(0.14, 0.32, 0.14, 0.32))) - 0.04, abs(p.z - 9.6) - 0.52); add(r, shroud, 7.0);
    }
    add(r, d, 1.0); add(r, ring * 0.9, 2.0); add(r, dome * 0.9, 6.0);
    add(r, box(vec3(a.x - 11.0, p.y - 0.3, a.y - 8.4), vec3(1.1, 0.3, 0.9), 0.12), 7.0);
    // The game: rounded shoulders, a lip along the top.
    if (V > 0.5 && p.y > 3.0) {
        vec3 g = p - vec3(C.x, 8.55, C.y - 2.6);
        float face = box4(g.xy, vec2(5.3, 4.2), vec4(1.25, 0.1, 1.25, 0.1));
        float cart = ext(face, g.z, 0.8, 0.22);
        cart = cut(cart, max(box2(g.xy - vec2(0.0, 0.55), vec2(4.72, 2.5), 0.2), 0.72 - g.z), 0.03);
        add(r, cart, 8.0);
    }
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    vec2 q = p.xz - C; float ro = length(q); vec2 u = vec2(q.x, -q.y);
    vec3 grain = (vec3(noise(p * 26.0), noise(p * 26.0 + 7.0), noise(p * 26.0 + 13.0)) - 0.5);
    m.col = hex(0x26262a); m.rough = 0.42;
    float fan = max(abs(q.x) - 2.55 - 0.14 * (q.y - 1.0), 1.25 - q.y);
    if (id < 1.5) {
        n += grain * 0.05;
        if (p.y > 3.6 && n.y > 0.5) ink(m, decal(D4, vec2(p.x, -p.z), vec2(-9.8, -2.35), vec2(6.9, 6.04)));
        if (n.z > 0.5) { ink(m, decal(D5, p.xy, vec2(-10.6, 1.4), vec2(2.4, 0.28)) * step(p.x, -10.05)); ink(m, decal(D6, p.xy, vec2(5.2, 1.2), vec2(14.8, 1.036)) * (abs(p.x - 5.2) > 3.75 ? 1.0 : 0.0)); }
    } else if (id < 2.5 || (id > 5.5 && id < 6.5)) {
        bool dome = id > 5.5;
        m.col = hex(dome ? 0x1e1e22 : 0x242428); m.rough = dome ? 0.27 : 0.34; n += grain * 0.012;
        if (n.y > 0.5) {
            if (fan < 0.0) {
                m.col = hex(0x0c0c0f); m.rough = 0.12;
                if (dome) ink(m, decal(D1, u, vec2(0.0, -3.3), vec2(3.9, 0.975)));
                else if (ro < 8.75) { m.col = hex(0xa3201c); m.rough = 0.22; ink(m, decal(D2, u, vec2(0.0, -7.75), vec2(4.8, 0.8)));
                    float l = length(u - vec2(0.0, -7.7)); if (l < 0.21) { m.col = hex(0x5a0b08); m.emit = vec3(2.4, 0.16, 0.08) * smoothstep(0.21, 0.05, l) * uPower; } }
            }
            if (dome) ink(m, decal(D0, u, vec2(0.0, 0.05), vec2(9.6, 2.29)));
            else ink(m, decal(D3, u, vec2(0.0), vec2(18.2)));
        }
    } else if (id < 3.5) { m.col = hex(0x1c1c1f); m.rough = 0.3; if (abs(p.x + mix(8.05, 9.05, uPower)) < 0.05 && p.z < 1.6) m.col = hex(0xb02a22); }
    else if (id < 4.5) { m.col = hex(0xe4e5e6); m.rough = 0.4; }
    else if (id < 5.5) { m.col = hex(0xc9b27c); m.metal = 1.0; m.rough = 0.3; }
    else if (id < 7.5) { m.col = hex(0x121214); m.rough = 0.5; }
    else { m.col = hex(0x222226); m.rough = 0.34; n += grain * 0.02;
        vec2 g = p.xy - vec2(C.x, 8.55); if (n.z > 0.5 && p.z > -2.5) { vec4 a = decal(D7, g, vec2(0.0, 0.55), vec2(9.36, 4.9)); ink(m, a); if (a.a > 0.5) m.rough = 0.3; } }
}
`
}
