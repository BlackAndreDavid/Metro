shader_type canvas_item;
render_mode unshaded;

uniform vec2 interior_size;
uniform vec2 lamp_position;
uniform float facing = 1.0;
uniform bool lamp_on = false;
uniform float ambient_light = 0.15;

void fragment() {
	vec2 point = UV * interior_size;
	vec2 offset = point - lamp_position;
	float lit = 0.0;
	if (lamp_on) {
		float distance_ahead = offset.x * facing;
		float cone_width = 16.0 + max(0.0, distance_ahead) * 0.39;
		float cone = (1.0 - smoothstep(cone_width * 0.70, cone_width + 20.0, abs(offset.y - distance_ahead * 0.12)));
		cone *= smoothstep(-8.0, 14.0, distance_ahead) * (1.0 - smoothstep(285.0, 460.0, distance_ahead));
		float nearby = (1.0 - smoothstep(22.0, 95.0, length(offset))) * 0.76;
		lit = max(cone, nearby);
	}
	vec3 shadow = vec3(0.039, 0.032, 0.066) * smoothstep(0.0, 0.15, ambient_light);
	vec3 warm = vec3(0.99, 0.76, 0.46);
	// Keep the feathered beam edge dim when the ambient light is near zero.
	float opacity = mix(1.0 - ambient_light, 0.18, lit);
	float tint = mix(0.18 * lit / max(opacity, 0.001), lit, smoothstep(0.0, 0.15, ambient_light));
	COLOR = vec4(mix(shadow, warm, tint), opacity);
}
