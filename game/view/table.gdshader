shader_type canvas_item;
// The table under the maps on the start screen: dark planks in the light of one lamp.

uniform sampler2D noise : filter_linear, repeat_enable;
uniform vec2 area;

void fragment() {
	vec2 p = UV * area;
	float plank = floor(p.y / 178.0);
	float seam = abs(fract(p.y / 178.0) - 0.5) * 178.0;
	float shift = fract(sin(plank * 91.7) * 437.5);
	float grain = texture(noise, vec2(p.x / 2600.0 + shift, p.y / 210.0 + shift * 3.0)).r * 0.65 + texture(noise, vec2(p.x / 900.0, p.y / 46.0 + shift)).r * 0.35;
	vec3 col = mix(vec3(0.125, 0.092, 0.066), vec3(0.235, 0.172, 0.118), smoothstep(0.25, 0.75, grain));
	col *= 0.9 + 0.2 * shift;
	col *= 1.0 - 0.6 * smoothstep(86.5, 88.5, seam);
	vec2 v = (UV - vec2(0.5, 0.4)) * vec2(1.0, 0.85);
	COLOR = vec4(col * (1.22 - 1.5 * dot(v, v)), 1.0);
}
