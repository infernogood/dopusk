shader_type canvas_item;
render_mode unshaded;
// Помехи на экране CRT для режима главного меню.
// Совместимо с gl_compatibility / OpenGL ES 3.0: без screen_texture, без
// производных высокого порядка и без циклов с плавающим счётчиком.

uniform float noise_strength : hint_range(0.0, 1.0) = 0.9;
uniform float time_scale : hint_range(0.0, 3.0) = 1.0;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.35;
uniform float vignette : hint_range(0.0, 1.0) = 0.5;
uniform float rows = 240.0;
uniform float barrel : hint_range(0.0, 0.3) = 0.07;
uniform float tear_strength : hint_range(0.0, 0.2) = 0.02;
uniform vec3 phosphor : source_color = vec3(0.84, 0.92, 0.86);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	// «Бочка»: край кадра уводим наружу, а за границей гасим в чёрный.
	vec2 centered = UV - 0.5;
	vec2 uv = UV + centered * dot(centered, centered) * barrel;

	// Срывы строчной развёртки: редкие строки уезжают по горизонтали.
	float row = floor(uv.y * rows);
	float tear = step(0.985, hash21(vec2(row, floor(TIME * time_scale * 6.0))));
	uv.x += tear * tear_strength * (hash21(vec2(row, 7.0)) - 0.5);

	// Шум «снега»: ступенчатый, чтобы не мылить кадр в GLES3.
	float tick = floor(TIME * time_scale * 24.0);
	float grain = hash21(floor(uv * vec2(560.0, 420.0)) + vec2(tick * 13.7, tick * 7.3));
	float wash = hash21(vec2(floor(uv.y * rows) + tick * 0.37, tick * 0.11));
	float snow = mix(grain, wash, 0.35);

	// Сканлайны и лёгкая виньетка.
	float scan = 0.5 + 0.5 * sin(uv.y * rows * 6.28318);
	float body = mix(1.0, scan, scanline_strength);
	float radius = length(centered) * 1.38;
	float edge = 1.0 - vignette * smoothstep(0.45, 1.05, radius);

	vec3 color = phosphor * snow * mix(0.55, 1.0, noise_strength) * body * edge;
	// Слабый зелёный подтон, как у старой трубки.
	color.g *= 1.02;
	color.r *= 0.96;

	// Шум всегда непрозрачный: под ним лежит только фон экрана.
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	COLOR = vec4(color * inside, 1.0);
}
