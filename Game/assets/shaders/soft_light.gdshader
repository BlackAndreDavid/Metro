shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D layer_b : filter_linear_mipmap;
uniform float opacity_a : hint_range(0.0, 1.0) = 0.6;
uniform float opacity_b : hint_range(0.0, 1.0) = 0.6;

float soft_light_channel(float b, float s) {
	if (s <= 0.5) {
		return b - (1.0 - 2.0 * s) * b * (1.0 - b);
	}
	float d = (b <= 0.25) ? (((16.0 * b - 12.0) * b + 4.0) * b) : sqrt(b);
	return b + (2.0 * s - 1.0) * (d - b);
}

vec3 apply_soft_light(vec3 base, vec4 top, float op) {
	vec3 blended = vec3(
		soft_light_channel(base.r, top.r),
		soft_light_channel(base.g, top.g),
		soft_light_channel(base.b, top.b)
	);
	return mix(base, blended, op * top.a);
}

void fragment() {
	vec4 bg = texture(screen_tex, SCREEN_UV);
	vec4 top_a = texture(TEXTURE, UV);
	vec4 top_b = texture(layer_b, UV);
	vec3 result = apply_soft_light(bg.rgb, top_a, opacity_a);
	result = apply_soft_light(result, top_b, opacity_b);
	COLOR = vec4(result, 1.0);
}
