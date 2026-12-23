shader_type canvas_item;
// Lights the painted ground: daylight or night, cloud shadows, lamps and fire, and everything that moves on
// water, ice and puddles.

uniform sampler2D lamps : filter_linear, repeat_disable; // Light of windows, fire and shots.
uniform sampler2D noise : filter_linear, repeat_enable;
uniform sampler2D swell : filter_linear, repeat_enable; // The same without small bumps.
uniform sampler2D kinds : filter_linear, repeat_disable; // One pixel per hex: hill, forest, village.
uniform vec2 cells;
uniform vec2 origin;
uniform vec2 area;
uniform vec3 ambient : source_color;
uniform vec3 sky : source_color;
uniform float sun_glint;
uniform float clouds;
uniform float wind;
uniform float rain;
uniform float wet;
uniform float ice;
uniform float fog;
uniform float flash; // Lightning, 0 to 1.
uniform sampler2D sight : filter_linear, repeat_disable, hint_default_black; // Red: what the player saw, green: what they see now.
uniform float sight_new; // From red to green.
uniform vec2 field = vec2(1.0);
uniform float veil; // How grey the ground out of sight is.
uniform float calm; // 1: nothing moves.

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
	vec4 ground = texture(TEXTURE, UV);
	float water = smoothstep(0.35, 0.75, 1.0 - ground.a);

	vec2 drift = vec2(-t * 9.0 * wind, -t * 3.5 * wind);
	float shade = 1.0;
	if (calm < 0.5) {
		float cloud = n((p + drift) / 1300.0) * 0.7 + n((p + drift * 1.2) / 430.0) * 0.3;
		shade -= clouds * 0.62 * smoothstep(0.47, 0.66, cloud);
	}

	vec3 kind = vec3(0.0);
	if (wet > 0.0) {
		kind = texture(kinds, vec2(p.x / 65.3 - 0.25, p.y / 56.55 - 0.17) / cells).rgb;
	}
	float puddle = 0.0;
	if (wet > 0.0 && calm < 0.5) {
		puddle = wet * (1.0 - water) * (1.0 - smoothstep(0.02, 0.3, kind.r + kind.g + kind.b)) * smoothstep(0.74, 0.77, texture(swell, p / 820.0).r + 0.12 * (n(p / 300.0) - 0.5));
	}
	float mirror = max(water, puddle * 0.75);

	vec3 light = ambient * shade + vec3(0.55, 0.6, 0.7) * flash;
	vec3 glow = texture(lamps, UV).rgb;
	vec3 col = ground.rgb * (light + glow * 2.2);

	if (mirror > 0.01) {
		// Waves shift what the water mirrors.
		float w1 = n(vec2(p.x / 95.0, (p.y - t * 13.0) / 150.0));
		float w2 = n(vec2(p.x / 47.0 + t * 0.03, (p.y - t * 24.0) / 70.0));
		vec2 wave = (vec2(w1, w2) - 0.5) * (1.0 - ice);
		float sheen = smoothstep(0.38, 0.7, n((p * vec2(1.0, 1.4) + drift * 0.6) / 520.0 + wave * 0.12));
		vec3 image = sky * mix(0.52, 0.98, sheen) * mix(vec3(1.0), ambient, 0.5) + vec3(0.4, 0.45, 0.55) * flash;
		// The far bank and its trees, upside down in the water.
		vec4 bank = texture(TEXTURE, UV + (vec2(0.0, -15.0) + wave * 16.0) * px);
		image = mix(image, bank.rgb * light * 0.62, water * bank.a * 0.75);
		vec3 deep = mix(vec3(0.16, 0.24, 0.26), ground.rgb, 0.45) * light;
		vec3 river = mix(deep, image, 0.62 + 0.25 * wave.x);
		// Fire and lamps leave long streaks.
		vec3 streak = vec3(0.0);
		for (float i = 1.0; i < 6.0; i += 1.0) {
			streak += texture(lamps, UV + (vec2(0.0, -i * 15.0) + wave * 30.0) * px).rgb * (1.0 - i / 7.0);
		}
		river += streak * 0.55;
		float spark = smoothstep(0.66, 0.82, w1 * 0.5 + w2 * 0.5) * smoothstep(0.5, 0.72, n(vec2(p.x / 60.0, p.y / 18.0) + t * 0.06));
		river += vec3(1.0, 0.95, 0.82) * spark * sun_glint * shade * 0.9;
		river += vec3(0.5) * rings(p, t) * rain * light;
		// Ice: pale and still, with cracks and drifts of snow.
		float crack = 2.0 - smoothstep(0.0, 0.018, abs(n(p / 170.0) - 0.5)) - smoothstep(0.0, 0.012, abs(n(p / 74.0 + 0.6) - 0.5));
		vec3 frozen = mix(vec3(0.55, 0.68, 0.76), vec3(0.74, 0.83, 0.88), n(p / 60.0)) + 0.16 * crack;
		frozen = mix(frozen, vec3(0.86, 0.89, 0.92), smoothstep(0.55, 0.68, n(p / 88.0 + 0.2)));
		river = mix(river, frozen * light + glow * 0.8 + sheen * 0.05, ice);
		col = mix(col, river, mirror);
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
	COLOR = vec4(col, 1.0);
}
