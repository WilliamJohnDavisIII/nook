// A small path tracer for shapes described by distance. Each model supplies
// map() (how far, and which material) and paint() (what that material looks like).
precision highp float;
precision highp int;
layout(location=0) out vec4 outColour;
uniform vec2 uRes;
uniform uint uFrame;
uniform vec3 uCam, uRight, uUp, uFwd, uMin, uMax;
uniform vec4 uPane;
// Whether the game's in it: as the camera sees it, and as the light does.
uniform vec2 uGame;
// Switched on, and how far open whatever opens is, both 0 to 1.
uniform float uPower, uLid, uPress;
// 0 a picture, 1 what stands in front of a plane, 2 the light falling on a disc.
uniform int uMode;
uniform vec4 uPlane, uDisc;
uniform vec3 uFace;
// Which way the studio is, for a thing that turns in it.
uniform mat3 uStudio;
uniform sampler2D D0, D1, D2, D3, D4, D5, D6, D7;

const float PI = 3.14159265;
float V;
uint seed;
uint pcg() { uint s = seed; seed = seed * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return (w >> 22u) ^ w; }
float rnd() { return float(pcg()) / 4294967296.0; }

struct Mat { vec3 col; float rough; float f0; float metal; vec3 emit; };

// ---- shapes ----
float box(vec3 p, vec3 b, float r) { vec3 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r; }
float box2(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
// Corners each their own size: top right, bottom right, top left, bottom left.
float box4(vec2 p, vec2 b, vec4 r) { r.xy = p.x > 0.0 ? r.xy : r.zw; r.x = p.y > 0.0 ? r.x : r.y; vec2 q = abs(p) - b + r.x; return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r.x; }
// A flat shape given thickness, with its edge rounded over.
float ext(float d, float z, float h, float r) { vec2 w = vec2(d + r, abs(z) - h + r); return min(max(w.x, w.y), 0.0) + length(max(w, 0.0)) - r; }
float cyl(vec2 a, float z, float rad, float h, float r) { return ext(length(a) - rad, z, h, r); }
float seg(vec2 p, vec2 a, vec2 b) { vec2 q = p - a, e = b - a; return length(q - e * clamp(dot(q, e) / dot(e, e), 0.0, 1.0)); }
float seg3(vec3 p, vec3 a, vec3 b) { vec3 q = p - a, e = b - a; return length(q - e * clamp(dot(q, e) / dot(e, e), 0.0, 1.0)); }
float smin(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25; }
float smax(float a, float b, float k) { return -smin(-a, -b, k); }
float cut(float a, float b, float k) { return smax(a, -b, k); }
// A moulded seam: a line w wide and deep where s crosses nought, on surface a.
float seam(float a, float s, float w) { return smax(a, -max(abs(s) - w, -a - w * 2.5), w * 0.8); }
void add(inout vec2 r, float d, float id) { if (d < r.x) r = vec2(d, id); }
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, s, -s, c); }
float hash(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float noise(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
               mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z); }
// Artwork laid over a w by h patch centred on c. Clear outside it.
vec4 decal(sampler2D s, vec2 p, vec2 c, vec2 size) { vec2 u = (p - c) / size + 0.5; if (any(lessThan(u, vec2(0.0))) || any(greaterThan(u, vec2(1.0)))) return vec4(0.0); return textureLod(s, vec2(u.x, 1.0 - u.y), 0.0); }
void ink(inout Mat m, vec4 d) { m.col = mix(m.col, d.rgb * d.rgb, d.a); }
vec3 hex(int c) { vec3 s = vec3(float((c >> 16) & 255), float((c >> 8) & 255), float(c & 255)) / 255.0; return pow(s, vec3(2.2)); }

// A shape the same on both sides, given the points of its right half.
#define POLY(N) float poly(vec2 p, vec2 v[N]) { p.x = abs(p.x); float d = 1e6, s = 1.0; for (int i = 0; i < N - 1; i++) { vec2 e = v[i + 1] - v[i], w = p - v[i]; vec2 b = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0); d = min(d, dot(b, b)); } \
    for (int i = 0; i < N; i++) { vec2 a = v[i], c = v[(i + 1) % N]; bvec3 k = bvec3(p.y >= a.y, p.y < c.y, (c.x - a.x) * (p.y - a.y) > (c.y - a.y) * (p.x - a.x)); if (all(k) || all(not(k))) s = -s; } return s * sqrt(d); }
// A cross for a thumb, dished in the middle.
float dpad(vec3 p, float arm, float w, float h) { float d = min(box(p, vec3(arm, w, h), 0.07), box(p, vec3(w, arm, h), 0.07)); return smax(d, -(length(p - vec3(0, 0, h + 1.9)) - 2.0), 0.08); }
// Moulded lettering: tips the surface at its edges.
void mould(sampler2D s, vec2 p, vec2 c, vec2 z, vec3 u, vec3 v, float k, inout vec3 n, inout Mat m) { float e = 0.025, a = decal(s, p, c, z).a; if (a + decal(s, p + e, c, z).a + decal(s, p - e, c, z).a <= 0.0) return;
    n += (u * (a - decal(s, p + vec2(e, 0), c, z).a) + v * (a - decal(s, p + vec2(0, e), c, z).a)) * k; m.col *= 1.0 - 0.12 * a; }

//MODEL

vec3 normalAt(vec3 p) { const float e = 0.006; const vec2 k = vec2(1, -1);
    return normalize(k.xyy * map(p + k.xyy * e).x + k.yyx * map(p + k.yyx * e).x + k.yxy * map(p + k.yxy * e).x + k.xxx * map(p + k.xxx * e).x); }

bool bounds(vec3 o, vec3 d, out float a, out float b) { vec3 i = 1.0 / d, n = (uMin - o) * i, f = (uMax - o) * i, lo = min(n, f), hi = max(n, f);
    a = max(max(lo.x, lo.y), max(lo.z, 0.0)); b = min(hi.x, min(hi.y, hi.z)); return b > a; }
float march(vec3 o, vec3 d, int steps) { float t, far; if (!bounds(o, d, t, far)) return -1.0;
    for (int i = 0; i < steps; i++) { float h = map(o + d * t).x; if (h < 0.0012) return t; t += h * STEP; if (t > far) return -1.0; } return t; }

// ---- the studio: a big soft light up and to the left, a strip behind to pick
// out the edges of the black ones, and a low card in front ----
const int LIGHTS = 3;
vec4 lightAt(int i) { vec4 l = i == 0 ? vec4(normalize(vec3(-0.62, 0.95, 0.62)), 0.88) : i == 1 ? vec4(normalize(vec3(0.95, 0.42, -0.75)), 0.93) : vec4(normalize(vec3(0.75, 0.32, 1.0)), 0.95); return vec4(l.xyz * uStudio, l.w); }
vec3 lightColour(int i) { return i == 0 ? vec3(3.75, 3.62, 3.45) : i == 1 ? vec3(5.6, 6.0, 6.6) : vec3(0.95, 1.0, 1.1); }
vec3 lightFrom(int i, vec3 d) { vec4 l = lightAt(i); return lightColour(i) * smoothstep(l.w, mix(l.w, 1.0, 0.35), dot(d, l.xyz)); }
vec3 room(vec3 d) { float y = (uStudio * d).y; vec3 c = mix(vec3(0.20, 0.205, 0.22), vec3(0.40, 0.41, 0.44), smoothstep(-0.05, 0.9, y));
    c = mix(c, vec3(0.075, 0.072, 0.07), smoothstep(0.02, -0.5, y)); return c * AMBIENT; }

void basis(vec3 n, out vec3 t, out vec3 b) { t = normalize(abs(n.y) < 0.9 ? cross(n, vec3(0, 1, 0)) : cross(n, vec3(1, 0, 0))); b = cross(n, t); }
vec3 about(vec3 n, float c, float a) { vec3 t, b; basis(n, t, b); float s = sqrt(max(0.0, 1.0 - c * c)); return normalize(t * cos(a) * s + b * sin(a) * s + n * c); }

vec4 trace(vec3 o, vec3 d) {
    vec3 thr = vec3(1), L = vec3(0); bool lights = true;
    for (int b = 0; b < 5; b++) {
        V = b == 0 ? uGame.x : uGame.y;
        float t = march(o, d, b == 0 ? 260 : 120);
        bool disc = false;
        if (b == 0 && uMode == 1) { float s = (uPlane.w - dot(uPlane.xyz, o)) / dot(uPlane.xyz, d); return vec4(vec3(t > 0.0 && t < s ? 1.0 : 0.0), 1.0); }
        if (b == 0 && uMode == 2) {
            float s = dot(uFace, uDisc.xyz - o) / dot(uFace, d);
            if (length(o + d * s - uDisc.xyz) > uDisc.w || (t > 0.0 && t < s)) return vec4(0);
            t = s; disc = true;
        }
        if (t < 0.0) {
            if (b == 0) return vec4(0);
            vec3 e = room(d); if (lights) for (int i = 0; i < LIGHTS; i++) e += lightFrom(i, d);
            L += min(thr * e, vec3(12.0)); break;
        }
        vec3 p = o + d * t, n = disc ? uFace : normalAt(p);
        Mat m = Mat(vec3(disc ? 0.8 : 0.5), 0.45, 0.04, 0.0, vec3(0));
        if (!disc) paint(map(p).y, p, n, m);
        n = normalize(n);
        if (dot(n, d) > -0.02) n = normalize(n - d * (dot(n, d) + 0.02));
        L += thr * m.emit;
        float nv = clamp(-dot(n, d), 0.0, 1.0);
        vec3 f = mix(vec3(m.f0), m.col, m.metal); f += (max(vec3(1.0 - m.rough), f) - f) * pow(1.0 - nv, 5.0);
        float ps = clamp(max(f.r, max(f.g, f.b)), 0.12, m.metal > 0.5 ? 0.96 : 0.8);
        vec3 from = p + n * 0.006;
        if (rnd() < ps) {
            float a = m.rough * m.rough, u = rnd(), c = sqrt((1.0 - u) / (1.0 + (a * a - 1.0) * u));
            vec3 h = about(n, c, 2.0 * PI * rnd()); d = reflect(d, h);
            if (dot(d, n) <= 0.0) break;
            thr *= f / ps * mix(1.0, clamp(dot(d, n) * 2.0 + 0.4, 0.0, 1.0), m.rough); lights = true;
        } else {
            thr *= m.col * (1.0 - m.metal) * (1.0 - f) / (1.0 - ps);
            int i = min(int(rnd() * float(LIGHTS)), LIGHTS - 1); vec4 l = lightAt(i);
            vec3 w = about(l.xyz, mix(l.w, 1.0, rnd()), 2.0 * PI * rnd()); float c = dot(w, n);
            if (c > 0.0 && march(from, w, 90) < 0.0) L += thr * lightFrom(i, w) * c * 2.0 * (1.0 - l.w) * float(LIGHTS);
            d = about(n, sqrt(rnd()), 2.0 * PI * rnd()); lights = false;
        }
        o = from;
        if (b > 1) { float q = clamp(max(thr.r, max(thr.g, thr.b)), 0.05, 1.0); if (rnd() > q) break; thr /= q; }
    }
    return vec4(min(L, vec3(12.0)), 1.0);
}

void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    seed = uint(px.x) * 1973u + uint(px.y) * 9277u + uFrame * 26699u + 1u; pcg(); seed ^= uFrame * 2654435769u; pcg();
    vec2 j = vec2(rnd() + rnd(), rnd() + rnd()) * 0.75 - 0.25;   // a soft tent, so edges are smooth
    vec2 s = uPane.xy + ((gl_FragCoord.xy - 0.5 + j) / uRes * 2.0 - 1.0) * uPane.zw;
    vec4 c = trace(uCam, normalize(uFwd + uRight * s.x + uUp * s.y));
    outColour = any(isnan(c)) || any(isinf(c)) ? vec4(0) : c;
}
