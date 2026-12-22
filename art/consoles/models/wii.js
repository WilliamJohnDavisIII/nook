import { sheet, text, piece, badge } from '../art.js'

// 4.4 by 15.7 by 21.5 cm, upright in its grey stand.
export default {
    min: [-3.3, 0, -11.4], max: [3.3, 18.6, 12.6], el: -0.6, yaw: 30, fov: 9, long: 'height', exposure: 1.18,
    show: { kind: 'slot', disc: [0.02, 11.6, 2.0, 6.0], discU: [0, 0, -1], discV: [0, 1, 0], discFrom: [0, 0, 18.6], plane: [1, 0, 0, 0.02] },
    decals: [
        sheet(100, 44, piece('Wii.svg', [0, 0, 0.93, 1], 0, 0, 100, 44, '#8f9197')),
        sheet(60, 16, text(30, 12, 11, 'POWER', { fill: '#84868c' }), 400),
        sheet(60, 16, text(30, 12, 11, 'RESET', { fill: '#84868c' }), 400),
        sheet(60, 16, text(30, 12, 11, 'EJECT', { fill: '#84868c' }), 400),
        badge(),
        sheet(40, 40, '<circle cx="20" cy="22" r="11" fill="none" stroke="#7b7d83" stroke-width="4"/><path d="M20 4V20" stroke="#fff" stroke-width="10"/><path d="M20 5V20" stroke="#7b7d83" stroke-width="4"/>', 200),
        sheet(40, 40, '<path d="M20 8L34 24H6Z M6 28H34V33H6Z" fill="#7b7d83"/>', 200)
    ],
    glsl: `
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    vec3 c = p - vec3(0, 10.3, 0);
    float d = box(c, vec3(2.2, 7.9, 10.75), 0.13);
    // The face is a separate piece.
    d = seam(d, p.z - 9.7, 0.03);
    vec2 f = p.xy - vec2(0, 10.3);
    if (p.z > 9.0) {
        float slit = box2(f - vec2(0.02, 1.3), vec2(0.36, 6.0), 0.2);
        d = cut(d, max(slit, 9.1 - p.z), 0.08);
        // Lips inside it, as black as the slit.
        add(r, box(vec3(f - vec2(0.02, 1.3), p.z - 10.1), vec3(0.42, 6.05, 0.42), 0.1), 3.0);
        vec2 k = f - vec2(-1.35, 6.85);
        for (int i = 0; i < 3; i++) {
            vec2 b = f - vec2(-1.28, i == 0 ? 6.75 : i == 1 ? 5.1 : -5.35);
            d = cut(d, max(box2(b, vec2(0.6, 0.29), 0.07), 10.45 - p.z), 0.03);
            add(r, box(vec3(b, p.z - 10.55), vec3(0.55, 0.24, 0.3), 0.06), 2.0);
        }
        // The door over the card slot.
        d = seam(d, max(box2(f - vec2(-1.28, -0.2), vec2(0.62, 3.6), 0.08), 10.0 - p.z), 0.028);
    }
    if (p.x > 1.5) d = seam(d, max(abs(c.y - 7.1), 0.0), 0.022);
    add(r, d, 1.0);
    // The stand: a wedge, higher behind, gripping the bottom.
    float slope = p.y - (3.55 - 0.075 * p.z);
    float s = smax(box2(p.xz - vec2(0, 0.4), vec2(3.05 - 0.05 * p.y, 11.3), 0.12), slope * 0.99, 0.12);
    s = smax(s, 0.02 - p.y, 0.08);
    s = cut(s, max(box2(p.xz, vec2(2.26, 10.85), 0.1), 2.0 - p.y), 0.04);
    s = seam(s, p.y - 0.9, 0.025);
    add(r, s, 4.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    if (id < 1.5) { m.col = hex(0xe9eaec); m.rough = 0.13; vec2 f = p.xy - vec2(0, 10.3);
        if (n.z > 0.7) { ink(m, decal(D0, f, vec2(-0.95, -6.75), vec2(1.55, 0.68))); ink(m, decal(D1, f, vec2(-1.28, 6.24), vec2(1.1, 0.29))); ink(m, decal(D2, f, vec2(-1.28, 4.59), vec2(1.1, 0.29))); ink(m, decal(D3, f, vec2(-1.28, -4.84), vec2(1.1, 0.29))); }
        if (n.x > 0.7) { vec4 b = decal(D4, vec2(-p.z, p.y), vec2(8.6, 16.6), vec2(2.4, 0.62)); m.col *= 1.0 - 0.13 * b.a; } }
    else if (id < 2.5) { m.col = hex(0xe3e4e7); m.rough = 0.2; vec2 f = p.xy - vec2(0, 10.3);
        if (n.z > 0.7) { ink(m, decal(D5, f, vec2(-1.1, 6.75), vec2(0.36))); ink(m, decal(D6, f, vec2(-1.28, -5.35), vec2(0.36)));
            float l = length(f - vec2(-1.62, 6.75)); if (l < 0.1) { m.col = mix(hex(0x7a2b2b), hex(0x2b7a32), uPower); m.emit = mix(vec3(1.6, 0.1, 0.05), vec3(0.15, 1.6, 0.25), uPower); } } }
    else if (id < 3.5) { m.col = hex(0x0c0d10); m.rough = 0.3;
        // The blue light in the slit.
        float e = abs(p.x - 0.02); m.emit = vec3(0.05, 0.42, 1.25) * smoothstep(0.12, 0.36, e) * smoothstep(17.8, 16.4, p.y) * smoothstep(5.2, 6.8, p.y) * 1.2 * uPower; }
    else { m.col = hex(0x9a9ca1); m.rough = 0.4; m.f0 = 0.08; }
}
`
}
