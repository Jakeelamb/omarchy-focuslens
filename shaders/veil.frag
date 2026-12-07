#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float cornerRadius;
    float feather;
    float dimOpacity;
    vec4 aperture;
    vec4 veilColor;
    vec2 surfaceSize;
    float rimStrength;
    float bandMode;
};

void main() {
    vec2 p = qt_TexCoord0 * surfaceSize;
    vec2 halfSize = max(aperture.zw * 0.5, vec2(1.0));
    vec2 center = aperture.xy + halfSize;
    vec2 rel = p - center;

    float r = clamp(cornerRadius, 0.0, min(halfSize.x, halfSize.y));
    vec2 q = abs(rel) - (halfSize - vec2(r));
    vec2 outside = max(q, vec2(0.0));
    float inside = min(max(q.x, q.y), 0.0);
    float cornerLen = (outside.x > 0.0 || outside.y > 0.0)
        ? pow(pow(outside.x, 4.0) + pow(outside.y, 4.0), 0.25)
        : 0.0;
    float dBox = cornerLen + inside - r;
    float dBand = abs(rel.y) - halfSize.y;
    float d = mix(dBox, dBand, clamp(bandMode, 0.0, 1.0));

    float f = max(feather, 1.0);
    float u = clamp(d / f, 0.0, 1.0);
    float curve = u * u * u * (u * (u * 6.0 - 15.0) + 10.0);
    float veilAlpha = curve * clamp(dimOpacity, 0.0, 0.95);

    float rimDist = abs(d - 0.75);
    float rimLine = exp(-rimDist * rimDist * 1.6);
    float topBias = mix(0.65, 1.15, clamp(0.5 - rel.y / max(aperture.w, 1.0), 0.0, 1.0));
    float rimAlpha = rimLine * max(rimStrength, 0.0) * topBias;

    float outAlpha = clamp(veilAlpha + rimAlpha * (1.0 - veilAlpha), 0.0, 1.0);
    if (outAlpha > 0.001) {
        vec3 magic = vec3(0.06711056, 0.00583715, 52.9829189);
        float dither = fract(magic.z * fract(dot(gl_FragCoord.xy, magic.xy))) - 0.5;
        outAlpha = clamp(outAlpha + dither / 255.0, 0.0, 1.0);
    }

    vec3 premul = veilColor.rgb * veilAlpha * (1.0 - rimAlpha) + vec3(1.0) * rimAlpha;
    fragColor = vec4(premul, outAlpha) * qt_Opacity;
}
