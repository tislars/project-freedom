shader_type canvas_item;
// Smoke over whole hexes. The colour's alpha says how deep inside the smoke a place is: 0 on the outer rim.

uniform sampler2D billows : filter_linear, repeat_enable; // Heights of round puffs.
uniform vec3 light : source_color;
uniform vec2 wind;
uniform float calm; // 1: nothing moves.

varying vec2 place;

void vertex() {
	place = VERTEX;
}

float height(vec2 p) {
	vec2 d = wind * TIME * (1.0 - calm);
	return texture(billows, (p - d * 6.0) / 300.0).r * 0.65 + texture(billows, (p - d * 10.0) / 170.0 + 0.3).r * 0.35;
}

void fragment() {
	float n = height(place);
	// Lit from the upper left, like the land.
	float relief = n - height(place - vec2(5.0, 6.0));
	float a = smoothstep(0.0, 0.5, COLOR.a + (n - 0.6) * 0.8) * smoothstep(0.0, 0.2, COLOR.a);
	vec3 col = mix(vec3(0.52, 0.53, 0.53), vec3(0.93, 0.93, 0.90), clamp(0.55 + relief * 1.6 + (n - 0.6) * 0.8, 0.0, 1.0));
	COLOR = vec4(col * light, a * clamp(0.82 + (n - 0.6) * 0.4, 0.0, 0.95) * COLOR.r);
}
