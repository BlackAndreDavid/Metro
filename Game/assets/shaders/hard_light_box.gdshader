shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec4 fill_color : source_color = vec4(0.255, 0.388, 0.612, 1.0);
uniform vec4 border_color : source_color = vec4(0.506, 0.329, 0.314, 1.0);
uniform float fill_opacity : hint_range(0.0, 1.0) = 0.8;
uniform vec2 box_size = vec2(180.0, 180.0);
uniform float border_px : hint_range(0.0, 16.0) = 5.0;

float hard_light_channel(float b, float s) {
	return (s <= 0.5) ? (2.0 * b * s) : (1.0 - 2.0 * (1.0 - b) * (1.0 - s));
}

void fragment() {
	vec2 px = UV * box_size;
	bool is_border = (px.x < border_px || px.y < border_px || px.x > box_size.x - border_px || px.y > box_size.y - border_px);
	vec4 bg = texture(screen_tex, SCREEN_UV);
	vec3 hl = vec3(
		hard_light_channel(bg.r, fill_color.r),
		hard_light_channel(bg.g, fill_color.g),
		hard_light_channel(bg.b, fill_color.b)
	);
	vec3 fill_rgb = mix(bg.rgb, hl, fill_opacity);
	COLOR = is_border ? vec4(border_color.rgb, 1.0) : vec4(fill_rgb, 1.0);
}
