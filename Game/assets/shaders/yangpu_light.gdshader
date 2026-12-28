shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D leaves0 : filter_linear, repeat_disable;
uniform sampler2D leaves1 : filter_linear, repeat_disable;
uniform sampler2D leaves2 : filter_linear, repeat_disable;
uniform sampler2D leaves3 : filter_linear, repeat_disable;
uniform sampler2D leaves4 : filter_linear, repeat_disable;
uniform sampler2D actor_atlas : filter_linear, repeat_disable;
uniform sampler2D primary_tex : filter_linear, repeat_disable;
uniform sampler2D block_tex0 : filter_linear, repeat_disable;
uniform sampler2D block_tex1 : filter_linear, repeat_disable;
uniform sampler2D block_tex2 : filter_linear, repeat_disable;
uniform vec4 actor_bounds;
uniform vec4 frame;
uniform bool flipped;
uniform vec4 primary_box;
uniform vec4 block_box0;
uniform vec4 block_box1;
uniform vec4 block_box2;
uniform vec4 tree0;
uniform vec4 tree1;
uniform vec4 tree2;
uniform vec4 tree3;
uniform vec4 tree4;
uniform vec4 shop_lamp;
uniform vec2 shop_door;
uniform bool in_shop = false;
uniform vec4 desk_lamp;
uniform vec4 stair_lamp;
uniform vec4 bay_lamp;
uniform vec4 service_lamp;
uniform vec4 gate_lamp;
uniform vec4 slope_lamp;
uniform vec4 sun_color : source_color = vec4(1.0, 0.92, 0.8, 1.0);
uniform vec4 cool : source_color = vec4(0.45, 0.58, 0.64, 1.0);
uniform float sun_slope = 0.7;
uniform float sun_energy = 1.0;
uniform float street_saturation : hint_range(0.0, 1.0) = 0.30;
uniform vec4 street_tones[5];
uniform float shadow_power = 1.0;
uniform float wind = 0.65;
uniform float mist = 1.0;
uniform float floor_y = 874.0;
uniform int weather = 0;
uniform int facade = 0;
uniform vec2 door;
uniform vec2 ramp;
uniform vec2 exit_gate;
uniform vec2 garage_origin;
uniform vec2 feet = vec2(-1000.0);
uniform bool below = false;
uniform bool in_room = false;
varying vec2 street;

void vertex() {
	street = VERTEX;
}

float coverage(sampler2D tex, vec4 rect, vec2 p) {
	if (rect.z <= 0.0) { return 0.0; }
	vec2 uv = (p - rect.xy) / rect.zw;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {return 0.0;}
	return texture(tex, uv).a;
}

float player_mask(vec2 p) {
	if (actor_bounds.z <= 0.0) { return 0.0; }
	vec2 uv = (p - actor_bounds.xy) / actor_bounds.zw;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {return 0.0;}
	if (flipped) { uv.x = 1.0 - uv.x; }
	return texture(actor_atlas, (frame.xy + uv) / frame.zw).a;
}

// Project each replaceable canopy onto the wall, then fold it across the pavement.
float canopy(sampler2D tex, vec4 bounds, vec2 p, float angle) {
	if (bounds.z <= 0.0 || bounds.w <= 0.0) {return 0.0;}
	float pavement = max(0.0, p.y - floor_y + 30.0);
	float height = max(0.0, floor_y - p.y);
	float throw_x = (48.0 + height * 0.30 + pavement * 3.5) * angle;
	vec2 uv = (p - bounds.xy - vec2(throw_x, 133.0 + pavement * 4.7)) / bounds.zw;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) { return 0.0; }
	uv.x += wind * 0.009 * (1.0-uv.y) * sin(TIME * 1.1 + uv.y * 9.0 + bounds.x);
	vec2 penumbra = vec2(0.0045, 0.003);
	return 0.52 * texture(tex, uv).a + 0.24 * texture(tex, uv + penumbra).a
		+ 0.24 * texture(tex, uv - penumbra).a;
}

float band(float pos, float start, float end, float soft) {
	return smoothstep(start - soft, start + soft, pos) * (1.0 - smoothstep(end - soft, end + soft, pos));
}

// Local projection of a projecting lintel. The sun angle also changes the side edge.
float eave(vec2 p, float start, float end, float top, float depth) {
	float y = p.y - top;
	return band(y, 0.0, depth, 1.7) * band(p.x - y * sun_slope, start, end, 2.0);
}

float luminaire(vec2 p, vec4 lamp) {
	if (lamp.w <= 0.0) { return 0.0; }
	vec2 d = (p - lamp.xy) / max(0.05, lamp.z);
	float width = 63.0 + max(0.0, d.y) * 0.48;
	float cone = band(d.x, -width, width, 24.0) * band(d.y, 0.0, 270.0, 23.0);
	return lamp.w * (cone * (1.0 - smoothstep(0.0, 290.0, d.y)) +
			0.9 * exp(-length(d * vec2(0.4, 1.5)) * 0.035));
}

float streaks(vec2 p) {
	vec2 q = vec2(p.x + p.y * 0.19, p.y - TIME * 530.0);
	vec2 tile = q / vec2(25.0, 82.0);
	float noise = fract(sin(dot(floor(tile), vec2(17.31, 86.71))) * 1774.85);
	return band(fract(tile.x), noise, noise+0.03, 0.016) * band(fract(tile.y), 0.15, 0.41, 0.16) * step(0.5, noise);
}

// Match the static editor preview. Blend the street before lamps, leaving
// the character's suit and the hot rim independent of the palette.
vec3 street_grade(vec3 lit, float actor) {
	float level = clamp(dot(lit, vec3(0.2126, 0.7152, 0.0722)), 0.0, 1.0) * 4.0;
	int stop = min(int(level), 3);
	vec3 ash = mix(street_tones[stop].rgb, street_tones[stop + 1].rgb, level - float(stop));
	return mix(ash, lit, mix(street_saturation, 1.0, actor));
}

void fragment() {
	vec4 src = textureLod(scene, SCREEN_UV, 0.0);
	vec2 p = street;
	float actor = player_mask(p);
	vec2 local = p - door + vec2(482.0, 847.0);
	vec2 garage = p - garage_origin;
	bool cutaway = in_room && !in_shop && local.x > 0.0 && local.x < 1095.0 && local.y > 0.0 && local.y < 847.0;
	vec2 shop = p - shop_door + vec2(352.0,266.0);
	bool counter = in_shop && shop.x > 0.0 && shop.x < 490.0 && shop.y > 0.0 && shop.y < 266.0;
	bool cellar = garage.y >= 0.0 && garage.x >= 0.0 && garage.x < 2668.0;
	vec3 albedo = src.rgb;
	float luma = dot(albedo, vec3(0.24, 0.63, 0.13));
	float sun = sun_energy * (weather == 0 ? 1.0 : (weather == 1 ? 0.64 : (weather == 2 ? 0.19 : 0.29)));
	float fog = weather == 3 ? 0.31 : (weather == 2 ? 0.085 : 0.025);
	vec3 sky = weather == 0 ? vec3(0.97,0.90,0.74) : vec3(0.79,0.87,0.86);
	vec3 daylight = mix(vec3(0.86,0.94,1.0), sun_color.rgb, clamp(sun,0.0,1.0));
	vec3 color = albedo;
	if (cellar) {
		float gradient = 1.0 - smoothstep(80.0, 530.0, garage.y);
		color *= vec3(0.74, 0.89, 0.98) * (0.82 + 0.4 * gradient);
		color = street_grade(color, actor);
		color += vec3(0.64,0.88,0.90) * (luminaire(p,bay_lamp) + luminaire(p,service_lamp)) * 0.26;
		color += vec3(1.0,0.67,0.36) * luminaire(p,stair_lamp) * 0.34;
	} else if (counter) {
		float u = shop.x - sun_slope * max(0.0,shop.y - 52.0);
		float strip = band(u,28.0,186.0,3.0) * band(shop.y,54.0,266.0,3.0);
		color *= vec3(0.64,0.73,0.81);
		color += sun_color.rgb * (0.065 + albedo * 0.54) * strip * sun;
		color = street_grade(color, actor);
		color += vec3(1.0,0.81,0.61) * 0.34 * luminaire(p,shop_lamp);
	} else if (cutaway) {
		// Sun through two multi-pane windows, projected across the cutaway.
		float u = local.x - sun_slope * max(0.0,local.y - 598.0);
		float light = max(band(u,43.0,269.0,3.0),band(u,872.0,1047.0,3.0));
		light *= 0.28 + 0.72 * smoothstep(1.0,4.5,abs(mod(u,45.0)-22.5));
		light *= band(local.y,600.0,845.0,6.0) * (1.0 - 0.5 * smoothstep(642.0,830.0,local.y));
		float floor_light = band(local.y,561.0,846.0,3.0);
		color *= mix(vec3(0.27,0.36,0.44),vec3(0.70,0.86,0.92),floor_light);
		color += sun_color.rgb * (0.055 + albedo * 0.49) * light * sun;
		color = street_grade(color, actor);
		color += vec3(1.0,0.69,0.35) * 0.33 * luminaire(p, desk_lamp);
	} else {
		float leaves = max(max(canopy(leaves0,tree0,p,sun_slope), canopy(leaves1,tree1,p,sun_slope)),
			max(canopy(leaves2,tree2,p,sun_slope),max(canopy(leaves3,tree3,p,sun_slope),canopy(leaves4,tree4,p,sun_slope))));
		float obstruction = max(eave(p-exit_gate,-531.0,7.0,-124.0,38.0), eave(p-ramp,-368.0,368.0,-178.0,73.0));
		obstruction = max(obstruction,eave(shop,0.0,490.0,117.0,51.0));
		obstruction = max(obstruction,eave(local,337.0,626.0,688.0,38.0));
		if (facade == 0) {
			vec2 bay = vec2(local.x,mod(local.y-116.0,185.0));
			if (local.y >= 116.0 && local.y < 667.0) {
				float sill = max(max(eave(bay,65.,273.,133.,24.),eave(bay,295.,503.,133.,24.)),
					max(eave(bay,556.,764.,133.,24.),eave(bay,790.,998.,133.,24.)));
				obstruction = max(obstruction, sill);
			}
		} else if (facade == 4) {
			obstruction = max(obstruction,eave(local,115.0,916.0,631.0,70.0));
		} else if (facade == 1 || facade == 3) {
			obstruction = max(obstruction,eave(local,176.0,836.0,643.0,50.0));
		}
		float depth = smoothstep(380.0, 906.0, p.y);
		float along = p.x - (p.y - 530.0) * sun_slope;
		float mass = band(mod(along + 315.0, 1590.0), 20.0, 370.0, 9.0) * smoothstep(274.0,713.0,p.y);
		float trees = max(max(coverage(leaves0,tree0,p),coverage(leaves1,tree1,p)),
			max(max(coverage(leaves2,tree2,p),coverage(leaves3,tree3,p)),coverage(leaves4,tree4,p)));
		float receiver = max(coverage(primary_tex,primary_box,p), max(coverage(block_tex0,block_box0,p),
			max(coverage(block_tex1,block_box1,p),coverage(block_tex2,block_box2,p))));
		receiver = max(receiver, smoothstep(floor_y - 345.0, floor_y - 192.0, p.y));
		float shade = max(max(0.76 * leaves,0.84 * mass),obstruction) * receiver;
		shade = mix(shade, 0.22 + 0.57 * depth, trees);
		float distance_factor = (1.0-receiver) * (1.0-trees);
		float direct = 1.0 - clamp(shade * shadow_power,0.0,1.0);
		float ray = band(mod(along+265.0,1590.0), 442.0, 735.0, 54.0);
		float warm = sun * direct * (1.0 - 0.65 * distance_factor);
		vec3 ambient = mix(vec3(0.83,0.92,0.99),cool.rgb,min(1.0,0.44+0.55*sun));
		ambient = mix(ambient,vec3(0.77,0.88,0.97),distance_factor * 0.84);
		color *= ambient + warm * (daylight * vec3(0.76,0.58,0.385));
		float aerial = mist * (fog * (1.0-depth*0.75) + (1.0-depth) * 0.14);
		color = mix(color,sky,clamp(aerial * (0.51+luma) + distance_factor*fog,0.0,0.8));
		color += daylight * (0.028 + 0.092*ray) * warm * (1.0-depth*0.72) * mist;
		// Soft highlight rolloff while retaining flat local values.
		color -= 0.57 * max(color - 0.90,vec3(0.0));
		float pavement = smoothstep(floor_y-22.0,floor_y+112.0,p.y);
		color *= 1.0 - 0.31 * pavement;
		color = street_grade(color, actor);
		color += vec3(1.0,0.74,0.47) * (luminaire(p,gate_lamp)+luminaire(p,slope_lamp)) * 0.33;
		if (weather == 2 && p.y < garage_origin.y) {
			color += vec3(0.11,0.15,0.17) * streaks(p);
			color += vec3(0.04,0.07,0.08)*pavement*(0.5+0.5*sin(p.y*0.42+p.x*0.03));
		}
		if (in_room || below) { color *= vec3(0.60,0.72,0.77); }
	}
	// The player's current atlas frame is the caster, including the stride and facing.
	vec2 contact = p - feet;
	float cast = 0.0;
	if (contact.y >= 0.0 && contact.y < 28.0 && !below) {
		vec2 foot_space = vec2(contact.x - contact.y * 6.2 * sun_slope, -contact.y * 6.0);
		cast = player_mask(feet + foot_space) * min(1.0,sun) * 0.47 * shadow_power;
	}
	color *= 1.0 - cast;
	color = mix(color, max(color, albedo * vec3(1.36,1.12,0.89)), actor * 0.88);
	float rim = actor * (1.0 - player_mask(p - vec2(sun_slope,1.0) * 3.0));
	color += rim * (below ? vec3(0.17,0.22,0.22) : sun_color.rgb * 0.27 * sun);
	contact.x -= 0.28 * sun_slope * (below ? 0.0 : 68.0);
	color *= 1.0 - (1.0 - smoothstep(0.38,1.0,length(contact / vec2(64.0,8.0)))) * 0.48;
	COLOR = vec4(color, src.a);
}
