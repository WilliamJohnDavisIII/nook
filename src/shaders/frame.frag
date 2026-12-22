#version 440
// One picture out of a sheet of them, its edges melted into what's behind.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 cell;
    vec2 soft;
};
layout(binding = 1) uniform sampler2D sheet;
void main() {
    vec2 p = qt_TexCoord0, e = smoothstep(vec2(0.0), soft, min(p, 1.0 - p));
    // What moves can reach the top, so only a hair goes there.
    float top = smoothstep(0.0, 0.012, p.y);
    fragColor = texture(sheet, cell.xy + p * cell.zw) * (e.x * (p.y < 0.5 ? top : e.y) * qt_Opacity);
}
