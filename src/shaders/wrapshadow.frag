#version 440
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

void main() {
    vec2 in_ = step(vec2(0.0), vPlace) * step(vPlace, vec2(1.0));
    fragColor = vec4(0.0, 0.0, 0.0, 0.13 * vState.z * in_.x * in_.y * qt_Opacity);
}
