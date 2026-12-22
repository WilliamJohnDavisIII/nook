import { sheet, text, badge } from '../art.js'

// The N, turned so two of its faces show.
export const cube = (x, y, w) => `<g transform="translate(${x} ${y}) scale(${w / 186}) skewY(-19.3) translate(-365 -398)">${[
    ['#1f9e3a', '420,400 450,412 432,450 420,440'], ['#1c56b8', '450,412 485,414 485,452 432,450'], ['#f2c41d', '420,400 455,393 485,412 447,416'],
    ['#c22f33', '398,416 418,412 430,440 430,502'], ['#1c56b8', '388,470 412,524 388,528'], ['#1f9e3a', '484,460 495,450 520,466 520,520'], ['#c22f33', '484,518 520,580 484,545'],
    ['#1f9e3a', '365,398 388,416 430,502 430,450 455,468 455,582 432,566 388,470 388,528 365,512'],
    ['#1c56b8', '455,468 484,462 520,520 520,466 551,463 551,578 520,580 484,518 484,580 455,582'],
    ['#f2c41d', '365,398 402,394 418,412 388,416'], ['#f2c41d', '430,450 462,444 484,462 455,468'], ['#f2c41d', '490,450 525,446 551,463 520,467']
].map(([c, p]) => `<polygon points="${p}" fill="${c}"/>`).join('')}</g>`

// 26 by 19 by 7.3 cm. A game in it when V is 1.
export default {
    min: [-13.4, 0, -9.9], max: [13.4, 12.6, 11.2], el: 22, fov: 15,
    variants: { '': 1 },
    spots: { slot: [0, 6.7, -3.0], slotLeft: [-5.8, 6.7, -3.0], slotRight: [5.8, 6.7, -3.0], lip: [0, 6.4, -1.85] },
    show: { kind: 'cart', game: 'n64', seat: [0, 7.6, -3.0], from: [0, 17.4, -3.0], face: -2.06, casts: true },
    decals: [
        sheet(100, 76, text(42, 21, 14, 'NINTENDO', { fill: '#dedde2' }) + text(88, 16, 10, '64', { fill: '#dedde2' }) + cube(29, 30, 42), 1000),
        badge(),
        sheet(60, 16, text(30, 12, 11, 'POWER', { fill: '#8d8c94' }), 400),
        sheet(60, 16, text(30, 12, 11, 'RESET', { fill: '#8d8c94' }), 400)
    ],
    step: '0.72',
    glsl: `
float edge(float x) { return 7.9 + 1.0 * exp(-x * x / 16.0) - 0.75 * exp(-(abs(x) - 6.3) * (abs(x) - 6.3) / 5.0); }
float top(vec2 q) {
    float ax = abs(q.x);
    float y = 4.7 + 1.35 * smoothstep(8.5, -4.5, q.y) - 0.6 * smoothstep(7.5, 13.5, ax);
    // The raised middle, spreading towards the back.
    float w = 6.4 + 0.12 * (4.0 - q.y);
    y += 0.62 * smoothstep(w + 0.9, w - 0.5, ax) * smoothstep(3.4, -0.4, q.y);
    return y - 0.5 * smoothstep(-7.0, -10.5, q.y);
}
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    float ax = abs(p.x), sx = p.x > 0.0 ? 1.0 : -1.0;
    // Seen from above: a wide body with a round foot at each front corner.
    float lean = 0.10 * max(p.y - 2.2, 0.0);
    float plan = smax(box2(p.xz - vec2(0, 0.6), vec2(12.6, 10.1), 2.4), (p.z - edge(p.x)) * 0.9, 0.7);
    float foot = length(vec2(ax - 10.35, p.z - 7.3)) - 2.85;
    plan = smin(plan, foot, 1.1) + lean;
    float ty = top(p.xz);
    float d = smax(plan, (p.y - ty) * 0.92, 0.95);
    d = smax(d, 0.7 - p.y, 0.3);
        if (p.y > 3.5) {
        float slot = box2(vec2(p.x, p.z + 3.0), vec2(6.1, 1.15), 0.22);
        d = cut(d, max(slot, 3.0 - p.y), 0.16);
        d = cut(d, max(box2(vec2(p.x, p.z + 2.35), vec2(6.9, 2.45), 0.6), ty - 0.13 - p.y), 0.1);
        // Slanted vents ahead of it.
        float gx = p.x + (p.z + 0.62) * 0.55, k = clamp(floor(gx / 0.52 + 0.5), -11.0, 11.0);
        d = cut(d, max(max(abs(gx - k * 0.52) - 0.14, abs(p.z + 0.72) - 0.5), ty - 0.7 - p.y), 0.04);
        // The door over the memory pak.
        float door = box4(vec2(p.x, -(p.z - 3.65)), vec2(2.75, 1.95), vec4(0.3, 0.8, 0.3, 0.8));
        d = seam(d, door, 0.045);
        d = cut(d, max(box2(vec2(p.x, p.z - 2.15), vec2(0.7, 0.24), 0.2), ty - 0.22 - p.y), 0.06);
        // Wells for the two switches.
        d = cut(d, length((p - vec3(sx * 8.7, top(vec2(8.7, 3.4)) + 0.32, 3.4)) * vec3(1.0, 1.5, 0.62)) - 1.02, 0.12);
    }
    // Sockets, and the badge between them.
    float px = ax < 5.6 ? 4.25 : 6.95, fz = edge(px) - 0.25 - 0.1 * max(p.y - 2.2, 0.0);
    vec2 q = vec2(ax - px, p.y - 2.75);
    d = cut(d, max(length(q) - 1.1, fz - 0.75 - p.z), 0.05);
    float badge = box4(vec2(p.x, p.y - 3.05), vec2(2.35, 1.72), vec4(0.45, 0.8, 0.45, 0.8));
    d = seam(d, max(badge, 7.0 - p.z), 0.05);
    if (badge > 0.06 || p.z < 7.0) d = seam(d, p.y - 1.75, 0.04);
    add(r, d, badge < -0.03 && p.z > 7.0 ? 2.0 : 1.0);
    float sock = max(length(q) - 1.03, abs(p.z - fz + 0.3) - 0.5);
    sock = smax(length(q) - 1.03, abs(p.z - fz + 0.3) - 0.5, 0.14);
    float mouth = max(length(q) - 0.74, -q.y - 0.44);
    sock = cut(sock, max(mouth, fz - 0.35 - p.z), 0.04);
    add(r, sock, 3.0);
    vec2 c = vec2(abs(q.x) - 0.2, q.y + 0.02); c.x = abs(q.x) < 0.2 ? abs(q.x) : abs(q.x) - 0.4;
    add(r, max(length(c) - 0.13, abs(p.z - fz + 0.3) - 0.2), 4.0);
    // The switches.
    vec3 s = p - vec3(sx * 8.7, top(vec2(8.7, 3.4)) + 0.02, 3.4 + (sx < 0.0 ? mix(0.62, -0.42, uPower) : 0.0));
    float knob = box(s, vec3(0.72, 0.42, sx < 0.0 ? 0.85 : 1.15), 0.34);
    if (sx < 0.0) knob = cut(knob, abs(s.z) - 0.05 + max(0.2 - s.y, 0.0), 0.06);
    add(r, knob, 5.0);
    // Rubber under each corner.
    add(r, cyl(vec2(ax - 10.35, p.z - 7.3), p.y - 0.42, 2.3, 0.42, 0.12), 6.0);
    add(r, cyl(vec2(ax - 10.2, p.z + 6.6), p.y - 0.42, 1.6, 0.42, 0.12), 6.0);
    // The doors over the slot, pushed down.
    if (p.y > 2.5) add(r, box(p - vec3(0, 4.6, -4.05), vec3(6.0, 1.4, 0.1), 0.05), 7.0);
    if (V > 0.5 && p.y > 3.0) {
        vec3 g = p - vec3(0, 7.6, -3.0);
        float bow = 3.6 - 0.016 * g.x * g.x;
        float cart = max(smax(ax - 5.75, g.y - bow, 1.3), -4.0 - g.y);
        cart = ext(cart, g.z, 0.95, 0.2);
        cart = seam(cart, ax - 4.25, 0.035);
        cart = cut(cart, max(box2(g.xy - vec2(0, 0.35), vec2(3.75, 2.2), 0.3), 0.86 - g.z), 0.03);
        add(r, cart, 8.0);
    }
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    n += (vec3(noise(p * 24.0), noise(p * 24.0 + 7.0), noise(p * 24.0 + 13.0)) - 0.5) * 0.04;
    m.rough = 0.4;
    if (id < 1.5) { m.col = hex(0x4a494f);
        if (n.y > 0.5) { vec2 c = vec2(0, 6.9), z = vec2(3.7, 0.96); float e = 0.03;
            float a = decal(D1, vec2(p.x, -p.z), c, z).a, b = decal(D1, vec2(p.x + e, -p.z), c, z).a, g = decal(D1, vec2(p.x, -p.z + e), c, z).a;
            n += vec3(a - b, 0.0, g - a) * 0.5; m.col *= 1.0 + 0.35 * a;
            ink(m, decal(D2, vec2(p.x, -p.z), vec2(-8.7, -5.45), vec2(1.7, 0.45))); ink(m, decal(D3, vec2(p.x, -p.z), vec2(8.7, -5.45), vec2(1.7, 0.45))); }
        if (p.y < 1.7) m.col = hex(0x3b3a40);
        // The red light, under the badge.
        if (p.z > 7.0 && box2(p.xy - vec2(0, 1.02), vec2(0.36, 0.12), 0.12) < 0.0) { m.col = hex(0x4a1214); m.rough = 0.2; m.emit = vec3(2.2, 0.10, 0.06) * uPower; } }
    else if (id < 2.5) { m.col = hex(0x131316); m.rough = 0.16; ink(m, decal(D0, p.xy, vec2(0, 3.05), vec2(4.2, 3.19))); }
    else if (id < 3.5) { m.col = hex(0xa9a8ae); }
    else if (id < 4.5) m.col = hex(0x35343a);
    else if (id < 5.5) { m.col = hex(0x56555c); m.rough = 0.34; }
    else if (id < 6.5) { m.col = hex(0x1d1c20); m.rough = 0.6; }
    else if (id < 7.5) m.col = hex(0x9b9aa1);
    else { m.col = hex(0x8c8b92); vec2 c = p.xy - vec2(0, 7.95);
        if (p.z > -2.3 && abs(c.x) < 3.72 && abs(c.y) < 2.17) { m.rough = 0.2;
            m.col = mix(hex(0xe5dccb), hex(0x2f8fd0), smoothstep(-0.9, 2.2, c.y));
            m.col = mix(m.col, hex(0xf4c34d), smoothstep(0.03, -0.03, length(c - vec2(-1.8, 0.9)) - 0.65));
            m.col = mix(m.col, hex(0x2c8a4e), smoothstep(0.03, -0.03, c.y + 0.35 - 0.45 * sin(c.x * 1.1 + 0.6)));
            m.col = mix(m.col, hex(0xc93b34), step(c.y, -1.35)); } }
}
`
}
