#version 440
// The bookcase. Its light was rendered once, apart from the colour of what it falls on, so
// any theme can paint it and any hour light it. art/room has how the pictures are made.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // 1 draws only what stands in front of the games.
    float front;
    // The item's size, in the picture's own units: 2400 by 1000.
    vec2 span;
    // The theme's wood, pale and dark, and its paint.
    vec4 pale;
    vec4 dark;
    vec4 wall;
    // How much of each light there is.
    vec4 ambientMix;
    vec4 lampMix;
    vec4 windowMix;
    vec4 fireMix;
    // The small light over the console you're on.
    vec4 cubbyMix;
    // How far the bookcase has moved, in shelves, and the consoles' column in cubbyholes.
    float slide;
    float turn;
};
layout(binding = 1) uniform sampler2D parts;
layout(binding = 2) uniform sampler2D fixedColour;
layout(binding = 3) uniform sampler2D before;
layout(binding = 4) uniform sampler2D ambientLight;
layout(binding = 5) uniform sampler2D lampLight;
layout(binding = 6) uniform sampler2D windowLight;
layout(binding = 7) uniform sampler2D fireLight;
// The lamp by itself: its colour and outline, and its four lights, one under the other.
layout(binding = 8) uniform sampler2D lampShape;
layout(binding = 9) uniform sampler2D lampLit;

const vec2 SHEET = vec2(2400.0, 1000.0);
// How far apart the plain drawers are, off to the right.
const float BAY = 525.6;
// How far apart the shelves are, and the cubbyholes, and where one column ends.
const float SHELF = 748.8;
const float CUBBY = 134.4;
const float EDGE = 219.0;
// Where the face of the upright ends.
const float FACE = 261.0;
// Where the lamp's picture goes, and its bulb.
const vec4 LAMP = vec4(200.0, 0.0, 440.0, 390.0);
const vec2 BULB = vec2(400.0, 190.0);

vec3 light(sampler2D from, vec2 uv, float top) {
    vec3 v = texture(from, uv).rgb;
    return v * v * v * top;
}

// The lamp stays put while the bookcase goes by, so a board nearing it brightens and one leaving dims.
float fall(vec2 at) {
    vec2 d = (at - BULB) / 330.0;
    return 1.0 / (1.0 + dot(d, d));
}

// The bookcase as pictured, at a place on it; there's no more of it than the picture.
// seen is how far down the screen that is, and own_ the middle of its cubbyhole.
vec4 look(vec2 at, float seen, float own_) {
    vec2 uv = clamp(at / SHEET, vec2(0.0), vec2(1.0));
    float shown = 1.0;
    if (front > 0.5) {
        // Only the face of the upright. Its side goes back into the shelf, behind what stands there.
        shown = smoothstep(0.25, 0.75, texture(before, uv).g) * step(at.x, FACE);
        if (shown <= 0.0)
            return vec4(0.0);
    }
    vec3 part = texture(parts, uv).rgb, own = texture(fixedColour, uv).rgb;
    part = part * part * 1.6;
    vec3 colour = max(part.r * pale.rgb + part.g * dark.rgb + part.b * wall.rgb + own * own, vec3(0.012));
    vec3 lit = light(ambientLight, uv, 1.6) * ambientMix.rgb + light(lampLight, uv, 4.0) * lampMix.rgb * min(fall(vec2(at.x, seen)) / fall(at), 3.0)
             + light(windowLight, uv, 2.0) * windowMix.rgb + light(fireLight, uv, 2.5) * fireMix.rgb;
    // The light over the cubby you're on stays where it is; the cubbies pass under it.
    vec2 hole = clamp((vec2(99.6, 58.8) - abs(vec2(at.x - 112.4, at.y - own_))) / 6.0, 0.0, 1.0);
    float near = clamp(1.0 - (abs(seen - 500.0) - 50.0) / 40.0, 0.0, 1.0);
    lit *= 1.0 + hole.x * hole.y * near * (0.55 + 0.45 * clamp((560.0 - seen) / 120.0, 0.0, 1.0)) * cubbyMix.rgb;
    return vec4(colour * lit, 1.0) * shown;
}

// Everything on it comes round again: a shelf further down looks like this one. moved is by
// how much of a step, from nought to one, and the picture runs from one into the next.
vec4 column(vec2 at, float moved, float step_) {
    float part = moved - floor(moved);
    float y = at.y + part * step_, over = y - step_;
    // What's off the end of the picture can only come from further back.
    // And what's off the top, only from further on. Both fade in over a little way.
    float low = span.y > SHEET.y + 1.0 ? 70.0 : min(part * step_, 70.0), high = clamp((1.0 - part) * step_, 0.01, 70.0);
    float mixed = max(part * smoothstep(0.0, high, over), smoothstep(SHEET.y - max(low, 0.01), SHEET.y, y) * step(0.02, low));
    float a = step_ < 200.0 ? 500.0 + step_ * floor((y - 500.0) / step_ + 0.5) : 500.0;
    vec4 c = vec4(0.0);
    if (mixed < 1.0)
        c += (1.0 - mixed) * look(vec2(at.x, y), at.y, a);
    if (mixed > 0.0) {
        // On a tall screen it may take more than one step back.
        while (over > SHEET.y)
            over -= step_;
        c += mixed * look(vec2(at.x, over), at.y, step_ < 200.0 ? 500.0 + step_ * floor((over - 500.0) / step_ + 0.5) : 500.0);
    }
    return c;
}

vec4 lamp(vec2 at) {
    vec2 uv = (at - LAMP.xy) / LAMP.zw;
    if (uv != clamp(uv, 0.0, 1.0))
        return vec4(0.0);
    vec4 own = texture(lampShape, uv);
    if (own.a <= 0.004)
        return vec4(0.0);
    vec3 colour = own.rgb / own.a;
    // Kept off the next picture's edge.
    float edge = 3.0 / float(textureSize(lampLit, 0).y);
    vec2 row = vec2(uv.x, clamp(uv.y / 4.0, edge, 0.25 - edge));
    vec3 lit = light(lampLit, row, 1.6) * ambientMix.rgb + light(lampLit, row + vec2(0.0, 0.25), 4.0) * lampMix.rgb
             + light(lampLit, row + vec2(0.0, 0.5), 2.0) * windowMix.rgb + light(lampLit, row + vec2(0.0, 0.75), 2.5) * fireMix.rgb;
    return vec4(max(colour * colour, vec3(0.012)) * lit, 1.0) * own.a;
}

void main() {
    vec2 at = qt_TexCoord0 * span;
    // A very wide screen sees the last drawer again.
    if (at.x > SHEET.x - 8.0)
        at.x = SHEET.x - 8.0 - BAY + mod(at.x - (SHEET.x - 8.0), BAY);

    vec4 seen = at.x < EDGE ? column(at, -turn, CUBBY) : column(at, -slide, SHELF);
    if (front > 0.5) {
        vec4 shade = lamp(at);
        seen = shade + seen * (1.0 - shade.a);
    }
    if (seen.a <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }
    vec3 c = seen.rgb / seen.a;
    // Bright things roll off instead of clipping.
    c = mix(c, 0.55 + 0.45 * (1.0 - exp(-(c - 0.55) / 0.55)), step(0.55, c));
    c = mix(1.055 * pow(max(c, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, c * 12.92, step(c, vec3(0.0031308)));
    vec2 q = qt_TexCoord0 - 0.5;
    c *= 1.0 - 0.20 * clamp((q.x * q.x * 1.3 + q.y * q.y) * 2.0 - 0.15, 0.0, 1.0);
    // A grain too fine to see, so slow gradients don't step.
    c += (fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0;
    fragColor = vec4(clamp(c, 0.0, 1.0), 1.0) * (seen.a * qt_Opacity);
}
