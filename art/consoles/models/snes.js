import { sheet, text, logo, badge } from '../art.js'

// 20 by 24.2 by 7.2 cm. The slot is open, with a game in it when V is 1.
export default {
    min: [-10.3, 0, -12.4], max: [10.3, 12.6, 12.6], el: 22, fov: 15,
    variants: { '': 1 },
    spots: { slot: [0, 6.95, -1.0], slotLeft: [-6.8, 6.95, -1.0], slotRight: [6.8, 6.95, -1.0], lip: [0, 6.74, 0.12] },
    show: { kind: 'cart', game: 'snes', seat: [0, 7.9, -1.0], from: [0, 17.2, -1.0], face: -0.07, casts: true },
    decals: [
        sheet(130, 40, logo('SNES_logo.svg', 0, 0, 130, 36, '#8b8991')),
        sheet(100, 24, text(50, 18, 17, 'POWER', { italic: true, fill: '#cfc4f2', weight: 400, spacing: 1 }), 600),
        sheet(100, 24, text(50, 18, 17, 'RESET ▴', { italic: true, fill: '#cfc4f2', weight: 400, spacing: 1 }), 600),
        sheet(100, 24, text(50, 18, 17, 'EJECT', { italic: true, fill: '#e6e4ea', weight: 400, spacing: 1 }), 600),
        badge()
    ],
    glsl: `
// Height of the deck, front to back: a low slope, a rise, a crown and a step to the rear.
float deck(float z) {
    float y = 4.35 + 0.5 * smoothstep(12.0, 3.6, z);
    y += 1.75 * smoothstep(3.7, 0.9, z) + 0.45 * smoothstep(1.6, -2.4, z);
    return y - 0.16 * smoothstep(-5.0, -5.25, z) + 0.05 * smoothstep(-5.4, -12.0, z);
}
float shell(vec3 p, float grow) {
    float w = 9.95 - 0.05 * max(p.y - 2.6, 0.0) - 0.16 * max(2.6 - p.y, 0.0);
    float f = 12.0 - 0.10 * max(p.y - 2.6, 0.0) - 0.16 * max(2.6 - p.y, 0.0);
    float side = abs(p.x) - w, end = abs(p.z) - f - grow;
    float top = (p.y - deck(p.z) - grow) * 0.86;
    return smax(smax(smax(side, end, 0.5), top, 0.42), 0.55 - p.y, 0.3);
}
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    float ax = abs(p.x), sx = p.x > 0.0 ? 1.0 : -1.0;
    float d = shell(p, 0.0);
    // Two straps over the front, one behind each slider.
    float strap = smax(shell(p, 0.17), max(abs(ax - 4.15) - 2.55, 3.4 - p.z), 0.12);
    d = min(d, strap);
    // Where the two halves meet.
    d = seam(d, p.y - 2.6, 0.035);
    d = seam(d, max(abs(ax - 4.15) - 2.62, 4.1 - p.z), 0.025);
    // The crown: a panel with the flap in it.
    float dz = deck(p.z);
    if (p.y > 4.6) {
        d = seam(d, max(ax - 7.55, max(p.z - 3.15, -4.9 - p.z)), 0.035);
        d = seam(d, max(ax - 9.8, abs(p.z + 5.1) - 0.02), 0.03);
        float hole = box2(vec2(p.x, p.z + 1.0), vec2(7.05, 1.12), 0.12);
        d = cut(d, max(hole, 3.2 - p.y), 0.1);
        d = seam(d, max(box2(vec2(p.x, p.z + 1.0), vec2(7.3, 2.1), 0.1), 0.0), 0.022);
    }
    // The sunk grey panel between the straps.
    d = cut(d, max(box2(vec2(p.x, p.z - 6.0), vec2(1.5, 2.3), 0.08), dz - 0.07 - p.y), 0.03);
    // Controller ports.
    vec2 q = vec2(p.x - sx * 4.15, p.y - 1.62);
    float mouth = box4(q, vec2(1.72, 0.5), vec4(0.5, 0.5, 0.12, 0.12));
    d = seam(d, max(box2(q - vec2(0.0, 0.02), vec2(2.35, 0.84), 0.1), 10.0 - p.z), 0.022);
    d = cut(d, max(mouth, 11.0 - p.z), 0.05);
    d = cut(d, length(vec3(p.x + 8.6, p.y - 2.05, p.z - 11.95)) - 0.13, 0.03);
    // A scalloped skirt underneath.
    add(r, d, 1.0);
    float skirt = box(p - vec3(0, 0.55, 0), vec3(8.9, 0.55, 11.1 + 0.16 * cos(p.x * 5.2)), 0.16);
    add(r, skirt * 0.8, 1.0);
    // The flap folded down inside, and the dark beyond.
    if (p.y > 2.8) add(r, box(p - vec3(0, 4.9, -2.02), vec3(7.0, 1.7, 0.09), 0.05), 7.0);
    // What the plugs go into.
    float plug = ext(box4(q, vec2(1.55, 0.34), vec4(0.34, 0.34, 0.06, 0.06)), p.z - 11.0, 0.62, 0.05);
    float pin = 1e3; for (int i = 0; i < 7; i++) pin = min(pin, length(q - vec2(-1.27 + 0.41 * float(i) + (i > 3 ? 0.16 : 0.0), 0.0)) - 0.13);
    plug = cut(plug, max(pin, 11.2 - p.z), 0.02);
    plug = cut(plug, max(abs(q.x - 0.24) - 0.045, 11.1 - p.z), 0.02);
    add(r, plug, 4.0);
    // Sliders.
    vec3 s = vec3(p.x - sx * 4.15, p.y - deck(4.35) - 0.28, p.z - 4.35 - (sx < 0.0 ? 0.55 * (1.0 - uPower) : 0.0)); s.yz = rot(-0.06) * s.yz;
    float slide = box(s, vec3(2.72, 0.42, 0.86), 0.13);
    slide = cut(slide, length((s - vec3(0, 1.62, -0.05)) * vec3(0.42, 1.0, 1.0)) - 1.33, 0.2);
    add(r, slide * 0.9, 2.0);
    // The game.
    if (V > 0.5 && p.y > 3.0) {
        vec3 c = p - vec3(0, 7.9, -1.0);
        float g = ext(box4(c.xy, vec2(6.75, 4.35), vec4(0.7, 0.1, 0.7, 0.1)), c.z, 0.93, 0.13);
        g = cut(g, max(abs(abs(c.x) - 5.55) - 0.05, 0.80 - c.z), 0.04);
        g = cut(g, max(abs(abs(c.x) - 6.0) - 0.05, 0.80 - c.z), 0.04);
        g = cut(g, max(box2(c.xy - vec2(0, 0.7), vec2(4.75, 2.75), 0.25), 0.86 - c.z), 0.03);
        add(r, g, 5.0);
    }
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    m.rough = 0.42;
    if (id < 1.5) {
        m.col = hex(0xc9c7cc); m.rough = 0.44 + 0.06 * noise(p * 9.0);
        n += (vec3(noise(p * 26.0), noise(p * 26.0 + 7.0), noise(p * 26.0 + 13.0)) - 0.5) * 0.035;
        float dz = deck(p.z);
        if (length(p - vec3(-8.6, 2.05, 11.95)) < 0.17) { m.col = hex(0x4a1512); m.emit = vec3(1.5, 0.07, 0.04) * uPower; }
        if (abs(p.x) < 1.5 && abs(p.z - 6.0) < 2.3 && n.y > 0.5) { m.col = hex(0x9b999f); m.rough = 0.36; ink(m, decal(D3, vec2(p.x, -p.z), vec2(0, -7.6), vec2(2.2, 0.62))); }
        if (n.y > 0.4 && p.z > 1.1 && p.z < 3.3) ink(m, decal(D0, vec2(p.x, -p.z), vec2(-4.6, -1.95), vec2(4.6, 1.42)));
        if (p.y > 5.0 && p.z < -5.5) { vec2 c = vec2(6.8, 9.6), z = vec2(4.0, 1.04); float e = 0.03;
            float a = decal(D4, vec2(p.x, -p.z), c, z).a, b = decal(D4, vec2(p.x + e, -p.z), c, z).a, g = decal(D4, vec2(p.x, -p.z + e), c, z).a;
            n += vec3(a - b, 0.0, g - a) * 0.35; m.col *= 1.0 - 0.10 * a; }
    } else if (id < 2.5) {
        m.col = hex(0x5a3fb0); m.rough = 0.3;
        ink(m, p.x < 0.0 ? decal(D1, vec2(p.x, -p.z), vec2(-4.15, -4.45 - 0.55 * (1.0 - uPower)), vec2(2.7, 0.65)) : decal(D2, vec2(p.x, -p.z), vec2(4.15, -4.45), vec2(2.7, 0.65)));
    } else if (id < 4.5) { m.col = hex(0x8d8b91); m.rough = 0.4; }
    else if (id < 5.5) {
        m.col = hex(0xa3a1a6); m.rough = 0.42;
        vec2 c = p.xy - vec2(0, 8.6);
        if (p.z > -0.16 && abs(c.x) < 4.7 && abs(c.y) < 2.7) { m.rough = 0.22; m.col = hex(0x211f26);
            if (c.y > -1.6) { m.col = mix(hex(0x4b2f93), hex(0xd4543f), smoothstep(-1.6, 2.7, c.y + c.x * 0.22)); float s = length(c - vec2(1.6, 0.9)); m.col = mix(m.col, hex(0xf6c65a), smoothstep(1.02, 0.98, s)); m.col = mix(m.col, hex(0x241a45), smoothstep(0.03, -0.03, c.y + 0.7 - 0.5 * sin(c.x * 1.3) - 0.24 * sin(c.x * 3.1 + 1.0))); }
            else m.col = mix(m.col, hex(0xe8e2d6), step(abs(c.y + 2.15), 0.13) * step(abs(c.x + 1.6), 2.4)); }
    } else { m.col = hex(0x77757b); m.rough = 0.5; }
}
`
}
