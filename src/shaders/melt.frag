#version 440
// Something melting away: softer as it goes, and going from its left side first, over so wide
// a stretch that there's no edge to see.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // How much is left of it, from one to nought.
    float kept;
    // How far its softness reaches at the end.
    vec2 soft;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 at = qt_TexCoord0, r = soft * (1.0 - kept);
    vec4 c = texture(source, at) * 0.2;
    for (int i = 0; i < 8; ++i) {
        float turn = float(i) * 0.7853982;
        c += texture(source, at + r * (i % 2 == 0 ? 1.0 : 0.55) * vec2(cos(turn), sin(turn))) * 0.1;
    }
    float shown = smoothstep(0.0, 1.0, clamp(kept * 1.7 - 0.7 * (1.0 - at.x), 0.0, 1.0));
    fragColor = c * (shown * qt_Opacity);
}
