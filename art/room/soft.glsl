precision highp float; precision highp int;
layout(location=0) out vec4 o0; layout(location=1) out vec4 o1; layout(location=2) out vec4 o2; layout(location=3) out vec4 o3;
uniform sampler2D A0, A1, A2, A3, B0, B1, B2; uniform int uPass; uniform float uNoise;
vec3 tint(ivec2 p) { vec4 b = texelFetch(B0, p, 0); return max(b.rgb / b.a, vec3(0.012)); }
float lum(vec3 c) { return dot(c, vec3(0.3, 0.5, 0.2)); }
vec3 at(sampler2D s, ivec2 p) { vec4 c = texelFetch(s, p, 0); return c.rgb / max(c.a, 1e-6); }
void main() {
    ivec2 p = ivec2(gl_FragCoord.xy), size = textureSize(A0, 0); vec3 t = tint(p);
    if (uPass == 0) { o0 = vec4(at(A0, p) / t, 1); o1 = vec4(at(A1, p) / t, 1); o2 = vec4(at(A2, p) / t, 1); o3 = vec4(at(A3, p) / t, 1); return; }
    vec3 n = at(B1, p); float z = at(B2, p).x, hop = float(1 << (uPass - 1));
    vec3 c[4]; c[0] = at(A0, p); c[1] = at(A1, p); c[2] = at(A2, p); c[3] = at(A3, p); vec3 s[4]; float w[4]; for (int i = 0; i < 4; i++) { s[i] = vec3(0); w[i] = 0.0; }
    // How bright it is about here, so one bright speck can't protect itself.
    float mid[4]; for (int i = 0; i < 4; i++) mid[i] = 0.0; for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { ivec2 q = clamp(p + ivec2(x, y), ivec2(0), size - 1); mid[0] += lum(at(A0, q)); mid[1] += lum(at(A1, q)); mid[2] += lum(at(A2, q)); mid[3] += lum(at(A3, q)); }
    float loose = uNoise / (0.6 + 0.4 * hop);
    for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) {
        ivec2 q = p + ivec2(x, y) * int(hop); if (any(lessThan(q, ivec2(0))) || any(greaterThanEqual(q, size))) continue;
        float k = (x == 0 ? 0.375 : abs(x) == 1 ? 0.25 : 0.0625) * (y == 0 ? 0.375 : abs(y) == 1 ? 0.25 : 0.0625);
        vec3 dn = at(B1, q) - n, dt = log(tint(q) / t); k *= exp(-dot(dn, dn) * 26.0 - abs(at(B2, q).x - z) * 1.6 / (1.0 + 0.4 * hop) - dot(dt, dt) * 0.5);
        for (int i = 0; i < 4; i++) { vec3 v = i == 0 ? at(A0, q) : i == 1 ? at(A1, q) : i == 2 ? at(A2, q) : at(A3, q); float m = mid[i] / 9.0, e = k * exp(-abs(lum(v) - m) / (loose * (m + 0.03))); s[i] += v * e; w[i] += e; }
    }
    vec3 back = uPass == 5 ? t : vec3(1); for (int i = 0; i < 4; i++) s[i] = w[i] > 1e-5 ? s[i] / w[i] * back : c[i] * back;
    o0 = vec4(s[0], 1); o1 = vec4(s[1], 1); o2 = vec4(s[2], 1); o3 = vec4(s[3], 1);
}
