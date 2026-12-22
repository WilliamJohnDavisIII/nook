import { sheet, text, logo, piece } from '../art.js'

const line = 'fill="none" stroke="#c9cad2" stroke-width="2.4"'
// 17 by 7.4 by 2.3 cm.
export default {
    min: [-8.8, 0, -1.4], max: [8.8, 7.7, 1.9], el: 2, yaw: -14, fov: 9, exposure: 1.2,
    show: { kind: 'cart', way: 'umd', game: 'umd', spin: 180, low: [-8.8, 0, -3.4], seat: [0, 3.75, -0.66], from: [0, 11.9, -0.66], face: -0.4, frontLid: 1, lid: { frames: 18, ease: 1 } },
    decals: [
        sheet(170, 74, piece('PlayStation_logo.svg', [0, 0, 0.93, 1], 19, 6.5, 6.4, 5, '#b9bac3') + logo('Sony_logo.svg', 139, 9.5, 15, 3, '#c9cad2') +
            piece('PSP_Logo.svg', [0, 0, 0.945, 0.56], 77, 67.1, 14, 3.4, '#c9cad2') + text(146, 58, 2.1, 'POWER', { fill: '#6fd08b', weight: 400 }) + text(146, 63, 2.1, 'HOLD', { fill: '#b9bac3', weight: 400 }) +
            [['HOME', 41], ['VOL', 57], ['SELECT', 113.5], ['START', 122.5]].map(([t, x]) => text(x, 69.6, 1.9, t, { fill: '#b9bac3', weight: 400 })).join('') +
            text(52.5, 70, 3, '–', { fill: '#b9bac3', weight: 400 }) + text(61.5, 70, 3, '+', { fill: '#b9bac3', weight: 400 }), 3000),
        sheet(96, 54, '<defs><linearGradient id="a" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#0b2a6b"/><stop offset=".55" stop-color="#2a6fd0"/><stop offset="1" stop-color="#53c4e6"/></linearGradient>' +
            '<linearGradient id="b" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#fff" stop-opacity="0"/><stop offset=".6" stop-color="#fff" stop-opacity=".55"/><stop offset="1" stop-color="#fff" stop-opacity=".05"/></linearGradient></defs>' +
            '<rect width="96" height="54" fill="url(#a)"/><circle cx="70" cy="15" r="6" fill="#fff3c8"/><circle cx="70" cy="15" r="11" fill="#fff3c8" opacity=".18"/>' +
            '<path d="M0 34C20 22 38 46 60 32S86 26 96 30V38C84 32 72 38 60 40S20 32 0 42Z" fill="url(#b)"/><path d="M0 40C22 30 42 50 64 38S88 34 96 38V41C84 38 74 44 62 45S22 38 0 46Z" fill="url(#b)"/>' +
            '<path d="M0 54V46L10 40L17 44L28 34L40 46L52 41L66 49L80 42L96 50V54Z" fill="#081a44"/>', 1400),
        ...['M20 9L32 30H8Z', 'M20 8A12 12 0 1 0 20.1 8Z', 'M10 10L30 30M30 10L10 30', 'M10 10H30V30H10Z'].map((d, i) => sheet(40, 40, `<path d="${d}" fill="none" stroke="${['#63c9a4', '#e0697a', '#8fa6e0', '#d79ac4'][i]}" stroke-width="3"/>`, 240)),
        sheet(40, 40, `<path d="M20 11L30 28H10Z" ${line}/>`, 240)
    ],
    glsl: `
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    vec2 f = p.xy - vec2(0, 3.7); float ax = abs(p.x), sx = p.x > 0.0 ? 1.0 : -1.0;
    // A straight middle with a round end each side.
    float plan = smin(box2(f, vec2(5.0, 3.7), 0.4), length(vec2(ax - 4.35, f.y * 0.985)) - 4.15, 0.7); plan = max(plan, abs(f.y) - 3.7);
    plan = smax(plan, abs(f.y) - 3.68, 0.35);
    // The back, and the door in it, hinged along the bottom.
    float back = ext(plan, p.z + 0.35, 0.72, 0.3);
    add(r, cut(back, box(p - vec3(0, 4.6, -1.0), vec3(3.5, 4.0, 0.72), 0.08), 0.04), 1.0);
    vec3 l = p - vec3(0, 0.62, -0.55); l.yz = rot(0.3 * uLid) * l.yz; l += vec3(0, 0.62, -0.55);
    vec2 lf = l.xy - vec2(0, 3.7);
    float door = smax(ext(max(box2(lf, vec2(5.0, 3.7), 0.4), abs(lf.y) - 3.7), l.z + 0.35, 0.72, 0.3), box(l - vec3(0, 4.6, -1.0), vec3(3.46, 3.96, 0.68), 0.08), 0.03);
    door = cut(door, box(l - vec3(0, 3.9, -0.5), vec3(3.3, 4.2, 0.36), 0.05), 0.04);
    add(r, door * 0.95, 1.0);
    add(r, ext(plan - 0.045, p.z - 0.33, 0.30, 0.13), 2.0);  // silver band
    float face = ext(plan + 0.05, p.z - 0.66, 0.36, 0.17);
    face = cut(face, max(box2(f - vec2(0, 0.42), vec2(4.88, 2.82), 0.08), 1.0 - p.z), 0.02);
    vec2 g = f - vec2(sx * 6.45, 0.95);
    face = cut(face, length(vec3(g, p.z - 3.2)) - 2.5, 0.05);
    vec2 a = f - vec2(-6.35, -1.75);
    face = cut(face, max(length(a) - 0.78, 0.86 - p.z), 0.05);
    // The row along the bottom.
    float row = max(abs(f.y + 3.22) - 0.2, ax - 4.6);
    face = seam(face, max(row, abs(ax - 2.9) - 2.05 + 0.0), 0.018);
    add(r, face, 3.0);
    add(r, ext(box2(f - vec2(0, 0.42), vec2(4.86, 2.8), 0.06), p.z - 0.9, 0.11, 0.02), 4.0);
    for (int i = 0; i < 4; i++) { vec2 o = i == 0 ? vec2(0, 0.95) : i == 1 ? vec2(0.95, 0) : i == 2 ? vec2(0, -0.95) : vec2(-0.95, 0);
        if (sx > 0.0) add(r, cyl(g - o, p.z - 1.04, 0.44, 0.2, 0.09), 5.0 + float(i));
        else { vec2 e = g - o * 0.86, h = abs(o.x) > 0.5 ? e.yx * vec2(1, sign(o.x)) : e * vec2(1, sign(o.y)); add(r, ext(smax(box2(h, vec2(0.42, 0.42), 0.12), abs(h.x) - h.y - 0.44, 0.1), p.z - 1.03, 0.2, 0.09), 9.0 + float(i)); } }
    // The nub.
    float nub = cyl(a, p.z - 0.98, 0.62, 0.2, 0.1); nub = smax(nub, -(length(vec3(a, p.z - 3.6)) - 2.52), 0.05); add(r, nub, 13.0);
    // Clear shoulders on the top corners.
    float sh = smax(ext(plan - 0.09, p.z - 0.05, 0.62, 0.2), max(4.7 - ax, 2.1 - f.y), 0.1); add(r, sh, 14.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    vec2 f = p.xy - vec2(0, 3.7); float sx = p.x > 0.0 ? 1.0 : -1.0; vec2 g = f - vec2(sx * 6.45, 0.95);
    m.col = hex(0x17171b); m.rough = 0.35;
    if (id < 1.5) return;
    if (id < 2.5) { m.col = hex(0xc6c8ce); m.metal = 1.0; m.rough = 0.24; }
    else if (id < 3.5) { m.col = hex(0x0f0f13); m.rough = 0.09; m.f0 = 0.05; if (n.z > 0.8) ink(m, decal(D0, f, vec2(0), vec2(17.0, 7.4)));
        float l = length(f - vec2(6.6, -2.02)); if (l < 0.07) { m.emit = vec3(0.12, 1.8, 0.35) * uPower; } }
    else if (id < 4.5) { m.col = hex(0x0b0b0e); m.rough = 0.06; vec2 s = f - vec2(0, 0.42); if (box2(s, vec2(4.76, 2.68), 0.01) < 0.0) { vec4 c = decal(D1, s, vec2(0), vec2(9.52, 5.36)); m.col = mix(hex(0x0b0b0e), c.rgb * c.rgb * 0.2, uPower); m.emit = c.rgb * c.rgb * 0.62 * uPower; } }
    else if (id < 8.5) { m.col = hex(0x1d1d22); m.rough = 0.16; vec4 c = id < 5.5 ? decal(D2, g, vec2(0, 0.95), vec2(0.74)) : id < 6.5 ? decal(D3, g, vec2(0.95, 0), vec2(0.74)) : id < 7.5 ? decal(D4, g, vec2(0, -0.95), vec2(0.74)) : decal(D5, g, vec2(-0.95, 0), vec2(0.74)); ink(m, c); }
    else if (id < 12.5) { m.col = hex(0x1d1d22); m.rough = 0.16; vec2 h = id < 9.5 ? g - vec2(0, 0.86) : id < 10.5 ? (g - vec2(0.86, 0)).yx : id < 11.5 ? -(g + vec2(0, 0.86)) : -(g + vec2(0.86, 0)).yx; ink(m, decal(D6, h, vec2(0, -0.02), vec2(0.5))); }
    else if (id < 13.5) { m.col = hex(0x232328); m.rough = 0.5; vec2 a = f - vec2(-6.35, -1.75); n += vec3(sin(a.x * 60.0), sin(a.y * 60.0), 0.0) * 0.25; }
    else { m.col = hex(0x8d8f98); m.rough = 0.1; m.f0 = 0.09; }
}
`
}
