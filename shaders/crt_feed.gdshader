shader_type canvas_item;
// Gentle surveillance-camera texture. Telemetry is drawn separately.
uniform float glitch_strength : hint_range(0.0, 1.0) = 0.0;
uniform float glitch_clock = 0.0;

float noise(vec2 point) {
    return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
    float tick = floor(glitch_clock * 36.0);
    vec2 feed_uv = UV;
    if (glitch_strength > 0.0) {
        float row = floor(UV.y * 70.0);
        float displacement = (noise(vec2(row, tick)) - 0.5) * 0.14 * glitch_strength;
        feed_uv = clamp(UV + vec2(displacement, 0.0), vec2(0.001), vec2(0.999));
    }
    vec4 camera = texture(TEXTURE, feed_uv);
    if (glitch_strength > 0.0) {
        float split = 0.008 * glitch_strength;
        camera.r = texture(TEXTURE, clamp(feed_uv + vec2(split, 0.0), vec2(0.001), vec2(0.999))).r;
        camera.b = texture(TEXTURE, clamp(feed_uv - vec2(split, 0.0), vec2(0.001), vec2(0.999))).b;
    }
    float scanline = 1.0 - 0.055 * (0.5 + 0.5 * cos(UV.y * 506.0 * 3.14159265));
    vec2 centered = (UV - 0.5) * 2.0;
    float vignette = 1.0 - 0.15 * dot(centered, centered);
    vec3 picture = camera.rgb * vec3(0.94, 0.99, 1.04) * scanline * vignette;
    if (glitch_strength > 0.0) {
        float snow = noise(floor(UV * vec2(320.0, 253.0)) + vec2(tick * 13.0, tick * 7.0));
        float band = noise(vec2(floor(UV.y * 24.0), tick));
        vec3 interference = vec3(0.06 + snow * 0.38 + band * 0.12) * vec3(0.85, 0.95, 1.0);
        picture = mix(picture, interference, glitch_strength);
    }
    COLOR = vec4(picture, camera.a);
}
