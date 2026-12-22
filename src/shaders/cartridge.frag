#version 440
// A cartridge from the pictures of it turning, with this game's label printed on
// it, and cut off wherever the console stands in front.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float blend;    // from one pose to the next
    float faced;    // whether the label's towards you
    float hide;     // whether the console can cover it
    vec4 cellA;     // where the poses are in their sheet
    vec4 cellB;
    vec4 front;     // from here to the picture of what's in front
    vec4 across;    // from here to the label, as the rows of a 3 by 3
    vec4 down;
    vec4 away;
    float shade;    // how much light gets to it
    float masked;   // whether the lid can cover it as well
    vec4 cellM;     // the lid's picture in its sheet
    vec4 over;      // from here to that picture
    float rounded;  // whether the label's a disc's
};
layout(binding = 1) uniform sampler2D sheet;
layout(binding = 2) uniform sampler2D label;
layout(binding = 3) uniform sampler2D mask;
layout(binding = 4) uniform sampler2D lidMask;

vec3 linear(vec3 c) { return pow(c, vec3(2.2)); }

void main() {
    vec2 p = qt_TexCoord0;
    vec4 c = mix(texture(sheet, cellA.xy + p * cellA.zw), texture(sheet, cellB.xy + p * cellB.zw), blend);
    vec3 h = vec3(dot(across.xyz, vec3(p, 1.0)), dot(down.xyz, vec3(p, 1.0)), dot(away.xyz, vec3(p, 1.0)));
    vec2 u = h.xy / h.z;
    vec2 wide = max(fwidth(u), vec2(1e-5));
    vec2 in_ = clamp(min(u, 1.0 - u) / wide + 0.5, 0.0, 1.0);
    float on = in_.x * in_.y * faced;
    if (rounded > 0.5) {
        float r = length(u - 0.5), w = max(fwidth(r), 1e-5);
        on = clamp((0.5 - r) / w + 0.5, 0.0, 1.0) * clamp((r - 0.11) / w + 0.5, 0.0, 1.0) * faced;
    }
    if (on > 0.0 && c.a > 0.0) {
        // The label was rendered in plain white: how light that came out is how
        // light the print is. What's past white is shine, and goes on top.
        vec3 light = linear(c.rgb / c.a) / 0.8;
        vec3 print = linear(textureGrad(label, u, dFdx(u), dFdy(u)).rgb);
        vec3 lit = print * min(light, vec3(1.15)) + max(light - 0.9, 0.0) * 0.35 + 0.012;
        c.rgb = mix(c.rgb, pow(clamp(lit, 0.0, 1.0), vec3(1.0 / 2.2)) * c.a, on);
    }
    c.rgb *= shade;
    if (masked > 0.5) {
        vec2 m = over.xy + p * over.zw;
        if (m == clamp(m, 0.0, 1.0)) c *= 1.0 - texture(lidMask, cellM.xy + m * cellM.zw).r;
    }
    if (hide > 0.5) {
        vec2 m = front.xy + p * front.zw;
        if (m == clamp(m, 0.0, 1.0)) c *= 1.0 - texture(mask, m).r;
    }
    fragColor = c * qt_Opacity;
}
