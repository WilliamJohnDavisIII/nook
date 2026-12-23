precision highp float; precision highp int;
layout(location=0) out vec4 o0; layout(location=1) out vec4 o1; layout(location=2) out vec4 o2; layout(location=3) out vec4 o3;
uniform vec2 uRes; uniform uint uFrame; uniform sampler2D C, S, K, T;   // covers, sides, consoles, printed things
const float PI = 3.14159265;
uint seed; uint pcg() { uint s = seed; seed = seed * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return (w >> 22u) ^ w; }
float rnd() { return float(pcg()) / 4294967296.0; }
struct Mat { vec3 col; float rough; float f0; float metal; vec3 emit; };
float box(vec3 p, vec3 b, float r) { vec3 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r; }
float box2(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
float ext(float d, float z, float h, float r) { vec2 w = vec2(d + r, abs(z) - h + r); return min(max(w.x, w.y), 0.0) + length(max(w, 0.0)) - r; }
float seg3(vec3 p, vec3 a, vec3 b) { vec3 q = p - a, e = b - a; return length(q - e * clamp(dot(q, e) / dot(e, e), 0.0, 1.0)); }
float smin(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25; }
float smax(float a, float b, float k) { return -smin(-a, -b, k); }
void add(inout vec2 r, float d, float id) { if (d < r.x) r = vec2(d, id); }
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, s, -s, c); }
float hash1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float hash(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float noise(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
               mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z); }
float fbm(vec3 p) { return 0.5 * noise(p) + 0.27 * noise(p * 2.1 + 7.0) + 0.15 * noise(p * 4.3 + 3.0) + 0.08 * noise(p * 8.7); }
vec3 hex(int c) { vec3 s = vec3(float((c >> 16) & 255), float((c >> 8) & 255), float(c & 255)) / 255.0; return pow(s, vec3(2.2)); }

// The theme decides the finish: 0 Everforest, 1 Tokyo Night, 2 Latte, 3 Gruvbox. SHELF 0 has the cat, 1 the radio.
#if THEME == 9
//FINISH
#elif THEME == 0
const vec3 PALE = vec3(0.56, 0.365, 0.190), DARK = vec3(0.36, 0.205, 0.090), WALL = vec3(0.105, 0.155, 0.135), SHADE = vec3(0.82, 0.70, 0.48), WOOL = vec3(0.60, 0.47, 0.31);
#elif THEME == 1
const vec3 PALE = vec3(0.33, 0.170, 0.082), DARK = vec3(0.145, 0.066, 0.030), WALL = vec3(0.034, 0.044, 0.098), SHADE = vec3(0.80, 0.50, 0.27), WOOL = vec3(0.23, 0.14, 0.32);
#elif THEME == 2
const vec3 PALE = vec3(0.70, 0.575, 0.420), DARK = vec3(0.52, 0.385, 0.255), WALL = vec3(0.60, 0.60, 0.69), SHADE = vec3(0.86, 0.78, 0.64), WOOL = vec3(0.50, 0.23, 0.25);
#else
const vec3 PALE = vec3(0.225, 0.100, 0.040), DARK = vec3(0.085, 0.034, 0.013), WALL = vec3(0.20, 0.09, 0.035), SHADE = vec3(0.76, 0.42, 0.12), WOOL = vec3(0.24, 0.235, 0.085);
#endif
#if THEME == 9
#elif THEME < 2
#define ROOM 1
#elif THEME == 2
#define ROOM 0
#else
#define ROOM 2
#endif
// SCREEN 9 is one THING cut out: the eye sees only it, while the light still finds the whole room.
// 1 the cat, 2 its blanket, 3 the plant, 4 the radio, 5 the controller, 6 books and a mug, 7 a note, 8 the tray of letters,
// 9 one letter, raised, 10 the back of a case.
#ifndef THING
#define THING 0
#endif
#define BARE (SCREEN >= 8)
int only = 0;
bool here(int i) { return only == 0 || only == i; }
// Set while the eye looks past the lamp, which stands still as the bookcase moves behind it. Its light and
// its shadow are there all the same.
#ifndef NOLAMP
#define NOLAMP false
#endif
bool unlamped = false;
float fuzz = 0.5;
const float PITCH = 31.2;
// Which screen: 0 the shelf, 1 one game, 2 a box turned over, 3 search, 4 a note, 5 the wrap coming off, 6 loading, 7 nothing yet.
const vec4 AWAY = vec4(0, 900, 0, 0);
const float RADX = SCREEN == 7 ? 0.5 : 27.6, BOOKX = SCREEN == 1 ? -14.0 : SCREEN == 7 ? -14.6 : 15.2, PLANTX = SCREEN == 1 ? 15.5 : SHELF == 1 ? 60.0 : 34.6, THINGS = SCREEN == 1 || SCREEN == 7 ? -22.0 : 9.0;
#if SCREEN == 0
const vec4 GP[4] = vec4[4](vec4(3, 9.5, -4.2, 0.4363), vec4(-12.9, 9.5, -11, 0.5585), AWAY, vec4(3, 9.5 - 31.2, -6, 0.5));
#elif SCREEN == 1
const vec4 GP[4] = vec4[4](AWAY, AWAY, AWAY, vec4(3, 9.5, -4.2, 0.4363));
#elif SCREEN == 2 || THING == 10
const vec4 GP[4] = vec4[4](vec4(4.2, 11.6, 20, 0), vec4(-12.9, 9.5, -11, 0.5585), AWAY, vec4(3, 9.5 - 31.2, -6, 0.5));
#elif SCREEN == 3
const vec4 GP[4] = vec4[4](vec4(-12.9, 9.5, -11, 0.5585), AWAY, vec4(3, 9.5, -4.2, 0.4363), AWAY);
#elif SCREEN == 4
const vec4 GP[4] = vec4[4](vec4(3, 9.5, -4.2, 0.4363), vec4(-12.9, 9.5, -11, 0.5585), AWAY, vec4(3, 9.5 - 31.2, -6, 0.5));
#elif SCREEN == 5
const vec4 GP[4] = vec4[4](AWAY, vec4(-12.9, 9.5, -11, 0.5585), vec4(4.0, 11.4, 15, 0.30), vec4(3, 9.5 - 31.2, -6, 0.5));
#elif SCREEN == 6
const vec4 GP[4] = vec4[4](vec4(-14.0, 9.5, -8.5, 0.52), AWAY, AWAY, vec4(3, 9.5 - 31.2, -6, 0.5));
#else
const vec4 GP[4] = vec4[4](AWAY, AWAY, AWAY, AWAY);   // 8 is the bare room, for Nook to furnish
#endif
const bool HELD = SCREEN == 2 || SCREEN == 5;
const float FOCUS = SCREEN == 2 ? 20.7 : SCREEN == 5 ? 15.5 : 0.0, LENS = HELD ? 0.75 : 0.32;
const vec3 AIM = HELD ? vec3(23, -22, -26) : vec3(20, -25, -48);
const vec3 LT = vec3(-16.9, 28.6, 8.5);                         // where the shade hangs from
const vec3 LD = vec3(0.2209, -0.9721, -0.0785);                 // and which way it points
const float BULB = 8.0;

// One board with its row of drawers under it. Nought is the top of the board.
vec2 bay(vec3 p, float n) {
    float far = box(p - vec3(64, -4.55, -11.2), vec3(90, 4.55, 12.8), 0.0); if (far > 1.6) return vec2(far - 0.4, 5.0);
    vec2 r = vec2(box(p - vec3(64, -4.6, -12.4), vec3(90, 4.4, 12), 0.05), 5.0);
    add(r, box(p - vec3(64, -0.8, -11.7), vec3(90, 0.8, 12.3), 0.3), 1.0);
    add(r, box(p - vec3(64, -8.45, -12.0), vec3(90, 0.65, 12.3), 0.14), 1.0);
    float cx = p.x < -11.6 ? -17.1 : p.x < 17.6 ? 3.0 : 30.4, hw = p.x < -11.6 ? 5.35 : p.x < 17.6 ? 14.45 : 12.65;
    // Further right, on a wide screen: plain ones.
    bool plain = p.x > 43.2; if (plain) { cx = 43.2 + 10.95 + floor((p.x - 43.2) / 21.9) * 21.9; hw = 10.8; }
    vec3 q = p - vec3(cx, -4.7, -0.9);
    bool tray = (SCREEN == 3 || THING == 8 || THING == 9) && n == 0.0 && p.x < 17.6;
    if (tray) {
        vec2 t = vec2(p.x + 22.2, -2.0 - p.y), s = vec2(39.6 / 19.0, 2.7), k = clamp(floor(t / s), vec2(0), vec2(18, 1)); bool up = THING == 8 ? false : THING == 9 ? k == vec2(9, 1) : k == vec2(0, 1);
        add(r, box(vec3(t - (k + 0.5) * s, p.z - (up ? 0.55 : -0.05)), vec3(0.92, 1.22, 0.42), 0.13), up ? 46.5 : 46.0);
        vec3 f = p - vec3(-2.4, -4.7, -0.2); add(r, max(box(f, vec3(20.1, 3.0, 0.62), 0.08), -box2(f.xy, vec2(19.8, 2.72), 0.05)), 1.0);
        return r;
    }
    float d = box(q, vec3(hw, 2.86, 1.05), 0.16), in2 = box2(q.xy, vec2(hw - 0.75, 2.12), 0.05);
#if ROOM == 1
    d = smax(d, -max(in2, 0.78 - q.z), 0.05);
#else
    d = smax(d, -max(abs(in2) - 0.10, 0.97 - q.z), 0.08);
#endif
    add(r, d, 4.0);
    // Brass: the frame round each card, and the knobs.
    float face = ROOM == 1 ? 0.79 : 1.05; bool mid = cx > 0.0 && cx < 10.0;
    if (cx > 0.0 && !plain) {
        vec2 u = q.xy - vec2(mid ? 0.0 : -7.0, 0.0); float f = box2(u, mid ? vec2(9.2, 1.75) : vec2(3.75, 1.25), 0.12);
        add(r, ext(abs(f + 0.02) - 0.17, q.z - face, 0.17, 0.09), 6.0);
        add(r, ext(f, q.z - face, 0.035, 0.01), 10.0);
    }
    if (cx < 10.0 || plain) { vec3 k = vec3(mid ? abs(q.x) - 11.9 : q.x, q.y, q.z - face); add(r, min(length(k - vec3(0, 0, 1.05)) - 0.72, ext(length(k.xy) - 0.36, k.z - 0.3, 0.5, 0.1)), 6.0); }
    else if (n < 0.5) {
        // A clock let into the drawer, as on a ship.
        vec2 c = q.xy - vec2(-0.2, 0.0); float l = length(c);
        add(r, length(vec2(l - 2.15, q.z - face - 0.05)) - 0.24, 6.0);
        add(r, ext(l - 2.1, q.z - face, 0.05, 0.01), 11.0);
    }
    return r;
}
float game(vec3 p, vec3 c, float yaw) { vec3 q = p - c; q.xz = rot(yaw) * q.xz; return box(q, vec3(6.75, 9.5, 0.72), 0.1); }
vec3 lampLocal(vec3 p) { vec3 q = p - LT; float a = dot(q, LD); return vec3(a, length(q - LD * a), 0.0); }

float plant(vec3 p) {
    float d = 1e3;
    for (int i = 0; i < 15; i++) {
        float f = float(i), a = f * 2.39996 + 0.4, tall = 5.0 + 5.5 * hash1(f + 3.0), lean = 1.4 + 3.6 * hash1(f + 9.0);
        vec3 q = p; q.xz = rot(a) * q.xz;
        float t = clamp(q.y / tall, 0.0, 1.0), mid = lean * t * t + 0.35, w = 0.95 * sqrt(max(0.0, sin(PI * min(1.0, 0.10 + 0.9 * t)))) * (1.0 - 0.35 * t);
        float slope = 2.0 * lean * t / tall;
        float e = max((abs(q.x - mid + 0.16 * q.z * q.z) - 0.055) / sqrt(1.0 + slope * slope), abs(q.z) - w);
        d = min(d, max(e, max(q.y - tall, -q.y)) * 0.6);
    }
    return d;
}
// ---- the cat, asleep ----
const vec3 CAT = vec3(22.7, 0.75, -9.8);
uniform sampler2D CN, CT, CC; int catTri; vec2 catAt;
vec4 cell(sampler2D s, int i) { return texelFetch(s, ivec2(i & 4095, i >> 12), 0); }
// The cat is a mesh (animaJS, MIT), walked through its tree of boxes.
float hitCat(vec3 o, vec3 d, float far, bool any_) {
    float best = -1.0; if (only > 1) return best;
#if SHELF != 1 && SCREEN != 8 && THING < 11 && THING != 3
    vec3 inv = 1.0 / d; int i = 0, n = int(cell(CN, 0).w);
    for (int k = 0; k < 4000 && i < n; k++) {
        vec4 A = cell(CN, i * 2), B = cell(CN, i * 2 + 1); vec3 a = (A.xyz - o) * inv, b = (B.xyz - o) * inv, l = min(a, b), h = max(a, b);
        float t0 = max(max(l.x, l.y), max(l.z, 0.0)), t1 = min(min(h.x, h.y), min(h.z, far)); if (t0 > t1) { i = int(A.w); continue; }
        int w = int(B.w); if (w > 0) { int f = w >> 3, c = w & 7;
            for (int j = f; j < f + c; j++) { vec3 p = cell(CT, j * 6).xyz, e = cell(CT, j * 6 + 2).xyz - p, g = cell(CT, j * 6 + 4).xyz - p, q = cross(d, g); float det = dot(e, q); if (abs(det) < 1e-9) continue; vec3 s = o - p; float u = dot(s, q) / det; if (u < 0.0 || u > 1.0) continue; vec3 r = cross(s, e); float v = dot(d, r) / det; if (v < 0.0 || u + v > 1.0) continue; float t = dot(g, r) / det; if (t > 0.004 && t < far) { far = t; best = t; catTri = j; catAt = vec2(u, v); if (any_) return t; } }
        }
        i++;
    }
#endif
    return best;
}
void catCoat(vec3 d, out vec3 n, inout Mat m) { int j = catTri * 6; vec4 a0 = cell(CT, j), a1 = cell(CT, j + 1), b0 = cell(CT, j + 2), b1 = cell(CT, j + 3), c0 = cell(CT, j + 4), c1 = cell(CT, j + 5); float w = 1.0 - catAt.x - catAt.y;
    n = normalize(a1.xyz * w + b1.xyz * catAt.x + c1.xyz * catAt.y); vec3 g = normalize(cross(b0.xyz - a0.xyz, c0.xyz - a0.xyz)); if (dot(g, d) > 0.0) g = -g; if (dot(n, g) < 0.0) n = normalize(n - g * dot(n, g) * 1.02);
    vec2 uv = vec2(a0.w, a1.w) * w + vec2(b0.w, b1.w) * catAt.x + vec2(c0.w, c1.w) * catAt.y; m.col = pow(textureLod(CC, uv, 0.0).rgb, vec3(2.2)); m.rough = 0.68; m.f0 = 0.028; }
vec3 padLocal(vec3 p) {
#if SHELF == 2
    vec3 q = p - vec3(27.7, 2.85, -2.2); q.xz = rot(-0.10) * q.xz; q.yz = rot(1.12) * q.yz; return q;
#else
    vec3 q = p - vec3(24.2, 2.85, -6.6); q.xz = rot(0.16) * q.xz; q.yz = rot(0.33) * q.yz; return q;
#endif
}

vec2 things(vec3 p) {
    vec2 r = vec2(1e3, 0.0);
// The plant is lit without them, as it stands on other shelves too.
#if SHELF != 1 && THING != 3
    if (here(2)) { vec3 q = p - CAT; float b = box(q - vec3(0.0, 0.0, 0.6), vec3(12.4, 1.2, 8.2), 0.1); if (b > 1.0) add(r, b, 43.0); else {
        // A folded blanket under it.
        float fold = 0.13 * noise(vec3(q.x * 0.35, 0.0, q.z * 0.35)), knit = 0.045 * abs(sin(q.x * 9.0)) * abs(sin((q.z + q.y) * 9.0 + 1.5 * abs(fract(q.x * 9.0 / PI) - 0.5)));
        float w = min(box(q - vec3(-0.2, -0.52, 0.6), vec3(12.0, 0.26, 7.6), 0.25), box(q - vec3(0.0, 0.0, 0.5), vec3(11.6, 0.27, 7.4), 0.25)); add(r, (w - fold * 0.6 - knit) * 0.7, 43.0); } }
#endif
    if (here(3)) { 
#if SHELF != 1
      vec3 q = p - vec3(PLANTX, 0.0, -18.6);
#else
      vec3 q = p - vec3(PLANTX, 0.0, -18.6);
#endif
      float b = box(q - vec3(0, 7.5, 0), vec3(5.4, 7.6, 5.4), 0.1);
      if (b > 1.0) add(r, b, 12.0); else {
        float l = length(q.xz), rad = 2.15 + 0.22 * q.y;
        float pot = max(max((l - rad) * 0.97, -(l - rad + 0.28)), max(q.y - 4.6, -q.y)); pot = min(pot, max(max(l - rad, q.y - 0.4), -q.y));
        pot = smin(pot, ext(abs(l - 3.12) - 0.24, q.y - 4.35, 0.62, 0.12), 0.1);
        add(r, pot, 12.0); add(r, max(l - 2.9, abs(q.y - 3.9) - 0.25) + 0.12 * noise(q * 5.0) - 0.05, 14.0); add(r, plant(q - vec3(0, 4.0, 0)), 13.0); } }
#if SHELF == 1 || SHELF == 3
    if (here(6)) { vec3 q = p - vec3(BOOKX, 0, -10.5); float b = box(q - vec3(0, 4.2, 0), vec3(5.6, 4.6, 5.6), 0.1);
      if (b > 1.0) add(r, b, 16.0); else {
        vec3 a = q - vec3(0, 0.95, 0); a.xz = rot(0.10) * a.xz; vec3 c = q - vec3(-0.2, 2.65, 0.1); c.xz = rot(-0.13) * c.xz; vec3 e = q - vec3(0.3, 4.0, -0.1); e.xz = rot(0.20) * e.xz;
        for (int i = 0; i < 3; i++) { vec3 k = i == 0 ? a : i == 1 ? c : e; vec3 h = i == 0 ? vec3(4.7, 0.95, 3.9) : i == 1 ? vec3(4.3, 0.75, 3.6) : vec3(3.9, 0.60, 3.3);
            add(r, max(box(k, h, 0.12), -box(k - vec3(0, 0, -0.5), h - vec3(-1.0, 0.13, 0.05), 0.02)), 16.0 + float(i) * 0.1);
            add(r, box(k - vec3(0, 0, -0.1), h - vec3(0.22, 0.12, 0.35), 0.03), 19.0); }
        vec3 m = q - vec3(-0.7, 4.6, 0.3); float l = length(m.xz);
        float mug = max(max(l - 1.95, -(l - 1.72)), abs(m.y - 2.1) - 2.1); mug = min(mug, max(l - 1.9, abs(m.y - 0.15) - 0.15));
        vec3 g = m - vec3(2.0, 2.1, 0); mug = smin(mug, max(length(vec2(length(g.xy * vec2(1.0, 0.85)) - 1.05, g.z)) - 0.2, 1.88 - l), 0.12);
        add(r, mug - 0.03, 15.0); add(r, max(l - 1.75, abs(m.y - 3.3) - 0.05), 17.0); } }
    // The radio, with a controller leaning on it.
    if (here(4)) { vec3 q = p - vec3(RADX, 5.65, -13.0); float b = box(q - vec3(0, 0.6, 0), vec3(7.4, 6.4, 3.9), 0.1); if (b > 1.0) add(r, b, 30.0); else {
        float d = box(q, vec3(7.1, 5.2, 3.1), 1.3); d = smax(d, -max(box2(q.xy, vec2(6.35, 4.45), 0.8), 2.75 - q.z), 0.06); add(r, d, 30.0);
        add(r, box(q - vec3(-2.1, 0, 2.62), vec3(4.0, 4.2, 0.18), 0.1) - 0.012 * abs(sin(q.x * 20.0) * sin(q.y * 20.0)), 31.0);
        vec2 c = q.xy - vec2(4.15, 1.75); float l = length(c); add(r, ext(l - 1.85, q.z - 2.75, 0.10, 0.02), 32.0); add(r, length(vec2(l - 1.92, q.z - 2.9)) - 0.17, 6.0);
        add(r, box(q - vec3(4.15, 0, 2.6), vec3(2.0, 4.2, 0.16), 0.1), 30.5);
        vec3 k = vec3(abs(q.x - 4.15) - 0.98, q.y + 2.35, q.z - 3.15); add(r, ext(length(k.xy) - 0.66 - 0.03 * sin(atan(k.y, k.x) * 22.0), k.z, 0.42, 0.1), 6.0);
        add(r, max(length(vec2(max(abs(q.x) - 4.2, 0.0) + max(abs(q.y - 5.6) - 0.5, 0.0), q.z)) - 0.2, -box2(q.xy - vec2(0, 5.2), vec2(4.0, 0.72), 0.3)), 6.0);
        add(r, box(vec3(abs(q.x) - 5.2, q.y + 5.4, q.z), vec3(0.6, 0.3, 2.2), 0.1), 34.0); } }
#endif
#if SHELF == 1 || SHELF == 2
    if (here(5)) { vec3 q = padLocal(p); float d = box(q, vec3(6.1, 2.65, 0.75), 0.28); if (d > 1.0) add(r, d - 0.3, 33.0); else { add(r, d, 33.0);
        vec2 c = q.xy - vec2(-4.15, -0.35); add(r, max(min(box2(c, vec2(1.02, 0.34), 0.06), box2(c, vec2(0.34, 1.02), 0.06)), abs(q.z - 0.8) - 0.14), 34.0);
        c = vec2(abs(q.x - 3.55) - 0.95, q.y + 0.85); add(r, ext(length(c) - 0.58, q.z - 0.78, 0.13, 0.05), 35.0);
        c = vec2(abs(q.x + 0.42) - 0.72, q.y + 1.0); add(r, ext(box2(c, vec2(0.5, 0.17), 0.16), q.z - 0.78, 0.10, 0.04), 34.0); } }
#endif
    return r;
}
//OBJECTS
void note(inout vec2 r, vec3 p)    { vec3 q = p - vec3(5.0, 12.3, 1.35); float curl = 0.0022 * pow(max(0.0, -q.y - 2.0), 2.0) + 0.0035 * q.x * q.x * smoothstep(12.0, -12.0, q.y) + 0.10 * noise(vec3(q.xy * 0.22, 1.0)); q.z -= curl; add(r, box(q, vec3(10.6, 12.0, 0.035), 0.01) * 0.8, 45.0);
      vec3 t = p - vec3(5.0, 23.2, 1.55); add(r, smin(length((t - vec3(0, 0, 0.75)) * vec3(1, 1, 1.25)) - 0.46, ext(length(t.xy) - 0.40, t.z - 0.1, 0.16, 0.08), 0.35) * 0.7, 35.0); }
vec2 map(vec3 p) {
#if SCREEN == 9
    if (only > 0) {
        vec2 r = vec2(1e3, 0.0);
        if (only == 7) note(r, p);
        else if (only == 8) { if (p.x < 17.7 && abs(p.y + 4.7) < 3.4) r = bay(p, 0.0); else r.x = max(0.3, max(p.x - 17.7, abs(p.y + 4.7) - 3.4)); }
        else if (only == 9) r = vec2(box(p - vec3(-22.2 + 9.5 * 39.6 / 19.0, -6.05, 0.55), vec3(0.92, 1.22, 0.42), 0.13), 46.5);
        else if (only == 10) r = vec2(game(p, GP[0].xyz, GP[0].w), 7.0);
#if THING > 10
        else if (only > 10) r = extra(p);
#endif
        else if (only > 1) r = things(p);
        return r;
    }
#endif
    vec2 r = vec2(p.z + 24.0, 3.0);
#if ROOM == 1
    { float g = abs(mod(p.x + 1.9, 3.8) - 1.9); r.x += 0.16 * (1.0 - smoothstep(0.0, 0.16, g)); }
#elif ROOM == 2
    { float g = abs(mod(p.y + 3.4, 6.8) - 3.4); r.x += 0.3 * (1.0 - smoothstep(0.0, 0.16, g)); }
#endif
    if (p.x > -24.0) {
        float n = floor((p.y + 9.1) / PITCH); vec3 q = p; q.y -= n * PITCH;
        vec2 a = bay(q, n); if (q.y > 6.0) { q.y -= PITCH; vec2 b = bay(q, n + 1.0); if (b.x < a.x) a = b; }
        if (a.x < r.x) r = a;
        for (int k = 0; k < 4; k++) if (GP[k].y < 100.0) add(r, game(p, GP[k].xyz, GP[k].w), 7.0 + float(k) * 0.1);
#if THING > 10
        { vec2 t = extra(p); if (t.x < r.x) r = t; }
#else
        if (SCREEN != 8 && p.x > THINGS && p.y > -1.0) { vec2 t = things(p); if (t.x < r.x) r = t; }
        else if (SCREEN != 8 && p.y > -1.0) add(r, max(THINGS + 0.4 - p.x, 0.4), 0.0);
#endif
    }
    add(r, box(p - vec3(-23.4, 7.0, -11.8), vec3(0.80, 60.0, 13.0), 0.22), 2.0);
    { float y = mod(p.y - 7.5 + 2.8, 5.6) - 2.8; float d = box(p - vec3(-31.0, 7.0, -11.6), vec3(7.0, 60.0, 12.0), 0.05);
      add(r, smax(d, -max(box2(vec2(p.x + 28.65, y), vec2(4.15, 2.45), 0.12), -6.5 - p.z), 0.08), 5.5); }
#if SCREEN == 4 || THING == 7
    note(r, p);
#endif
    // The lamp, on its arm.
    float near = length(p - vec3(-15.9, 22.7, 8.0)) - 12.0;
    if (unlamped) {} else if (near > 1.0) add(r, near, 8.0); else {
        vec3 l = lampLocal(p); float rad = 4.0 + 0.36 * l.x;
        add(r, max(abs((l.y - rad) * 0.940) - 0.05, abs(l.x - 5.25) - 5.25), 8.0);
        add(r, max(abs((l.y - rad) * 0.940) - 0.10, min(abs(l.x - 0.15), abs(l.x - 10.35)) - 0.17), 8.2);
        add(r, length(p - LT - LD * BULB) - 1.3, 9.0);
        add(r, max(l.y - 0.7, abs(l.x - 5.0) - 1.9), 6.0);
        add(r, min(seg3(p, LT - LD * 0.6, LT + LD * 4.0) - 0.25, seg3(p, LT + LD * 0.2, LT + LD * 0.2 + vec3(3.9, 0.85, 0)) - 0.1), 6.0);
        add(r, min(seg3(p, LT - LD * 0.6, vec3(-23.4, 26.0, 1.6)) - 0.32, box(p - vec3(-23.4, 25.6, 1.4), vec3(0.6, 2.2, 0.25), 0.18)), 6.0);
        vec3 c = p - vec3(-13.3, 0.0, 11.2); float bead = length(vec3(c.x, mod(c.y, 0.34) - 0.17, c.z)) - 0.105; add(r, max(bead, max(c.y - 19.0, 13.4 - c.y)), 6.0); add(r, length(c - vec3(0, 13.1, 0)) - 0.42, 6.0);
    }
    return r;
}
// ---- wood ----
// p runs along the grain in x. Each board is its own, by its number.
vec3 wood(vec3 p, float board, out float relief) {
    p += vec3(hash1(board) * 90.0, hash1(board + 5.0) * 17.0, hash1(board + 9.0) * 17.0);
    vec3 w = vec3(p.x * 0.045, p.y * 0.42, p.z * 0.42);
    float r = p.y * 0.55 + p.z * 0.32 + 3.2 * fbm(w) + 0.5 * noise(vec3(p.x * 0.2, p.y * 1.5, p.z * 1.5));
#if ROOM == 2
    float knot = 0.0;
    for (int i = -1; i <= 1; i++) { float cell = floor(p.x / 13.0) + float(i); vec3 k = vec3((cell + 0.2 + 0.6 * hash1(cell + board)) * 13.0, 0, 0);
        vec2 e = vec2(p.x - k.x, (p.y - (hash1(cell * 3.0 + board) - 0.5) * 2.6 - hash1(board + 5.0) * 17.0) * 1.5 + p.z * 0.02 - hash1(board + 9.0) * 0.34); e.x *= 0.62; float l = length(e);
        r += 3.4 * exp(-l * l * 0.9); knot = max(knot, 1.0 - smoothstep(0.30, 0.62, l + 0.1 * noise(p * 3.0))); }
#endif
    float ring = fract(r * 1.7), late = smoothstep(0.35, 0.93, ring) * (1.0 - smoothstep(0.93, 1.0, ring));
    float fibre = noise(vec3(p.x * 0.9, p.y * 17.0, p.z * 17.0)), pore = smoothstep(0.70, 0.86, noise(vec3(p.x * 2.4, p.y * 30.0, p.z * 30.0)));
    vec3 c = mix(PALE, DARK, late * 0.62 + 0.22 * fibre);
    c *= 0.84 + 0.32 * fbm(vec3(p.x * 0.09, p.y * 0.3, p.z * 0.3) + 20.0); c *= 1.0 - 0.34 * pore; c *= 0.88 + 0.24 * hash1(board + 2.0);
#if ROOM == 2
    c = mix(c, vec3(0.030, 0.011, 0.005), knot * 0.85);
#endif
    relief = 0.5 * fibre - pore - 0.3 * late; return c;
}
void timber(vec3 p, vec3 along, float board, inout vec3 n, inout Mat m) { float h, a, b; m.col = wood(along, board, h); m.rough = 0.38; m.f0 = 0.04;
    vec3 t; wood(along + vec3(0, 0.02, 0.02), board, a); n = normalize(n + (n.y > 0.5 ? vec3(0, 0, 1) : vec3(0, 1, 0)) * (h - a) * 0.05); }
void coat(vec3 p, vec3 c, inout vec3 n, inout Mat m) { m.col = c * (0.93 + 0.12 * fbm(p * 0.6)); m.rough = 0.5; n = normalize(n + 0.030 * (vec3(noise(p * vec3(1.2, 9.0, 9.0)), noise(p * vec3(9.0, 1.2, 9.0) + 5.0), noise(p * 9.0 + 9.0)) - 0.5)); }
vec4 print(vec2 uv, vec4 at) { return textureLod(T, vec2(at.x + uv.x * at.z, at.y + (1.0 - uv.y) * at.w), 0.0); }
void paint(float id, vec3 p, inout vec3 n, inout Mat m) {
#if THING > 10
    if (id > 49.5) { dress(id, p, n, m); return; }
#endif
    float bn = floor((p.y + 9.1) / PITCH), ly = p.y - bn * PITCH; if (ly > 21.5) { bn += 1.0; ly -= PITCH; }
    if (id < 1.5) { timber(p, p, 10.0 + bn * 3.0 + (ly < -5.0 ? 1.0 : 0.0), n, m);
        // Years of hands and boxes: paler along the front edge.
        float worn = (1.0 - smoothstep(0.0, 0.9, abs(p.z - 0.35) + abs(min(ly, 0.0)) * 0.7)) * (0.35 + 0.9 * noise(p * vec3(0.5, 3.0, 3.0))); m.col = mix(m.col, PALE * 1.25, clamp(worn, 0.0, 1.0) * 0.42); m.rough = mix(m.rough, 0.26, step(0.7, n.y)); }
    else if (id < 2.5) {
#if ROOM == 1
        coat(p, WALL, n, m);
#else
        timber(p, p.yxz, 40.0, n, m);
#endif
    } else if (id < 3.5) {
#if ROOM == 2
        timber(p, p, 60.0 + floor((p.y + 3.4 + 3.4) / 6.8), n, m); m.col *= 0.92; m.rough = 0.55;
#elif ROOM == 1
        coat(p, WALL, n, m);
#else
        m.col = WALL * (0.92 + 0.14 * fbm(p * 0.35)); m.rough = 0.85; m.f0 = 0.025; n = normalize(n + 0.10 * (vec3(noise(p * 2.3), noise(p * 2.3 + 9.0), 0.5) - 0.5));
#endif
    } else if (id < 4.5) {
        float which = p.x < -11.6 ? 0.0 : p.x < 17.6 ? 1.0 : 2.0;
#if ROOM == 1
        coat(p, WALL, n, m);
#else
        timber(p, p * vec3(1.0, 1.0, 1.0), 20.0 + bn * 5.0 + which, n, m);
#endif
    } else if (id < 5.2) { m.col = vec3(0.02); }
    else if (id < 5.8) {
#if ROOM == 1
        coat(p, WALL, n, m); if (p.z < -0.1) { timber(p, p.zxy, 44.0, n, m); }
#else
        timber(p, abs(n.z) > 0.5 && p.z > -1.0 ? p.yxz : p.zxy, 41.0 + (p.z > -1.0 ? 0.0 : floor((p.y - 4.7) / 5.6)), n, m);
#endif
    } else if (id < 6.5) { m.metal = 1.0; m.col = mix(vec3(0.72, 0.47, 0.19), vec3(0.40, 0.24, 0.10), 0.75 * smoothstep(0.42, 0.72, fbm(p * 1.3))); m.rough = 0.27 + 0.2 * noise(p * 3.0); }
    else if (id < 7.95) {
        int k = int((id - 7.0) * 10.0 + 0.5); vec3 c = GP[k].xyz; float yaw = GP[k].w;
        vec3 q = p - c; q.xz = rot(yaw) * q.xz; vec3 ln = n; ln.xz = rot(yaw) * ln.xz;
        m.rough = 0.16; m.f0 = 0.045; vec2 uv;
        if ((SCREEN == 2 || THING == 10) && k == 0 && ln.z > 0.6) {
            // The back of the case: a filing card under the clear sleeve.
            vec2 a = abs(q.xy) - vec2(6.15, 8.95); float in_ = max(a.x, a.y);
            if (in_ < 0.0) { m.col = vec3(0.80, 0.70, 0.52) * (0.93 + 0.12 * fbm(p * 1.4)); float row = abs(fract((q.y + 0.2) / 1.28) - 0.5); if (q.y < 5.1 && q.y > -8.4 && row > 0.482) m.col = mix(m.col, vec3(0.30, 0.42, 0.55), 0.38); if (abs(q.x + 5.0) < 0.028) m.col = mix(m.col, vec3(0.60, 0.12, 0.10), 0.6); m.rough = 0.42; m.f0 = 0.03; }
            else { m.col = vec3(0.012) * (1.0 + smoothstep(0.12, 0.0, in_)); m.rough = 0.3; }
        } else if (ln.z > 0.6) { uv = clamp((q.xy + vec2(6.75, 9.5)) / vec2(13.5, 19.0), 0.0, 1.0); m.col = pow(textureLod(C, vec2((float(k) + uv.x) / 5.0, 1.0 - uv.y), 0.0).rgb, vec3(2.2)); }
        else if (ln.x < -0.6) { uv = clamp(vec2((q.z + 0.72) / 1.44, (q.y + 9.5) / 19.0), 0.0, 1.0); m.col = pow(textureLod(S, vec2((float(k) + uv.x) / 4.0, 1.0 - uv.y), 0.0).rgb, vec3(2.2)); }
        else { m.col = k == 3 ? vec3(0.8) : vec3(0.012); m.rough = 0.3; }
        // A case has a clear sleeve, never quite flat.
        n = normalize(n + 0.012 * (vec3(noise(p * 0.55), noise(p * 0.55 + 4.0), 0.5) - 0.5));
    } else if (id < 8.5) {
        vec3 l = lampLocal(p); float inside = step(l.y, 4.0 + 0.36 * l.x), weave = noise(p * vec3(7.0, 30.0, 7.0)) * 0.5 + noise(p * vec3(30.0, 7.0, 30.0)) * 0.5; m.rough = 0.9; m.f0 = 0.02; m.col = SHADE * (0.72 + 0.4 * weave);
        if (id > 8.1) m.col *= 0.45; float hot = exp(-0.030 * (l.x - BULB) * (l.x - BULB));
        if (inside < 0.5 || id > 8.1) m.emit = SHADE * SHADE * vec3(1.0, 0.70, 0.40) * (0.70 + 0.6 * weave) * (0.20 + 0.75 * hot) * (id > 8.1 ? 0.35 : 1.0); else m.emit = vec3(1.0, 0.70, 0.40) * 1.5 * hot;
    } else if (id < 9.5) m.emit = vec3(1.0, 0.70, 0.38) * 16.0;
    else if (id < 10.5) {
        bool small = p.x > 17.6; vec2 half_ = small ? vec2(3.75, 1.25) : vec2(9.2, 1.75); vec2 uv = (vec2(p.x - (small ? 23.4 : 3.0), ly + 4.7) / half_) * 0.5 + 0.5;
        float row = bn > 0.5 ? 1.0 : 0.0; vec4 a = small ? vec4(0.0, 0.5 + row * 0.18, 0.5, 0.5 * 0.3333) : vec4(0.0, row * 0.2, 1.0, 0.19);
        m.col = pow(print(clamp(uv, 0.0, 1.0), a).rgb, vec3(2.2)); m.rough = 0.8; m.f0 = 0.03;
    } else if (id < 11.5) { vec2 uv = vec2(p.x - 30.2, ly + 4.7) / 4.2 + 0.5; m.col = pow(print(clamp(uv, 0.0, 1.0), vec4(0.55, 0.5, 0.4, 0.4)).rgb, vec3(2.2)); m.rough = 0.12; }
    else if (id < 12.5) { m.col = vec3(0.50, 0.175, 0.075) * (0.75 + 0.45 * fbm(p * 1.2)); m.col = mix(m.col, vec3(0.62, 0.50, 0.40), 0.35 * smoothstep(0.55, 0.75, fbm(p * 0.8 + 3.0))); m.rough = 0.85; }
    else if (id < 13.5) { m.col = mix(vec3(0.045, 0.125, 0.030), vec3(0.150, 0.270, 0.065), noise(p * vec3(0.7, 1.3, 0.7))) ; m.rough = 0.36; }
    else if (id < 14.5) { m.col = vec3(0.035, 0.022, 0.014); m.rough = 1.0; }
    else if (id < 15.5) { float y = p.y - 4.6;
#if ROOM == 2
        m.col = mix(vec3(0.30, 0.055, 0.030), vec3(0.75, 0.68, 0.56), smoothstep(3.15, 3.3, y + 0.25 * noise(p * vec3(1.6, 0.4, 1.6)))); 
#else
        m.col = mix(vec3(0.115, 0.215, 0.235), vec3(0.72, 0.64, 0.50), smoothstep(2.5, 2.75, y + 0.9 * noise(p * vec3(1.3, 0.4, 1.3))));
#endif
        m.rough = 0.14; m.f0 = 0.05; }
    else if (id < 16.05) { m.col = vec3(0.115, 0.030, 0.026); m.rough = 0.7; }
    else if (id < 16.15) { m.col = vec3(0.040, 0.085, 0.080); m.rough = 0.7; }
    else if (id < 16.5) { m.col = vec3(0.42, 0.255, 0.085); m.rough = 0.7; }
    else if (id < 17.5) { m.col = vec3(0.035, 0.014, 0.006); m.rough = 0.08; }
    else if (id > 45.5) { vec2 t = vec2(p.x + 22.2, -2.0 - p.y), s = vec2(39.6 / 19.0, 2.7), k = clamp(floor(t / s), vec2(0), vec2(18, 1)); float h3; vec3 w = wood(p * vec3(1, 1.6, 1.6), 200.0 + k.x + k.y * 19.0, h3); m.col = mix(w / max(PALE, vec3(0.01)) * vec3(0.62, 0.43, 0.24), vec3(0.80, 0.63, 0.40), id > 46.2 ? 0.55 : 0.0); m.rough = 0.42; }
    else if (id > 44.5) { m.col = vec3(0.80, 0.71, 0.54) * (0.93 + 0.12 * fbm(p * 0.9)); m.col = mix(m.col, m.col * vec3(0.86, 0.80, 0.70), smoothstep(0.02, 0.0, abs(p.y - 12.3)) * 0.7 + smoothstep(0.02, 0.0, abs(p.x - 5.0)) * 0.5); m.rough = 0.9; m.f0 = 0.02; }
    else if (id > 42.5) { vec3 q = p - CAT; float st = smoothstep(0.30, 0.34, abs(fract(q.x / 7.4 + 0.1) - 0.5)); m.col = mix(WOOL, WOOL * 0.35 + vec3(0.42, 0.36, 0.27), st * 0.75) * (0.75 + 0.4 * noise(p * 9.0)); m.rough = 1.0; m.f0 = 0.015; }
    else if (id > 29.5 && id < 30.3) { float h2; m.col = wood(p, 77.0, h2) / max(PALE, vec3(0.01)) * vec3(0.27, 0.115, 0.045); m.rough = 0.24; m.f0 = 0.05; }
    else if (id > 30.3 && id < 30.8) { m.col = vec3(0.60, 0.50, 0.34); m.rough = 0.5; }
    else if (id > 30.8 && id < 31.5) { float t = 0.5 + 0.5 * sin(p.x * 20.0) * sin(p.y * 20.0); m.col = mix(vec3(0.20, 0.135, 0.070), vec3(0.44, 0.33, 0.19), t); m.rough = 0.95; }
    else if (id > 31.5 && id < 32.5) { vec2 c = p.xy - vec2(RADX + 4.15, 5.65 + 1.75); float a = atan(c.x, c.y), l = length(c), tick = step(abs(fract(a * 6.0) - 0.5), 0.09) * step(1.25, l) * step(l, 1.55) * step(abs(a), 2.3), needle = step(abs(dot(c, vec2(0.80, -0.60))), 0.05) * step(0.0, dot(c, vec2(0.60, 0.80))) * step(l, 1.45);
        m.col = mix(vec3(0.85, 0.66, 0.36), vec3(0.06, 0.03, 0.015), max(tick, needle)); m.emit = m.col * vec3(1.0, 0.62, 0.26) * (SCREEN == 9 ? 0.0 : 0.34) * (1.0 - 0.22 * l); m.rough = 0.1; m.col *= 0.7; }
    else if (id > 32.5 && id < 33.5) { vec3 q = padLocal(p); m.col = vec3(0.56, 0.545, 0.50); m.rough = 0.42; if (q.z > 0.6) { float f = box2(q.xy - vec2(0, -0.25), vec2(5.55, 2.0), 0.15); if (f < 0.0) { m.col = vec3(0.018); if (abs(q.x + 0.42) < 1.55 && (abs(q.y - 0.95) < 0.24 || abs(q.y - 0.25) < 0.24 || abs(q.y + 0.35) < 0.18 || abs(q.y + 1.0) < 0.42 || abs(q.y + 1.85) < 0.24)) m.col = vec3(0.30, 0.295, 0.28); if (box2(q.xy - vec2(3.55, -0.85), vec2(1.85, 0.86), 0.1) < 0.0) m.col = vec3(0.52, 0.51, 0.47); if (abs(q.x - 3.6) < 1.5 && abs(q.y - 0.85) < 0.20) m.col = vec3(0.40, 0.02, 0.02); } } }
    else if (id > 33.5 && id < 34.5) { m.col = vec3(0.022); m.rough = 0.4; }
    else if (id > 34.5 && id < 35.5) { m.col = vec3(0.50, 0.020, 0.018); m.rough = 0.2; }
    else if (id < 19.5) { m.col = vec3(0.72, 0.60, 0.42) * (0.75 + 0.3 * noise(vec3(p.x, p.y * 45.0, p.z))); m.rough = 0.9; }
}
vec3 normalAt(vec3 p) { const float e = 0.008; const vec2 k = vec2(1, -1); return normalize(k.xyy * map(p + k.xyy * e).x + k.yyx * map(p + k.yyx * e).x + k.yxy * map(p + k.yxy * e).x + k.xxx * map(p + k.xxx * e).x); }
const vec3 LO = vec3(-38.5, -23, -24.4), HI = vec3(SCREEN == 8 ? 96.0 : 49.0, 32.5, HELD || THING == 10 ? 27.0 : 17.5);
// The little consoles are pictures standing in their holes.
float stand(vec3 o, vec3 d, float far, out vec4 c) { c = vec4(0);
#if BARE
    return -1.0;
#endif 
#if SCREEN == 6
    // The console the game goes into: Nook's own picture of it.
    { float t2 = (-6.0 - o.z) / d.z; if (t2 > 0.003 && t2 < far) { vec3 p = o + d * t2; vec2 uv = (p.xy - vec2(-5.0, -0.75)) / vec2(17.6, 25.02); if (all(greaterThan(uv, vec2(0))) && all(lessThan(uv, vec2(1)))) { c = textureLod(C, vec2((4.0 + uv.x) / 5.0, 1.0 - uv.y), 0.0); if (c.a > 0.5) return t2; } } }
#endif
    float t = (-1.6 - o.z) / d.z; if (t < 0.003 || t > far) return -1.0; vec3 p = o + d * t; if (p.x < -32.8 || p.x > -24.5) return -1.0;
    float i = floor((7.5 + 2.8 - p.y) / 5.6) + 4.0; if (i < 0.0 || i > 14.5 || (SCREEN == 6 && i == 4.0)) return -1.0; vec2 uv = vec2((p.x + 28.65) / 7.1 + 0.5, (p.y - (7.5 - 5.6 * (i - 4.0) - 2.42)) / 7.1); if (any(lessThan(uv, vec2(0))) || any(greaterThan(uv, vec2(1)))) return -1.0;
    c = textureLod(K, (vec2(mod(i, 4.0), floor(i / 4.0)) + vec2(uv.x, 1.0 - uv.y)) / 4.0, 0.0); return c.a > 0.5 ? t : -1.0; }
float march(vec3 o, vec3 d, float far, int steps) { vec3 i = 1.0 / d, a = (LO - o) * i, b = (HI - o) * i, l = min(a, b), h = max(a, b); float t = max(max(l.x, l.y), max(l.z, 0.0)); far = min(far, min(h.x, min(h.y, h.z))); if (t > far) return -1.0;
    for (int k = 0; k < steps; k++) { float s = map(o + d * t).x; if (s < 0.0016) return t; t += s * 0.9; if (t > far) return -1.0; } return t; }
bool clear_(vec3 o, vec3 d, float far) { vec4 c; return march(o, d, far, 110) < 0.0 && stand(o, d, far, c) < 0.0 && hitCat(o, d, far, true) < 0.0; }
void basis(vec3 n, out vec3 t, out vec3 b) { t = normalize(abs(n.y) < 0.9 ? cross(n, vec3(0, 1, 0)) : cross(n, vec3(1, 0, 0))); b = cross(n, t); }
vec3 about(vec3 n, float c, float a) { vec3 t, b; basis(n, t, b); float s = sqrt(max(0.0, 1.0 - c * c)); return normalize(t * cos(a) * s + b * sin(a) * s + n * c); }
const vec3 WINDOW = vec3(-90, 75, 120), FIRE = vec3(70, -26, 95);
vec3 L[4];
#if SCREEN == 5
float film(vec3 p) {
    vec3 q = p - GP[2].xyz; q.xz = rot(GP[2].w) * q.xz; float far = box(q - vec3(0, 0, 2.0), vec3(8.2, 11.0, 5.4), 0.1); if (far > 0.8) return far;
    float tear = 3.6 + 0.16 * q.x + 0.7 * sin(q.x * 0.8 + 0.6) + 0.35 * sin(q.x * 2.7) + 0.5 * noise(vec3(q.x * 2.2, 3.0, 0.0));
    float crease = abs(noise(vec3(q.x * 0.62 + q.y * 0.20, q.y * 0.13 - q.x * 0.08, q.z * 0.3)) - 0.5) + 0.30 * abs(noise(vec3(q.x * 1.5 - q.y * 0.3, q.y * 0.32, q.z * 0.5) + 5.0) - 0.5);
    float s = max(abs(box(q, vec3(6.84, 9.6, 0.82), 0.12) - 0.06 - 0.55 * crease * smoothstep(-7.5, 3.5, q.y)) - 0.012, q.y - tear);
    vec3 w = q + vec3(0.5 * (noise(q * 0.45) - 0.5), 0.0, 0.0); w.z += 1.9 * (crease - 0.3) + 0.5 * sin(q.x * 0.55 + q.y * 0.25);
    float R = 2.1, len = 7.6 + 1.2 * sin(q.x * 0.7 + 1.0) + 0.6 * noise(vec3(q.x * 1.8, 0, 0)); vec2 c = vec2(w.y - tear, w.z - 0.85 - R);
    float f = c.x > 0.0 ? abs(length(c) - R) : max(abs(c.y - R), -c.x - len); f = max(f - 0.012, abs(w.x) - 6.8);
    return min(s, f) * 0.42;
}
vec3 filmN(vec3 p) { const float e = 0.012; const vec2 k = vec2(1, -1); return normalize(k.xyy * film(p + k.xyy * e) + k.yyx * film(p + k.yyx * e) + k.yxy * film(p + k.yxy * e) + k.xxx * film(p + k.xxx * e)); }
float filmHit(vec3 o, vec3 d, float far) { float t = 0.0; for (int k = 0; k < 170; k++) { float s = film(o + d * t); if (s < 0.002) return t; t += s; if (t > far) return -1.0; } return -1.0; }
#endif
void trace(vec3 o, vec3 d) {
    vec3 thr = vec3(1); bool direct = true, shone = false;
#if SCREEN == 5
    { float far = march(o, d, 400.0, 300); if (far < 0.0) far = 120.0;
      for (int k = 0; k < 6; k++) { float t = filmHit(o, d, far); if (t < 0.0) break; vec3 p = o + d * t, n = filmN(p); if (dot(n, d) > 0.0) n = -n; float nv = max(-dot(n, d), 0.02), F = 0.08 + 0.8 * pow(1.0 - nv, 5.0), ps = max(F, 0.35);
          if (rnd() < ps) { thr *= F / ps; d = reflect(d, normalize(n + 0.03 * (vec3(rnd(), rnd(), rnd()) - 0.5))); o = p + n * 0.05; shone = true; break; }
          thr *= (1.0 - F) / (1.0 - ps) * vec3(0.975, 0.98, 0.985); float on = 0.07 / nv; o = p + d * min(on, 0.6); far -= t + min(on, 0.6); if (far <= 0.0) break; } }
#endif
    only = THING; unlamped = NOLAMP;
    for (int b = 0; b < 6; b++) {
        float t = march(o, d, 400.0, b == 0 ? 300 : 130), fur = hitCat(o, d, t < 0.0 ? 400.0 : t, false); if (fur > 0.0) t = fur; vec4 pic; float s = stand(o, d, t < 0.0 ? 400.0 : t, pic);
        if (t < 0.0 && s < 0.0) {
            if (only > 0) return;
            vec3 e = o + d * 60.0; float open = d.z > 0.0 ? 1.0 : 0.12; L[0] += thr * open * mix(0.75, 1.1, smoothstep(-0.4, 0.7, d.y));
            if (shone && b == 0) { L[1] += thr * vec3(1.0, 0.74, 0.46) * (22.0 * smoothstep(0.90, 0.985, dot(d, normalize(vec3(-24, 26, 30)))) + 5.0 * smoothstep(0.86, 0.97, dot(d, normalize(vec3(-60, 34, 4)))) + 3.0 * smoothstep(0.88, 0.97, dot(d, normalize(vec3(50, 40, 20))))); L[0] += thr * 1.6 * smoothstep(0.90, 0.96, dot(d, normalize(vec3(40, 18, 60)))); }
            if (direct && (b > 0 || shone) && d.z > 0.0) { L[2] += thr * vec3(9.0) * smoothstep(0.955, 0.975, dot(d, normalize(WINDOW))); L[3] += thr * vec3(7.0) * smoothstep(0.95, 0.985, dot(d, normalize(FIRE))); }
            return;
        }
        vec3 p, n; Mat m = Mat(vec3(0.5), 0.6, 0.04, 0.0, vec3(0));
        if (s > 0.0) { p = o + d * s; n = vec3(0, 0, 1); m.col = pow(pic.rgb, vec3(2.2)); }
        else if (fur > 0.0) { p = o + d * t; catCoat(d, n, m); }
        else { p = o + d * t; n = normalAt(p); paint(map(p).y, p, n, m); }
        only = 0; unlamped = false;
        if (dot(n, d) > -0.02) n = normalize(n - d * (dot(n, d) + 0.02));
        if (direct || b < 2) L[1] += thr * min(m.emit, b == 0 ? vec3(9) : vec3(1.6));
        if (m.emit.r > 8.0) return;
        float nv = clamp(-dot(n, d), 0.0, 1.0); vec3 f = mix(vec3(m.f0), m.col, m.metal); f += (max(vec3(1.0 - m.rough), f) - f) * pow(1.0 - nv, 5.0);
        float ps = clamp(max(f.r, max(f.g, f.b)), 0.10, m.metal > 0.5 ? 0.97 : 0.8); vec3 from = p + n * 0.012;
        if (rnd() < ps) { float a = m.rough * m.rough, u = rnd(), c = sqrt((1.0 - u) / (1.0 + (a * a - 1.0) * u)); vec3 h = about(n, c, 2.0 * PI * rnd()); d = reflect(d, h); if (dot(d, n) <= 0.0) return; thr *= f / ps; direct = true; }
        else {
            thr *= m.col * (1.0 - m.metal) * (1.0 - f) / (1.0 - ps);
            int i = int(rnd() * 4.0); vec3 at, jit = vec3(rnd(), rnd(), rnd()) - 0.5;
            if (i == 0) at = LT + LD * BULB + normalize(jit + 1e-4) * 1.3; else if (i == 1) at = vec3(-20, 34, 44) + jit * (BARE ? vec3(22, 18, 12) : vec3(7.0)); else if (i == 2) at = WINDOW + jit * (BARE ? vec3(130, 110, 50) : vec3(50, 50, 10)); else at = FIRE + jit * (BARE ? vec3(120, 70, 30) : vec3(46, 24, 10));
            vec3 w = at - from; float far = length(w); w /= far; float c = dot(w, n);
            if (c > 0.0 && clear_(from, w, far - (i == 0 ? 1.35 : 0.0))) {
                if (i == 0) L[1] += min(thr * vec3(1.0, 0.70, 0.40) * c * 4.0 * 230.0 / (far * far), vec3(b == 0 ? 6.0 : 2.0)); else if (i == 1) L[1] += thr * vec3(1.0, 0.72, 0.43) * c * 4.0 * 1500.0 / (far * far) * smoothstep(0.90, 0.985, dot(-w, normalize(AIM)));
                else if (i == 2) L[2] += thr * c * 4.0; else L[3] += thr * c * 4.0; }
            d = about(n, sqrt(rnd()), 2.0 * PI * rnd()); direct = false;
        }
        o = from; if (b > 2) { float q = clamp(max(thr.r, max(thr.g, thr.b)), 0.05, 1.0); if (rnd() > q) return; thr /= q; }
    }
}
vec4 safe(vec3 c) { return any(isnan(c)) || any(isinf(c)) ? vec4(0, 0, 0, 1) : vec4(min(c, vec3(9)), 1); }
uniform int uAux;
void main() {
    ivec2 px = ivec2(gl_FragCoord.xy); seed = uint(px.x) * 1973u + uint(px.y) * 9277u + uFrame * 26699u + 1u; pcg(); seed ^= uFrame * 2654435769u; pcg();
    fuzz = rnd();
    vec2 j = vec2(rnd() + rnd(), rnd() + rnd()) * 0.75 - 0.25, s = (gl_FragCoord.xy - 0.5 + j) / uRes;
    // The picture is the plane z = 0: 1600 by 1000 at 24 to the centimetre. The eye is a little above the shelf.
    vec3 eye = vec3(0, 12.5, 96), to = vec3(BARE ? s.x * 100.0 - 33.3333 : (s.x - 0.5) * 66.6667, 7.5 + (s.y - 0.5) * 41.6667, 0);
    float a = 2.0 * PI * rnd(), r = LENS * sqrt(rnd()); vec3 from = eye + vec3(cos(a) * r, sin(a) * r, 0), focus = eye + (to - eye) * (HELD ? (96.0 - FOCUS) / 96.0 : 1.012);
    vec3 d = normalize(focus - from);
    if (uAux == 1) { only = THING; unlamped = NOLAMP; vec4 pic; float t = march(from, d, 400.0, 300), fur = hitCat(from, d, t < 0.0 ? 400.0 : t, false); 
#if THING == 1
        // Not the part of it that has sunk into the blanket.
        only = 2; float under = march(from, d, 400.0, 300); only = 1; if (under > 0.0 && under < fur) fur = -1.0;
#endif
        if (fur > 0.0) t = fur; float k = stand(from, d, t < 0.0 ? 400.0 : t, pic); Mat m = Mat(vec3(0.5), 0.6, 0.04, 0.0, vec3(0)); vec3 n = vec3(0, 0, 1), p = from + d * (k > 0.0 ? k : t), mask = vec3(0);
        if (k > 0.0) m.col = pow(pic.rgb, vec3(2.2)); else if (fur > 0.0) catCoat(d, n, m); else if (t > 0.0) { float id = map(p).y; n = normalAt(p); paint(id, p, n, m); mask = vec3((id > 7.99 && id < 9.5) || (id > 5.99 && id < 6.5 && (p.z > 1.75 || (p.x < -22.4 && p.y > 20.0))) ? 1.0 : 0.0, p.x < -22.55 ? 1.0 : 0.0, 0.0); if (mask.x > 0.5) mask.y = 0.0; if (m.emit.r > 0.0) m.col = vec3(1); }
        if (SCREEN == 9) { mask = vec3(k > 0.0 || fur > 0.0 || t > 0.0 ? 1.0 : 0.0); if (mask.x < 0.5) { m.col = vec3(0); p = from + d * 96.0; } }
#if SCREEN == 5
        { float f = filmHit(from, d, 120.0); if (f > 0.0 && f < length(p - from)) n = filmN(from + d * f); if (dot(n, d) > 0.0) n = -n; }
#endif
        o0 = vec4(m.col, 1); o1 = vec4(n, 1); o2 = vec4(length(p - from), 0, 0, 1); o3 = vec4(mask, 1); return; }
    for (int i = 0; i < 4; i++) L[i] = vec3(0); trace(from, d);
    o0 = safe(L[0]); o1 = safe(L[1]); o2 = safe(L[2]); o3 = safe(L[3]);
}
