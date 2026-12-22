import { sheet, text, badge } from '../art.js'

// A DS card: 3.3 by 3.5 by 0.38 cm, about its own middle.
export default {
    min: [-1.72, -1.82, -0.23], max: [1.72, 1.82, 0.23],
    label: [[-1.36, 1.3, 0.155], [1.36, 1.3, 0.155], [1.36, -1.1, 0.155], [-1.36, -1.1, 0.155]],
    decals: [
        badge(),
        sheet(100, 14, text(50, 11, 11, 'NTR-005 PAT. PEND.', { weight: 400, spacing: 1 }), 900)
    ],
    glsl: `
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    float d = ext(box4(p.xy, vec2(1.65, 1.75), vec4(0.14, 0.14, 0.14, 0.14)), p.z, 0.19, 0.05);
    // One corner's let in, so it only goes one way up.
    d = cut(d, max(box2(p.xy - vec2(1.65, -1.75), vec2(0.18, 0.75), 0.03), 0.0 - p.z), 0.02);
    if (p.z > 0.0) { d = cut(d, max(box2(p.xy - vec2(0, 0.1), vec2(1.4, 1.24), 0.09), 0.155 - p.z), 0.015); d = seam(d, max(abs(p.y + 1.35) - 0.003, abs(p.x) - 1.0), 0.012); }
    else {
        float k = clamp(floor(p.x / 0.165 + 0.5), -8.0, 8.0);
        d = cut(d, max(box2(p.xy - vec2(k * 0.165, -1.3), vec2(0.06, 0.4), 0.02), p.z + 0.12), 0.01);
        add(r, box(p - vec3(k * 0.165, -1.3, -0.1), vec3(0.055, 0.4, 0.02), 0.01), 4.0);
    }
    add(r, d, 1.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    if (id < 1.5) {
        m.col = hex(0x2c2d32); m.rough = 0.42; n += (vec3(noise(p * 60.0), noise(p * 60.0 + 7.0), noise(p * 60.0 + 13.0)) - 0.5) * 0.06;
        if (n.z > 0.8 && p.z < 0.165 && box2(p.xy - vec2(0, 0.1), vec2(1.35, 1.19), 0.07) < 0.0) { m.col = vec3(0.8); m.rough = 0.26; n = vec3(0, 0, 1); }
        else if (n.z < -0.6) { mould(D0, vec2(-p.x, p.y), vec2(0, 1.05), vec2(1.7, 0.4), vec3(-1, 0, 0), vec3(0, 1, 0), 0.9, n, m); mould(D1, vec2(-p.x, p.y), vec2(0, 0.55), vec2(2.1, 0.294), vec3(-1, 0, 0), vec3(0, 1, 0), 0.8, n, m); }
    } else { m.col = hex(0xd9b25a); m.metal = 1.0; m.rough = 0.28; }
}
`
}
