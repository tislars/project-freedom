shader_type canvas_item;
// Paints the ground once per battle: fields, hills, forest floor and light on the relief. Alpha 1 is land;
// the river is drawn over it later with alpha 0.
render_mode blend_disabled;

uniform sampler2D kinds : filter_nearest, repeat_disable; // One pixel per hex: hill, forest, village.
uniform sampler2D noise : filter_linear, repeat_enable;
uniform vec2 cells; // Columns and rows.
uniform vec2 origin; // Where the picture starts, in field pixels.
uniform vec2 area;
uniform vec3 sun; // Towards the light.
uniform vec3 field_a : source_color;
uniform vec3 field_b : source_color;
uniform vec3 field_c : source_color;
uniform vec3 hedge : source_color;
uniform vec3 wood : source_color;
uniform vec3 hill_top : source_color;
uniform float snow = 0.0;
uniform float wet = 0.0;

const float W = 65.3;
const float TOP = 5.0;

float n(vec2 p) {
	return texture(noise, p).r;
}

vec2 hash(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// Noise without small bumps, for the relief. Calculated: light on it would show the steps of a texture.
float smooth_n(vec2 p) {
	p *= 7.0;
	float sum = 0.0;
	float size = 0.62;
	for (int i = 0; i < 3; i++) {
		vec2 c = floor(p);
		vec2 f = fract(p);
		f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
		sum += size * mix(mix(hash(c).x, hash(c + vec2(1.0, 0.0)).x, f.x), mix(hash(c + vec2(0.0, 1.0)).x, hash(c + 1.0).x, f.x), f.y);
		p = p * 2.03 + 17.0;
		size *= 0.4;
	}
	return sum;
}

// Soft amounts of hill, forest and village around this place.
vec3 mass(vec2 p) {
	float row = (p.y - TOP) / W / 0.866 - 0.667;
	vec3 sum = vec3(0.0);
	float all = 0.0001;
	float r0 = floor(row + 0.5);
	for (float r = r0 - 1.0; r <= r0 + 1.0; r += 1.0) {
		float shift = mod(r, 2.0) * 0.5 + 0.5;
		float c0 = floor(p.x / W - shift + 0.5);
		for (float c = c0 - 1.0; c <= c0 + 1.0; c += 1.0) {
			vec2 at = vec2((c + shift) * W, (r * 0.866 + 0.5774) * W + TOP);
			float k = max(0.0, 1.0 - dot(p - at, p - at) / (W * W * 1.45));
			k *= k;
			vec2 cell = clamp(vec2(c, r), vec2(0.0), cells - 1.0);
			// No forest outside the map: there are no trees to stand on it.
			vec3 kind = texture(kinds, (cell + 0.5) / cells).rgb;
			sum += (cell == vec2(c, r) ? kind : vec3(kind.r, 0.0, 0.0)) * k;
			all += k;
		}
	}
	return sum / all;
}

float height(vec2 p) {
	vec2 warp = (vec2(smooth_n(p / 900.0), smooth_n(p / 900.0 + 0.5)) - 0.5) * 50.0;
	float hill = mass(p + warp).r;
	return smoothstep(0.05, 1.0, hill) * (46.0 + 26.0 * smooth_n(p / 520.0)) + smooth_n(p / 1700.0) * 46.0 + smooth_n(p / 620.0 + 0.3) * 9.0;
}

void fragment() {
	vec2 p = origin + UV * area;
	vec2 warp = (vec2(n(p / 500.0 + 0.2), n(p / 500.0 + 0.7)) - 0.5) * 46.0;
	vec3 m = mass(p + warp);

	// Fields: big patches with their own direction, divided in strips.
	vec2 q = (p + warp * 1.6) / 165.0;
	vec2 base = floor(q);
	float near = 9.0;
	float second = 9.0;
	vec2 id = vec2(0.0);
	for (float y = -1.0; y <= 1.0; y += 1.0) {
		for (float x = -1.0; x <= 1.0; x += 1.0) {
			vec2 c = base + vec2(x, y);
			float d = distance(q, c + 0.15 + 0.7 * hash(c));
			if (d < near) {
				second = near;
				near = d;
				id = c;
			} else if (d < second) {
				second = d;
			}
		}
	}
	vec2 h = hash(id + 3.0);
	float turn = h.x * 3.1;
	vec2 u = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	vec2 size = vec2(92.0 + 50.0 * h.y, 48.0 + 26.0 * h.x);
	float strip = floor(u.x / size.x);
	u.y += hash(vec2(strip, h.x)).x * size.y;
	vec2 cell = vec2(strip, floor(u.y / size.y));
	vec2 inside = fract(u / size) * size;
	vec2 gap = min(inside, size - inside);
	float edge = min(min(gap.x, gap.y), (second - near) * 80.0);
	vec2 k = hash(cell + id * 7.0);
	vec3 col = mix(field_a, field_b, smoothstep(0.2, 0.8, k.x));
	col = mix(col, field_c, step(0.72, k.y) * 0.8);
	float plough = sin((k.x > 0.5 ? inside.x : inside.y) * 1.25);
	col *= 1.0 + plough * 0.022 + (n(p / 90.0) - 0.5) * 0.16 + (n(p / 24.0) - 0.5) * 0.1;
	float tame = 1.0 - smoothstep(0.12, 0.4, max(m.r, max(m.g, m.b)));
	vec3 rough = mix(field_a, field_b, n(p / 260.0)) * (0.92 + 0.2 * n(p / 40.0));
	col = mix(rough, col, tame);
	float lines = (1.0 - smoothstep(0.8, 3.4, edge)) * tame;
	col = mix(col, hedge, lines * 0.55);

	col = mix(col, hill_top, smoothstep(0.25, 0.9, m.r) * 0.75);
	col = mix(col, wood, smoothstep(0.32, 0.55, m.g) * 0.92);
	col = mix(col, hill_top * 0.92, smoothstep(0.3, 0.62, m.b) * 0.7);

	float e = 4.0;
	float here = height(p);
	vec3 normal = normalize(vec3(here - height(p + vec2(e, 0.0)), here - height(p + vec2(0.0, e)), e * 0.95));
	float light = dot(normal, sun) / sun.z;

	float cover = snow * smoothstep(0.08, 0.42, n(p / 120.0) * 0.5 + n(p / 33.0) * 0.25 + 0.22 - lines * 0.35 + (normal.z - 0.8) * 0.3);
	col = mix(col, vec3(0.84, 0.865, 0.89), cover * mix(0.88, 0.6, smoothstep(0.4, 0.6, m.g)));
	col *= mix(1.0, 0.84, wet);
	col *= clamp(1.0 + (light - 1.0) * 0.72, 0.52, mix(1.22, 1.1, snow));
	COLOR = vec4(col, 1.0);
}
