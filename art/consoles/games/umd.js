import { sheet, text, piece } from '../art.js'

// A UMD: 6.5 by 6.4 by 0.42 cm, about its own middle. A little disc shut in a shell,
// seen through a round window: its printed side to the front, its shiny one behind.
export default {
    min: [-3.32, -3.27, -0.25], max: [3.32, 3.27, 0.25],
    round: 1,
    label: [[-2.95, 2.95, 0.15], [2.95, 2.95, 0.15], [2.95, -2.95, 0.15], [-2.95, -2.95, 0.15]],
    decals: [sheet(100, 12, text(50, 9.5, 9, 'UMD', { fill: '#6e7078' }), 700)],
    glsl: `
float shell(vec2 p) { return smax(box2(p, vec2(3.25, 3.2), 0.7), length(p - vec2(0, 0.9)) - 4.25, 0.3); }
vec2 map(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
    float o = shell(p.xy), d = ext(o, p.z, 0.21, 0.06), ro = length(p.xy);
    d = seam(d, max(abs(p.z) - 0.004, -0.2 - o), 0.012);
    if (p.z > 0.0) {
        d = cut(d, max(ro - 2.98, 0.1 - p.z), 0.02);
        add(r, cyl(p.xy, p.z - 0.11, 2.95, 0.04, 0.01), 5.0);
        add(r, max(cyl(p.xy, p.z - 0.15, 0.62, 0.05, 0.02), 0.2 - ro), 3.0);
    }
    else {
        d = cut(d, max(ro - 2.98, p.z + 0.05), 0.02);
        add(r, cyl(p.xy, p.z + 0.09, 2.95, 0.03, 0.01), 2.0);
        add(r, max(cyl(p.xy, p.z + 0.13, 0.55, 0.05, 0.02), 0.2 - ro), 3.0);
    }
    add(r, d, 1.0);
    return r;
}
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
    if (id < 1.5) {
        m.col = hex(0xd5d7dc); m.rough = 0.26; m.f0 = 0.06;
        if (n.z < -0.6) ink(m, decal(D0, vec2(-p.x, p.y), vec2(-2.3, -2.75), vec2(1.6, 0.19)));
    } else if (id < 2.5) { float ro = length(p.xy); m.col = ro > 1.15 ? hex(0xb9bcc6) : hex(0x8d9098); m.metal = 1.0; m.rough = 0.1;
        // The rainbow in its grooves, wheeling round as it turns.
        vec3 v = normalize(uCam - p), h = v + normalize(v + uUp * 0.9 - uRight * 0.55), e = vec3(p.xy / max(ro, 0.01), 0.0);
        float a = dot(h, vec3(-e.y, e.x, 0.0)), k = dot(h, e), t = fract(abs(k) * 1.6 + ro * 0.12);
        vec3 c = clamp(vec3(abs(t * 6.0 - 3.0) - 1.0, 2.0 - abs(t * 6.0 - 2.0), 2.0 - abs(t * 6.0 - 4.0)), 0.0, 1.0);
        if (ro > 1.15) m.emit = mix(vec3(0.7), c, 0.75) * (exp(-a * a * 45.0) * 0.6 + 0.04); }
    else if (id > 4.5) { m.col = vec3(0.8); m.rough = 0.12; n = vec3(0, 0, 1); }
    else { m.col = hex(0xc9c8c6); m.metal = 1.0; m.rough = 0.25; }
}
`
}
