#include <metal_stdlib>
using namespace metal;

// Distances are measured in half-note widths so the printing bends with the paper.
static float roundedBox(float2 p, float2 halfSize, float radius) {
    float2 q = abs(p) - halfSize + radius;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

static float coverage(float distance, float softness) {
    return 1.0 - smoothstep(-softness, softness, distance);
}

static half4 banknote(float2 pixel, float2 size, float t, float seed) {
    constexpr float pi = 3.14159265;
    float breeze = t * 2.0 * pi + seed;
    float2 center = mix(float2(0.16, 0.76), float2(0.92, 0.14), t);
    center.x += 0.042 * sin(breeze);
    center.y -= 0.13 * sin(pi * t) + 0.07 * sin(1.5 * breeze);

    float halfWidth = min(size.x * 0.16, 24.0) * mix(1.0, 0.54, t);
    float2 offset = (pixel - center * size) / halfWidth;
    if (dot(offset, offset) > 1.6) return half4(0.0);

    // A banknote catches the air on one end, dips, then rights itself.
    float angle = -0.32 + 0.38 * sin(1.4 * breeze);
    float c = cos(angle), s = sin(angle);
    float2 paper = float2(c * offset.x + s * offset.y, -s * offset.x + c * offset.y);
    float ripple = 2.9 * paper.x + 2.0 * breeze;
    paper.y = (paper.y - 0.13 * sin(ripple)) / (0.78 + 0.20 * cos(breeze));
    float aa = 0.43 / halfWidth;
    float edge = coverage(roundedBox(paper, float2(1.0, 0.45), 0.075), aa);

    float frame = abs(roundedBox(paper, float2(0.88, 0.34), 0.11)) - 0.019;
    float seal = (length(paper / float2(0.24, 0.28)) - 1.0) * 0.24;
    float serial = roundedBox(abs(paper) - float2(0.64, 0.16), float2(0.09, 0.021), 0.02);
    float ink = coverage(min(frame, min(seal, serial)), aa);

    // A small dollar sign knocked out of the central seal.
    float curve = abs(paper.x + 0.075 * sin(24.0 * paper.y)) - 0.023;
    float dollar = min(max(curve, abs(paper.y) - 0.14),
                       roundedBox(paper, float2(0.013, 0.185), 0.01));
    ink *= 1.0 - coverage(dollar, aa);

    half3 stock = mix(half3(0.55, 0.82, 0.66), half3(0.84, 0.94, 0.76),
                      half(0.5 + 0.5 * cos(ripple)));
    half3 color = mix(stock, half3(0.13, 0.45, 0.37), half(ink * 0.87));
    float fade = smoothstep(0.0, 0.13, t) * (1.0 - smoothstep(0.73, 1.0, t));
    half alpha = half(edge * fade * mix(0.70, 0.46, t));
    return half4(color * alpha, alpha);
}

[[ stitchable ]] half4 flyingBanknotes(float2 position, float4 bounds, float phase) {
    half4 result = half4(0.0);
    for (int i = 0; i < 3; ++i) {
        float t = (phase - float(i) * 0.185) / 0.53;
        if (t <= 0.0 || t >= 1.0) continue;
        half4 note = banknote(position - bounds.xy, bounds.zw, t, float(i) * 1.85);
        result = note + result * (1.0h - note.a);
    }
    return result;
}
