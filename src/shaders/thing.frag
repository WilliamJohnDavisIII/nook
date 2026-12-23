#version 440
// Something kept on a shelf: rendered once in each of the room's lights, and lit again here by
// the lamp and the hour. The picture has the four lights and then the outline, one under the
// other. art/room makes them.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 ambientMix;
    vec4 lampMix;
    vec4 windowMix;
    vec4 fireMix;
    // The theme's colour for it, where it has one.
    vec4 tint;
    // For the cat: a breath, an ear and the tip of the tail, each nought to one.
    float breath;
    float ear;
    float tail;
};
layout(binding = 1) uniform sampler2D source;

vec2 texel;
vec3 sheet(vec2 at, float row) {
    // Kept off the next picture's edge.
    at = clamp(at, texel * vec2(1.0, 5.0), 1.0 - texel * vec2(1.0, 5.0));
    return texture(source, vec2(at.x, (at.y + row) / 5.0)).rgb;
}
float near(vec2 p, vec2 middle, vec2 size) {
    vec2 d = (p - middle) / size;
    return exp(-dot(d, d));
}
void main() {
    texel = 0.75 / vec2(textureSize(source, 0));
    vec2 at = qt_TexCoord0;
    if (breath + ear + tail > 0.0) {
        // Its side rises and falls, most along the back, and what it lies on stays put.
        float side = near(at, vec2(0.66, 0.42), vec2(0.24, 0.42));
        at.y += breath * 0.020 * side * smoothstep(1.0, 0.35, at.y);
        at.x -= breath * 0.004 * side * (at.x - 0.66) * 4.0;
        // The head is carried along a little.
        at.y += breath * 0.005 * near(at, vec2(0.16, 0.5), vec2(0.14, 0.4));
        // An ear, tipped from where it joins, and the end of the tail.
        at.x += ear * 0.30 * (0.36 - at.y) * near(at, vec2(0.235, 0.17), vec2(0.075, 0.17));
        at.y += tail * 0.055 * near(at, vec2(0.985, 0.66), vec2(0.075, 0.13));
    }
    float shape = sheet(at, 4.0).r;
    if (shape <= 0.004) {
        fragColor = vec4(0.0);
        return;
    }
    vec3 a = sheet(at, 0.0), l = sheet(at, 1.0), w = sheet(at, 2.0), f = sheet(at, 3.0);
    vec3 c = a * a * a * 1.6 * ambientMix.rgb + l * l * l * 4.0 * lampMix.rgb + w * w * w * 2.0 * windowMix.rgb + f * f * f * 2.5 * fireMix.rgb;
    c = c * tint.rgb / shape;
    c = mix(c, 0.55 + 0.45 * (1.0 - exp(-(c - 0.55) / 0.55)), step(0.55, c));
    c = mix(1.055 * pow(max(c, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, c * 12.92, step(c, vec3(0.0031308)));
    fragColor = vec4(clamp(c, 0.0, 1.0), 1.0) * (shape * qt_Opacity);
}
