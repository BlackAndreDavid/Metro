shader_type canvas_item;
render_mode unshaded;

uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_px : hint_range(0.0, 8.0) = 3.0;
uniform float item_alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	if (outline_px <= 0.01) {
		COLOR = vec4(src.rgb, src.a * item_alpha);
	} else {
		float max_a = 0.0;
		for (int i = 0; i < 12; i++) {
			float angle = float(i) * 0.5235987756;
			vec2 offset = vec2(cos(angle), sin(angle)) * TEXTURE_PIXEL_SIZE * outline_px;
			vec2 suv = UV + offset;
			if (suv.x >= 0.0 && suv.x <= 1.0 && suv.y >= 0.0 && suv.y <= 1.0) {
				max_a = max(max_a, texture(TEXTURE, suv).a);
			}
		}
		float edge = max(max_a - src.a, 0.0);
		float out_a = clamp(src.a + edge * outline_color.a, 0.0, 1.0);
		vec3 out_rgb = out_a > 0.0001
			? (src.rgb * src.a + outline_color.rgb * edge * outline_color.a) / out_a
			: vec3(0.0);
		COLOR = vec4(out_rgb, out_a * item_alpha);
	}
}
