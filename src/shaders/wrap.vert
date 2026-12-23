#version 440
layout(location = 0) in vec4 position;
layout(location = 1) in vec3 film;
layout(location = 2) in vec3 normal;
layout(location = 3) in vec3 along;
layout(location = 4) in vec3 state;
layout(location = 5) in vec2 place;
layout(location = 0) out vec3 vFilm;
layout(location = 1) out vec3 vNormal;
layout(location = 2) out vec3 vAlong;
layout(location = 3) out vec3 vState;
layout(location = 4) out vec2 vPlace;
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
    vFilm = film;
    vNormal = normal;
    vAlong = along;
    vState = state;
    vPlace = place;
    gl_Position = qt_Matrix * vec4(position.xy, 0.0, 1.0);
}
