// Clear film, and the room it reflects. Both the wrap standing on the shelf and the
// wrap coming off use this, so one turns into the other without a seam.
//
// Everything is measured in box heights: p.x runs along the front from the corner
// you see (below zero is the side), p.y from the top down.

float filmHash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float filmHash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float filmNoise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    return mix(mix(filmHash(i), filmHash(i + vec2(1.0, 0.0)), f.x),
               mix(filmHash(i + vec2(0.0, 1.0)), filmHash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Film shrinks hardest round a corner, and folds along the lines of the pull. d
// points into the face from the corner.
float cornerFan(vec2 d, float seed, float cells, float reach) {
    float r = length(d);
    float turn = atan(d.y, d.x) / 1.5707963 + 0.05 * (filmNoise(vec2(r * 7.0, seed)) - 0.5);
    float at = turn * cells;
    float cell = floor(at);
    float chance = filmHash(cell + seed * 7.13);
    float off = at - cell - 0.5 + (filmHash(cell * 3.1 + seed) - 0.5) * 0.4;
    float across = off * 1.5707963 / cells * r;
    float width = 0.0030 + 0.030 * r * (0.5 + chance);
    float far = reach * (0.25 + 0.75 * chance * chance);
    float along = smoothstep(0.02, 0.11, r) * (1.0 - smoothstep(far * 0.35, far, r));
    return width * exp(-across * across / (width * width)) * along * step(0.0, turn) * step(turn, 1.0);
}

// How far the film stands off the box. face is the corner-to-corner size of the side
// of the box it's on. tight is 1 for the thin film on cardboard, 0 for the crisp
// film folded round a plastic case.
float filmHeight(vec2 p, vec2 face, float tight, float seed) {
    // Slack, over the whole face.
    float h = 0.020 * filmNoise(p * vec2(3.1, 2.2) + seed) + mix(0.004, 0.007, tight) * filmNoise(p * vec2(6.0, 7.5) - seed);
    // Long faint stress lines, running more or less from corner to corner.
    float lean = 0.5 + 0.5 * filmHash(seed + 2.0);
    vec2 q = vec2(p.x * cos(lean) + p.y * sin(lean), p.y * cos(lean) - p.x * sin(lean));
    float where = smoothstep(0.42, 0.8, filmNoise(p * 2.7 + seed * 3.0));
    h += mix(0.0022, 0.0050, tight) * where * filmNoise(q * vec2(2.0, 17.0) + seed);
    // The corners.
    float reach = min(mix(0.26, 0.46, tight), face.x * 1.3);
    float fans = 0.0;
    vec2 far = face - p;
    fans += cornerFan(p, seed + 1.0, 7.0, reach) + 0.6 * cornerFan(p, seed + 11.0, 13.0, reach * 0.55);
    fans += cornerFan(vec2(far.x, p.y), seed + 2.0, 6.0, reach) + 0.6 * cornerFan(vec2(far.x, p.y), seed + 12.0, 12.0, reach * 0.55);
    fans += cornerFan(vec2(p.x, far.y), seed + 3.0, 6.0, reach) + 0.6 * cornerFan(vec2(p.x, far.y), seed + 13.0, 13.0, reach * 0.55);
    fans += cornerFan(far, seed + 4.0, 7.0, reach) + 0.6 * cornerFan(far, seed + 14.0, 12.0, reach * 0.55);
    h += fans * mix(0.09, 0.15, tight) * smoothstep(0.0, 0.3, face.x);
    // Small puckers where it goes over an edge.
    vec2 near = min(p, far);
    h += mix(0.0005, 0.0012, tight) * (filmNoise(vec2(p.x * 34.0, seed)) * exp(-near.y / 0.022)
                                      + filmNoise(vec2(p.y * 34.0, seed + 5.0)) * exp(-near.x / 0.022));
    // And it rolls over the edge itself.
    h -= 0.0014 * (exp(-near.x / 0.0045) + exp(-near.y / 0.0045));
    return h;
}

vec2 filmSlope(vec2 p, vec2 face, float tight, float seed) {
    const float e = 0.0012;
    float h = filmHeight(p, face, tight, seed);
    return vec2(filmHeight(p + vec2(e, 0.0), face, tight, seed) - h, filmHeight(p + vec2(0.0, e), face, tight, seed) - h) / e;
}

float pane(float x, float middle, float half_, float soft) {
    return smoothstep(middle - half_ - soft, middle - half_, x) - smoothstep(middle + half_, middle + half_ + soft, x);
}

// The same, for a light seen in a fold: where the film turns too fast for the screen to
// show it, the light spreads out rather than sparkling.
float lamp(float x, float middle, float half_, float soft, float blur) {
    float wide = soft + blur;
    return pane(x, middle, half_, wide) * (half_ + soft) / (half_ + wide);
}

// The room, as a mirror tilted by e would show it: a window a little to the right,
// the same window's narrow neighbour, a lamp ahead, and the ceiling. at is where on
// the screen, as near lights slide over a flat face.
float room(vec2 e, vec2 at) {
    e += at * vec2(0.34, 0.30);
    float x = e.x + 0.42 * e.y;
    float rise = smoothstep(-0.75, 0.25, e.y) * 0.6 + 0.4;
    float blur = min(fwidth(x) * 1.2, 0.6);
    float light = 0.0;
    light += 0.30 * lamp(x, 0.640, 0.036, 0.020, blur) * rise * (0.55 + 0.45 * smoothstep(0.60, 0.67, x));
    light += 0.20 * lamp(x, 0.715, 0.007, 0.008, blur) * rise;
    light += 0.28 * lamp(x, 0.085, 0.030, 0.024, blur) * rise;
    light += 0.16 * lamp(x, 0.150, 0.006, 0.008, blur) * rise;
    light += 0.30 * lamp(x, -0.42, 0.070, 0.060, blur);
    light += 0.50 * lamp(x, 1.35, 0.120, 0.100, blur);
    light += 0.34 * lamp(x, -2.0, 0.110, 0.080, blur);
    light += 0.22 * lamp(x, -1.55, 0.030, 0.030, blur);
    light += 0.22 * smoothstep(0.30, 0.55, e.y) * (1.0 - smoothstep(1.4, 2.2, e.y));
    return light;
}

// What the film itself adds, as premultiplied colour: light bounced off it, and the
// little it holds back.
vec4 filmLook(vec3 n, vec2 at, float haze) {
    n.z = max(abs(n.z), 0.12);
    vec2 e = n.xy / n.z;
    float edge = 1.0 - clamp(n.z / length(n), 0.0, 1.0);
    float shine = room(e, at) * (0.72 + 0.9 * edge);
    float veil = haze + 0.16 * edge * edge * edge;
    return vec4(vec3(1.0, 0.995, 0.98) * (shine + veil * 0.78), veil);
}
