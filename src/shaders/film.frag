#version 440
#extension GL_GOOGLE_include_directive : enable
// A face of a sealed box, with its film on.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // How much film: 0 is a bare box.
    float amount;
    // How far the box is turned, and which face this is: 0 the front, 1 the side.
    float angle;
    float side;
    float tight;
    float seed;
    // In box heights.
    vec2 face;
};
layout(binding = 1) uniform sampler2D source;
#include "film.glsl"

void main() {
    vec2 p = qt_TexCoord0 * face;
    vec2 slope = amount > 0.0 ? filmSlope(p, face, tight, seed + side * 31.0) : vec2(0.0);
    // Seen through a crease, the print shifts a little.
    vec4 print = texture(source, clamp(qt_TexCoord0 - slope * 0.010 * amount / face, vec2(0.0), vec2(1.0)));
    if (amount <= 0.0) {
        fragColor = print * qt_Opacity;
        return;
    }
    float s = sin(angle), c = cos(angle);
    vec3 along = side > 0.5 ? vec3(s, 0.0, c) : vec3(c, 0.0, -s);
    vec3 out_ = side > 0.5 ? vec3(-c, 0.0, s) : vec3(s, 0.0, c);
    vec3 n = normalize(out_ - along * slope.x + vec3(0.0, 1.0, 0.0) * slope.y);
    vec2 at = vec2((side > 0.5 ? p.x - face.x : p.x) * along.x, 0.5 - p.y);
    float haze = 0.022;
    // The strip you pull to open a case.
    if (tight < 0.5) {
        float strip = pane(p.y, 0.093, 0.0165, 0.0012);
        float rim = pane(p.y, 0.0758, 0.0006, 0.0012) + pane(p.y, 0.1102, 0.0006, 0.0012);
        haze += 0.05 * strip + 0.16 * rim;
    }
    vec4 film = filmLook(n, at, haze) * amount;
    vec3 colour = print.rgb * (1.0 - film.a) + film.rgb * print.a;
    fragColor = vec4(min(colour, vec3(print.a)), print.a) * qt_Opacity;
}
