shader_type canvas_item;
// Over the whole battlefield, under the panels: bloom, then rain or snow.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 area;
uniform float rain;
uniform float snow;
uniform float wind;
uniform float dark;
uniform float flash;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float streaks(vec2 p, float scale, float speed) {
	p.x += p.y * 0.16;
	p /= scale;
	float column = floor(p.x / 7.0);
	float y = p.y / 150.0 - TIME * speed - hash(vec2(column, 1.0)) * 9.0;
	float on = step(0.72, hash(vec2(column, floor(y))));
	float tail = smoothstep(0.62, 0.95, fract(y)) * (1.0 - smoothstep(0.95, 1.0, fract(y)));
	return on * tail * (1.0 - smoothstep(0.2, 1.0, abs(fract(p.x / 7.0) - 0.5) * 7.0));
}

float flakes(vec2 p, float size, float speed) {
	p += vec2(-TIME * speed * 0.6 * wind + 9.0 * sin(TIME * 0.7 + p.y / 90.0), -TIME * speed);
	vec2 c = floor(p / size);
	vec2 at = (c + 0.25 + 0.5 * vec2(hash(c), hash(c + 7.0))) * size;
	return step(0.45, hash(c + 3.0)) * (1.0 - smoothstep(size * 0.02, size * 0.055, distance(p, at)));
}

void fragment() {
	vec2 p = UV * area;
	vec3 col = textureLod(screen, SCREEN_UV, 0.0).rgb;
	vec3 bright = vec3(0.0);
	float from = mix(0.80, 0.55, dark);
	for (float level = 2.0; level < 6.0; level += 1.0) {
		vec3 s = textureLod(screen, SCREEN_UV, level).rgb;
		bright += max(s - from, 0.0) / (1.0 - from);
	}
	col += bright * 0.11;
	if (rain > 0.0) {
		col += vec3(0.62, 0.68, 0.74) * rain * (streaks(p, 1.0, 5.5) * 0.17 + streaks(p + 300.0, 0.7, 4.2) * 0.10);
	}
	if (snow > 0.0) {
		col = mix(col, vec3(0.97), snow * 0.8 * clamp(flakes(p, 58.0, 46.0) + flakes(p + 90.0, 38.0, 31.0) * 0.7, 0.0, 1.0));
	}
	vec2 v = UV - 0.5;
	col *= 1.0 - dot(v, v) * mix(0.32, 0.55, dark);
	col += vec3(0.05, 0.06, 0.08) * flash;
	COLOR = vec4(col, 1.0);
}
