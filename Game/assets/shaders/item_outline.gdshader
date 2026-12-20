shader_type canvas_item;

uniform bool highlighted = false;
// Mixed furniture shares one grid but draws each occupied depth separately.
uniform int furniture_plane = 0;
uniform sampler2D furniture_physical_mask : filter_nearest;
uniform bool outline_only = false;
uniform vec4 outline_color : source_color = vec4(1.0);
uniform float outline_width : hint_range(1.0, 4.0, 0.01) = 1.0;
uniform float outline_wave_amplitude : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform bool outline_staggered_waves = false;

varying vec4 item_modulate;

void vertex() {
	item_modulate = COLOR;
}

float wave_noise(float key) {
	return fract(sin(key * 127.1 + 43.7) * 43758.5453);
}

float outline_wave(vec2 pixel, float sample_index, float seed) {
	float key = sample_index * 2.0 + seed;
	float wavelength = mix(18.0, 36.0, wave_noise(key));
	float phase = wave_noise(key + 1.0) * TAU;
	return sin(dot(pixel, vec2(0.8, 0.6)) * TAU / wavelength + phase);
}

float wave_transition(vec2 pixel, float clock, float transition_fraction, float seed) {
	float sample_index = floor(clock);
	float blend = smoothstep(0.0, transition_fraction, fract(clock));
	return mix(outline_wave(pixel, sample_index, seed), outline_wave(pixel, sample_index + 1.0, seed), blend);
}

float outline_wave_offset(vec2 pixel, float node_clock) {
	if (outline_staggered_waves) {
		// Each wave changes over one half-second segment and holds during the other's turn.
		float odd_wave = wave_transition(pixel, (node_clock - 1.0) * 0.5, 0.5, 0.0);
		float even_wave = wave_transition(vec2(pixel.y, -pixel.x), node_clock * 0.5, 0.5, 97.0);
		return (odd_wave + even_wave) * 0.5;
	}
	return wave_transition(pixel, node_clock, 1.0, 0.0);
}

// Reusable alpha silhouette dilation. Textures are padded by the shared widget
// so outline pixels outside the original bounds are not clipped.
void fragment() {
	vec4 source = texture(TEXTURE, UV);
	float width = outline_width;
	if (outline_wave_amplitude > 0.0) {
		vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
		float texels_per_pixel = min(length(dFdx(pixel)), length(dFdy(pixel)));
		width += outline_wave_amplitude * min(1.0, texels_per_pixel) * outline_wave_offset(pixel, TIME * 2.0);
	}
	float neighborhood = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			neighborhood = max(neighborhood, texture(TEXTURE, UV + vec2(float(x), float(y)) * TEXTURE_PIXEL_SIZE * width).a);
		}
	}
	float edge = highlighted ? max(neighborhood - source.a, 0.0) : 0.0;
	if (outline_only && source.a > 0.0) {
		edge = 0.0;
	}
	float base_alpha = outline_only ? 0.0 : source.a;
	float alpha = base_alpha + edge * outline_color.a;
	vec3 rgb = alpha > 0.0 ? (source.rgb * base_alpha + outline_color.rgb * edge * outline_color.a) / alpha : vec3(0.0);
	float physical = furniture_plane == 0 ? 1.0 : texture(furniture_physical_mask, UV).r;
	float depth_alpha = furniture_plane == 2 ? 1.0 - physical : physical;
	COLOR = item_modulate * vec4(rgb, alpha * depth_alpha);
}
