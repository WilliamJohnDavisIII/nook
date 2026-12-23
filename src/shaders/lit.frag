#version 440
// Something standing in the room, with the room's light on it: from its near side to its far.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 near;
    vec4 far;
};
layout(binding = 1) uniform sampler2D source;
void main() {
    vec4 c = texture(source, qt_TexCoord0);
    if (c.a > 0.0) {
        vec3 light = mix(near.rgb, far.rgb, smoothstep(0.0, 1.0, qt_TexCoord0.x));
        // Dimmer towards the shelf, as the lamp is above. Not where near.a says it's lit already.
        light *= mix(1.04 - 0.16 * qt_TexCoord0.y, 1.0, near.a);
        c.rgb = min(c.rgb * pow(max(light, vec3(0.0)), vec3(1.0 / 2.2)), vec3(c.a));
    }
    fragColor = c * qt_Opacity;
}
