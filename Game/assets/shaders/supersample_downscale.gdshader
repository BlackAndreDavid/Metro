shader_type canvas_item;
render_mode unshaded;

uniform vec2 source_size = vec2(3840.0, 2160.0);
varying vec4 v_mod;

void vertex() {
	v_mod = COLOR;
}

void fragment() {
	vec2 texel = 1.0 / source_size;
	vec2 footprint = fwidth(UV) * source_size;
	vec4 res;
	if (footprint.x <= 1.35 && footprint.y <= 1.35) {
		res = texture(TEXTURE, UV);
	} else {
		// 3x3 tent-weighted supersample when downscaling 4K SubViewport to 720p/1080p
		vec2 d = texel * clamp(footprint * 0.35, vec2(0.5), vec2(1.25));
		vec4 c = texture(TEXTURE, UV) * 4.0;
		c += texture(TEXTURE, UV + vec2( d.x,  0.0)) * 2.0;
		c += texture(TEXTURE, UV + vec2(-d.x,  0.0)) * 2.0;
		c += texture(TEXTURE, UV + vec2( 0.0,  d.y)) * 2.0;
		c += texture(TEXTURE, UV + vec2( 0.0, -d.y)) * 2.0;
		c += texture(TEXTURE, UV + vec2( d.x,  d.y));
		c += texture(TEXTURE, UV + vec2(-d.x,  d.y));
		c += texture(TEXTURE, UV + vec2( d.x, -d.y));
		c += texture(TEXTURE, UV + vec2(-d.x, -d.y));
		res = c / 16.0;
	}
	// Preserve parent/container modulate alpha for smooth fade-in / fade-out transitions
	COLOR = res * v_mod;
}
