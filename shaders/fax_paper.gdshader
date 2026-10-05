shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D page_texture : source_color, filter_linear;
uniform float printed_fraction : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	if (UV.y > printed_fraction) { discard; }
	ALBEDO = texture(page_texture, UV).rgb;
}
