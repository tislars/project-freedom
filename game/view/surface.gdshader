shader_type canvas_item;
// Lights the painted ground: daylight or night, cloud shadows, lamps and fire, and everything that moves on
// water and ice.

uniform sampler2D lamps : filter_linear, repeat_disable; // Light of windows, fire and shots.
uniform sampler2D noise : filter_linear, repeat_enable;
uniform sampler2D swell : filter_linear, repeat_enable; // The same without small bumps.
uniform sampler2D flow : filter_linear, repeat_disable; // Along the river, across it, and stirred by a bridge.
uniform vec2 origin;
uniform vec2 area;
uniform vec3 ambient : source_color;
uniform vec3 sky : source_color;
uniform float sun_glint;
uniform float clouds;
uniform float wind;
uniform float rain;
uniform float ice;
uniform float fog;
uniform float flash; // Lightning, 0 to 1.
uniform sampler2D sight : filter_linear, repeat_disable, hint_default_black; // Red: what the player saw, green: what they see now.
uniform float sight_new; // From red to green.
uniform vec2 field = vec2(1.0);
uniform float veil; // How grey the ground out of sight is.
uniform vec3 shadows : source_color = vec3(0.5); // The mood of the condition: grey changes nothing.
uniform vec3 lights : source_color = vec3(0.5);
uniform float colour = 1.0; // 0: grey.
uniform sampler2D close : filter_linear, repeat_disable; // A sharper picture of a part of the land.
uniform vec2 close_at = vec2(2.0); // Where that part is, in shares of the whole.
uniform vec2 close_size = vec2(1.0);
uniform float calm; // 1: nothing moves.

// The painted land, from the close-up where there is one.
vec4 land(sampler2D whole, vec2 uv) {
	vec2 c = (uv - close_at) / close_size;
	vec4 near = texture(close, c);
	return c.x > 0.0 && c.y > 0.0 && c.x < 1.0 && c.y < 1.0 ? near : texture(whole, uv);
}

float n(vec2 p) {
	return texture(noise, p).r;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Rings of raindrops.
float rings(vec2 p, float t) {
	vec2 c = floor(p / 15.0);
	float h = hash(c);
	float age = fract(t * 1.3 + h);
	vec2 at = (c + 0.3 + 0.4 * vec2(hash(c + floor(t * 1.3 + h)), h)) * 15.0;
	float r = distance(p, at);
	return (1.0 - smoothstep(0.0, 1.3, abs(r - age * 7.0))) * (1.0 - age);
}

void fragment() {
	vec2 p = origin + UV * area;
	float t = TIME * (1.0 - calm);
	vec2 px = 1.0 / area;
	vec4 ground = land(TEXTURE, UV);
	float water = smoothstep(0.08, 0.34, 1.0 - ground.a);

	vec2 drift = vec2(-t * 9.0 * wind, -t * 3.5 * wind);
	float shade = 1.0;
	if (calm < 0.5) {
		float cloud = n((p + drift) / 1300.0) * 0.7 + n((p + drift * 1.2) / 430.0) * 0.3;
		shade -= clouds * 0.62 * smoothstep(0.47, 0.66, cloud);
	}

	vec3 light = ambient * shade + vec3(0.55, 0.6, 0.7) * flash;
	vec3 glow = texture(lamps, UV).rgb;
	vec3 col = ground.rgb * (light + glow * 2.2);

	if (water > 0.01) {
		// Ripples are long along the current, and slide downstream.
		vec3 way = texture(flow, UV).rgb;
		float w1 = n(vec2(way.g / 62.0, (way.r - t * 15.0) / 210.0));
		float w2 = n(vec2(way.g / 27.0 + 0.3, (way.r - t * 24.0) / 95.0));
		vec2 wave = (vec2(w1, w2) - 0.5) * (1.0 - ice);
		float sheen = smoothstep(0.3, 0.75, n((p + drift * 0.6) / 900.0 + wave * 0.1));
		vec3 image = sky * ambient * mix(0.45, 0.8, sheen) + vec3(0.4, 0.45, 0.55) * flash;
		vec3 river = mix(ground.rgb * light, image, (0.3 + 0.45 * wave.x) * smoothstep(0.3, 0.8, 1.0 - ground.a));
		river *= 1.0 + 0.3 * wave.y;
		river = mix(river, vec3(dot(river, vec3(0.3, 0.6, 0.1))), 0.3);
		// Behind a bridge the water breaks into foam.
		float foam = way.b * smoothstep(0.44, 0.62, n(vec2(way.g / 17.0, (way.r - t * 30.0) / 70.0)));
		river = mix(river, vec3(0.72, 0.77, 0.76) * light, foam * 0.7 * water);
		// Fire and lamps leave long streaks.
		vec3 streak = vec3(0.0);
		for (float i = 1.0; i < 4.0; i += 1.0) {
			streak += texture(lamps, UV + (vec2(0.0, -i * 25.0) + wave * 30.0) * px).rgb * (1.0 - i / 4.5);
		}
		river += streak * 0.7;
		river += vec3(1.0, 0.95, 0.82) * ambient * smoothstep(0.62, 0.85, w1 * 0.4 + w2 * 0.6) * sun_glint * shade * 0.25;
		river += vec3(0.5) * rings(p, t) * rain * light;
		// Ice: pale and still, with cracks and drifts of snow.
		float crack = 1.0 - smoothstep(0.0, 0.03, abs(texture(swell, p / 210.0).r - 0.5));
		vec3 frozen = mix(vec3(0.55, 0.64, 0.70), vec3(0.68, 0.75, 0.79), texture(swell, p / 160.0 + 0.4).r) + 0.07 * crack;
		frozen = mix(frozen, vec3(0.84, 0.87, 0.90), smoothstep(0.4, 0.75, texture(swell, p / 230.0 + 0.2).r));
		river = mix(river, frozen * light + glow * 0.8 + sheen * 0.05, ice);
		col = mix(col, river, water);
	}
	vec2 rough = vec2(n(p / 260.0), n(p / 260.0 + 0.5)) - 0.5;
	vec2 seen = texture(sight, (p + rough * 34.0) / field).rg;
	float hidden = 1.0 - smoothstep(0.25, 0.75, mix(seen.r, seen.g, sight_new));
	col = mix(col, vec3(dot(col, vec3(0.3, 0.59, 0.11))) * vec3(0.50, 0.53, 0.58), hidden * veil);
	if (fog > 0.0) {
		vec2 d = vec2(t * 11.0, t * 2.0);
		float f = n((p + d) / 900.0) * 0.6 + n((p + d * 1.9) / 380.0 + 0.4) * 0.4;
		col = mix(col, vec3(0.80, 0.82, 0.80), fog * mix(0.04, 0.34, hidden) + fog * mix(0.26, 0.46, hidden) * smoothstep(0.36, 0.70, f));
	}
	// One mood over all of it, and the grain of the paper it is printed on.
	float bright = dot(col, vec3(0.3, 0.59, 0.11));
	vec3 mood = mix(vec3(bright), col, colour) * 2.0 * mix(shadows, lights, smoothstep(0.05, 0.6, bright));
	col = mix(mood, col, clamp(dot(glow, vec3(1.5)), 0.0, 1.0)); // Lamps and fire keep their own colour.
	col *= 1.0 + 0.16 * (n(p / vec2(150.0, 110.0)) - 0.5);
	COLOR = vec4(col, 1.0);
}
