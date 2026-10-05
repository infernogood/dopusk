shader_type canvas_item;
// Gentle surveillance-camera texture. Telemetry is drawn separately.
void fragment() {
    vec4 camera = texture(TEXTURE, UV);
    float scanline = 1.0 - 0.055 * (0.5 + 0.5 * cos(UV.y * 506.0 * 3.14159265));
    vec2 centered = (UV - 0.5) * 2.0;
    float vignette = 1.0 - 0.15 * dot(centered, centered);
    COLOR = vec4(camera.rgb * vec3(0.94, 0.99, 1.04) * scanline * vignette, camera.a);
}
