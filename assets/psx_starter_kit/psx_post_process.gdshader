shader_type canvas_item;
render_mode unshaded;

// Adapted from DruidCZ's Godot-PSX-Starter-kit (MIT), pp_band-dither.shader.
// Original shader credits WittyCognomen/godot-psx-shaders-demo.
// Godot 4: explicit screen sampler; pixel grid added without nesting the game.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D dither_tex : source_color, repeat_enable, filter_nearest;
uniform float col_depth : hint_range(2.0, 64.0) = 15.0;
uniform bool dither_banding = true;
uniform float pixel_size : hint_range(1.0, 6.0) = 2.0;

void fragment() {
	vec2 screen_size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 pixel = floor(SCREEN_UV * screen_size / pixel_size);
	vec2 sample_uv = (pixel + 0.5) * pixel_size / screen_size;
	vec3 color = textureLod(screen_texture, sample_uv, 0.0).rgb;
	vec2 dith_size = vec2(textureSize(dither_tex, 0));
	vec3 dith = texture(dither_tex, (pixel + 0.5) / dith_size).rgb - 0.5;
	color = round(color * col_depth + dith * (dither_banding ? 1.0 : 0.0)) / col_depth;
	COLOR = vec4(clamp(color, 0.0, 1.0), 1.0);
}
