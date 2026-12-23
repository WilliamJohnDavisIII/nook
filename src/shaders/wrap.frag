#version 440
#extension GL_GOOGLE_include_directive : enable
// The film as it comes off: the same as it was on the box, then folds and all.
layout(location = 0) in vec3 vFilm;
layout(location = 1) in vec3 vNormal;
layout(location = 2) in vec3 vAlong;
layout(location = 3) in vec3 vState;
layout(location = 4) in vec2 vPlace;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float aspect;
    float depth;
    float tight;
    float seed;
    // The room's light on it.
    float red;
    float green;
    float blue;
};
#include "film.glsl"

// Once film has been crushed it's all little flat facets with sharp folds between.
float folds(vec2 p) {
    return 0.034 * abs(filmNoise(p * 6.0 + seed) - 0.5) + 0.0085 * abs(filmNoise(p * 15.0 - seed) - 0.5);
}

void main() {
    float loose = vState.x, solid = vState.z;
    // Torn, not cut.
    float ragged = loose * (0.0015 + 0.007 * filmNoise(vFilm.xy * 60.0));
    float inside = vState.y - ragged;
    if (solid <= 0.003 || inside < 0.0)
        discard;
    float side = step(0.5, vFilm.z);
    vec2 face = vec2(side > 0.5 ? depth : aspect, 1.0);
    vec2 slope = filmSlope(clamp(vFilm.xy, vec2(0.0), face), face, tight, seed + side * 31.0);
    if (loose > 0.0) {
        const float e = 0.0015;
        vec2 p = vFilm.xy + vec2(side * 7.0, 0.0);
        float h = folds(p);
        slope = slope * (1.0 - 0.5 * loose) + loose * vec2(folds(p + vec2(e, 0.0)) - h, folds(p + vec2(0.0, e)) - h) / e;
    }
    vec3 n = normalize(vNormal);
    vec3 t = normalize(vAlong - n * dot(vAlong, n));
    vec3 up = cross(n, t);
    n = normalize(n - t * slope.x + up * slope.y);
    if (n.z < 0.0)
        n = -n;
    float haze = 0.022 + 0.022 * loose;
    if (tight < 0.5) {
        float strip = pane(vFilm.y, 0.093, 0.0165, 0.0012);
        float rim = pane(vFilm.y, 0.0758, 0.0006, 0.0012) + pane(vFilm.y, 0.1102, 0.0006, 0.0012);
        haze += 0.05 * strip + 0.16 * rim + 0.12 * strip * loose;
    }
    // Stretched white where it tore.
    haze += loose * 0.34 * (1.0 - smoothstep(0.0, 0.007, inside));
    vec4 film = filmLook(n, vPlace, haze);
    film.rgb *= vec3(red, green, blue);
    fragColor = film * (solid * qt_Opacity);
}
