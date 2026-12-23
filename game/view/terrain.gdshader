shader_type canvas_item;
// Paints the ground once per battle: fields, hills, forest floor and light on the relief. Alpha 1 is land;
// the river is drawn over it later with alpha 0.
render_mode blend_disabled;

uniform sampler2D kinds : filter_nearest, repeat_disable; // One pixel per hex: hill, forest, village, and how far inside a hill.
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

// Soft amounts of hill, forest and village around this place, and the height of the hill.
vec4 mass(vec2 p) {
	float row = (p.y - TOP) / W / 0.866 - 0.667;
	vec4 sum = vec4(0.0);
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
			vec4 kind = texture(kinds, (cell + 0.5) / cells);
			sum += (cell == vec2(c, r) ? kind : vec4(kind.r, 0.0, 0.0, kind.a)) * k;
			all += k;
		}
	}
	return sum / all;
}

// Noise with sharp crests, 0 to 1.
float ridge(vec2 p) {
	float r = 2.0 * smooth_n(p) - 1.0;
	return 1.0 - sqrt(r * r + 0.012);
}

// How much hill there is here, and how far up. Half is the edge of the hill hexes, a little frayed.
vec2 rise(vec2 p) {
	return mass(p + (vec2(smooth_n(p / 330.0), smooth_n(p / 330.0 + 0.5)) - 0.5) * 26.0).ra;
}

// The hill without its ridges, for the contour lines.
float dome(vec2 r) {
	return smoothstep(0.32, 0.7, r.x) * 6.0 + smoothstep(0.08, 1.05, r.y) * 36.0;
}

float height(vec2 p) {
	vec2 r = rise(p);
	return dome(r) + smoothstep(0.3, 0.8, r.y) * (26.0 * ridge(p / 900.0) + 7.0 * ridge(p / 330.0 + 0.4))
		+ smooth_n(p / 1700.0) * 34.0 + smooth_n(p / 620.0 + 0.3) * 7.0;
}

// The surface of a material: grass, wheat or ploughed earth. along: the place in the field, rows run along x.
float grain(vec2 p, vec2 along, vec3 material) {
	float grass = n(p / 46.0) * 1.5 + n(p / 17.0) * 0.8;
	float wheat = sin(along.y * 1.9) * 0.16 + n(along / vec2(90.0, 14.0)) * 1.5;
	float furrows = sin(along.y * 1.05) * 0.34 + n(p / 21.0) * 1.3;
	return dot(vec3(grass, wheat, furrows), material);
}

void fragment() {
	vec2 p = origin + UV * area;
	vec2 warp = (vec2(n(p / 500.0 + 0.2), n(p / 500.0 + 0.7)) - 0.5) * 46.0;
	vec4 m = mass(p + warp);
	vec2 bend = (vec2(smooth_n(p / 800.0 + 0.2), smooth_n(p / 800.0 + 0.7)) - 0.5) * 48.0;

	// Fields: big patches with their own direction, divided in strips.
	vec2 q = (p + bend) / 270.0;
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
	mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	vec2 u = spin * (p + bend);
	vec2 size = vec2(150.0 + 70.0 * h.y, 84.0 + 40.0 * h.x);
	float strip = floor(u.x / size.x);
	u.y += hash(vec2(strip, h.x)).x * size.y;
	vec2 cell = vec2(strip, floor(u.y / size.y));
	vec2 inside = fract(u / size) * size;
	vec2 gap = min(inside, size - inside);
	float edge = min(min(gap.x, gap.y), (second - near) * 130.0);
	vec2 k = hash(cell + id * 7.0);

	// What grows here. Grass creeps in from the edges, so fields end softly, and covers whatever is not a field.
	float tame = 1.0 - smoothstep(0.12, 0.4, max(m.r, max(m.g, m.b)));
	float crop = smoothstep(2.0, 11.0, edge + (n(p / 60.0) - 0.5) * 14.0) * tame;
	vec3 material = vec3(1.0 - crop, 0.0, 0.0);
	material += crop * (k.x < 0.48 ? vec3(1.0, 0.0, 0.0) : (k.x < 0.76 ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0)));
	vec3 col = mat3(field_a, field_b, field_c) * material;
	col *= 1.0 + (k.y - 0.5) * 0.14 * crop + (n(p / 210.0) - 0.5) * 0.22;
	col = mix(col, field_a * 0.92, material.x * smoothstep(0.5, 0.68, n(p / 74.0 + 0.3)) * 0.5);
	float lines = (1.0 - smoothstep(1.0, 4.5, edge + (n(p / 30.0) - 0.5) * 3.0)) * tame;
	col = mix(col, hedge, lines * mix(0.6, 0.35, snow));

	vec2 r = rise(p);
	float on_hill = smoothstep(0.42, 0.58, r.x);
	col = mix(col, mix(hill_top, field_a, 0.35 * n(p / 120.0)), on_hill * 0.85);
	col = mix(col, wood, smoothstep(0.32, 0.55, m.g) * 0.92);
	col = mix(col, hill_top * 0.92, smoothstep(0.3, 0.62, m.b) * 0.7);

	// The shape of the land, then the grain of the material on top.
	float e = 2.5;
	float here = height(p);
	vec2 slope = vec2(here - height(p + vec2(e, 0.0)), here - height(p + vec2(0.0, e))) / e;
	float g = grain(p, u, material);
	vec2 across = vec2(grain(p + vec2(1.0, 0.0), u + spin * vec2(1.0, 0.0), material), grain(p + vec2(0.0, 1.0), u + spin * vec2(0.0, 1.0), material));
	vec2 fine = (g - across) * mix(0.55, 0.3, snow);
	float steep = length(slope);
	vec3 normal = normalize(vec3(slope * 1.05 + fine, 1.0));
	float light = dot(normal, sun) / sun.z;

	float rock = on_hill * smoothstep(1.0, 1.4, steep + (n(p / 95.0) - 0.5) * 2.2);
	col = mix(col, vec3(0.49, 0.455, 0.37) * (0.75 + 0.6 * n(p / vec2(26.0, 15.0))), rock * 0.75);

	// Dark, wet earth where vehicles get stuck, and small puddles in its furrows.
	float mud = wet * tame * smoothstep(0.36, 0.62, smooth_n(p / 900.0 + 0.6) + material.z * 0.3 + (n(p / 70.0) - 0.5) * 0.25);
	col = mix(col, vec3(0.255, 0.205, 0.145), mud * 0.5);

	float cover = snow * (1.0 - rock * 0.6) * mix(0.93, 0.55, smoothstep(0.4, 0.6, m.g)) * (1.0 - 0.3 * lines);
	cover *= 1.0 - 0.22 * material.z * smoothstep(0.4, 0.62, n(p / 80.0));
	float drift = snow * tame * smoothstep(16.0, 5.0, edge) * (1.0 - lines);
	col = mix(col, vec3(0.80, 0.83, 0.865) + 0.05 * drift, cover);
	col *= mix(1.0, 0.92, wet);

	// Light on the slopes, and shade where the foot of a hill meets the land.
	col *= clamp(1.0 + (light - 1.0) * 0.68, 0.56, mix(1.24, 1.1, snow));
	col *= 1.0 - 0.24 * smoothstep(0.2, 0.45, r.x) * (1.0 - smoothstep(0.45, 0.62, r.x));

	// Contour lines, as on a staff map.
	float level = dome(r) / 8.0;
	float thick = length(vec2(dome(rise(p + vec2(1.0, 0.0))), dome(rise(p + vec2(0.0, 1.0)))) - dome(r)) / 8.0;
	float contour = 1.0 - smoothstep(0.5, 1.3, abs(fract(level) - 0.5) / max(thick, 0.004));
	col = mix(col, vec3(0.24, 0.19, 0.12), contour * smoothstep(0.42, 0.47, r.x) * 0.36);

	vec2 hole = floor(p / 23.0);
	vec2 shape = p - (hole + 0.3 + 0.4 * hash(hole)) * 23.0;
	shape = spin * shape * vec2(0.3, 0.62) + (n(p / 16.0) - 0.5) * 3.0;
	float puddle = wet * step(0.7, hash(hole + 5.0).x) * smoothstep(0.45, 0.6, mud) * (1.0 - smoothstep(0.6, 1.0, length(shape) / (1.6 + 2.0 * hash(hole + 9.0).x)));
	col = mix(col, vec3(0.15, 0.165, 0.17) + 0.2 * smoothstep(0.5, -1.8, shape.y), puddle * 0.7);
	COLOR = vec4(col, 1.0);
}
