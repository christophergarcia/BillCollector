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

// Taper each feather along a slightly bowed shaft, leaving a scalloped trailing edge.
static float featherDistance(float2 p, float2 tip) {
    float along = saturate(dot(p, tip) / dot(tip, tip));
    float bow = 4.0 * along * (1.0 - along);
    float2 shaft = along * tip + float2(0.0, 0.07 * bow);
    float width = mix(0.14, 0.014, along) + 0.075 * bow;
    return length(p - shaft) - width;
}

static half4 banknote(float2 pixel, float2 size, float t, float seed) {
    constexpr float pi = 3.14159265;
    float breeze = t * 2.0 * pi + seed;
    float halfWidth = min(min(size.x * 0.16, size.y * 0.26), 24.0) * mix(1.0, 0.54, t);
    float2 center = mix(float2(1.82 * halfWidth, size.y - 1.12 * halfWidth),
                        float2(size.x - 1.82 * halfWidth, 1.65 * halfWidth), t);
    center += size * sin(pi * t) * float2(0.035 * sin(breeze), -0.10 - 0.04 * sin(1.5 * breeze));
    float2 offset = (pixel - center) / halfWidth;
    if (dot(offset, offset) > 4.0) return half4(0.0);

    // A banknote catches the air on one end, dips, then rights itself.
    float angle = -0.32 + 0.38 * sin(1.4 * breeze);
    float c = cos(angle), s = sin(angle);
    float2 local = float2(c * offset.x + s * offset.y, -s * offset.x + c * offset.y);
    float ripple = 2.9 * local.x + 2.0 * breeze;
    float squash = 0.78 + 0.20 * cos(breeze);
    float2 paper = float2(local.x, (local.y - 0.13 * sin(ripple)) / squash);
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

    // Mirror the wings about the note. Each hinge rides its own end of the curling paper.
    float hingeX = copysign(0.82, local.x);
    float hingeY = 0.13 * sin(2.9 * hingeX + 2.0 * breeze) - 0.19 * squash;
    float2 wing = float2(abs(local.x) - 0.82, hingeY - local.y);
    float flap = 0.42 + 0.42 * sin(5.0 * breeze);
    float wc = cos(flap), ws = sin(flap);
    wing = float2(wc * wing.x + ws * wing.y, -ws * wing.x + wc * wing.y);
    float upper = featherDistance(wing, float2(0.96, 0.39));
    float middle = featherDistance(wing, float2(0.80, 0.07));
    float lower = featherDistance(wing, float2(0.57, -0.14));
    float plumage = coverage(min(upper, min(middle, lower)), aa);
    half highlight = half(0.65 * coverage(upper, aa) + 0.35 * coverage(min(upper, middle), aa));
    half3 ivory = mix(half3(0.70, 0.84, 0.81), half3(1.00, 0.98, 0.86), highlight);

    float fade = smoothstep(0.0, 0.13, t) * (1.0 - smoothstep(0.73, 1.0, t));
    half wingsBehindPaper = half(plumage * (1.0 - edge));
    half4 wingedNote = half4(color * half(edge) + ivory * wingsBehindPaper, half(edge) + wingsBehindPaper);
    return wingedNote * half(fade * mix(0.70, 0.46, t));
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
