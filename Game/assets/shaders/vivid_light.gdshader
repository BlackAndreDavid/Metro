shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float opacity : hint_range(0.0, 1.0) = 0.6;

float vivid_light_channel(float b, float s) {
	if (s <= 0.0) {
		return 0.0;
	}
	if (s >= 1.0) {
		return 1.0;
	}
	if (s <= 0.5) {
		return clamp(1.0 - (1.0 - b) / (2.0 * s), 0.0, 1.0);
	}
	return clamp(b / (2.0 * (1.0 - s)), 0.0, 1.0);
}

void fragment() {
	vec4 bg = texture(screen_tex, SCREEN_UV);
	vec4 top = texture(TEXTURE, UV);
	vec3 blended = vec3(
		vivid_light_channel(bg.r, top.r),
		vivid_light_channel(bg.g, top.g),
		vivid_light_channel(bg.b, top.b)
	);
	COLOR = vec4(mix(bg.rgb, blended, opacity * top.a), 1.0);
}
