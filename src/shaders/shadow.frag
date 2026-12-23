#version 440
// A soft shadow. The lamp is as wide as its shade, so a shadow is sharpest where a thing
// touches the shelf and melts away with distance.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // The item's size, and within it what casts the shadow: left, top, right, bottom.
    vec2 span;
    vec4 thing;
    // How soft it is at the foot, and at the top.
    float close;
    float away;
};
void main() {
    vec2 p = qt_TexCoord0 * span;
    float up = clamp((thing.w - p.y) / max(thing.w - thing.y, 1.0), 0.0, 1.0);
    float soft = mix(close, away, up);
    float across = smoothstep(thing.x - soft, thing.x + soft, p.x) * (1.0 - smoothstep(thing.z - soft, thing.z + soft, p.x));
    float down = smoothstep(thing.y - away, thing.y + away, p.y) * (1.0 - smoothstep(thing.w - close, thing.w + close, p.y));
    // Never a hard end where the item stops.
    vec2 rim = min(p, span - p) / max(close, 1.0);
    float a = across * down * mix(1.0, 0.45, up) * clamp(min(rim.x, rim.y), 0.0, 1.0);
    a += (fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0 * step(0.004, a);
    fragColor = vec4(0.0, 0.0, 0.0, clamp(a, 0.0, 1.0) * qt_Opacity);
}
