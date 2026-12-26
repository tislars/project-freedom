shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Packs a picture as ASTC 4x4 (see pictures.gd): 16 bytes for each block of 4 x 4 pixels, written as 4 pixels next to each other.
// All sizes of the picture (mipmaps) follow each other, as Godot keeps them.
// A block has two colours and says for each pixel how far it is from one to the other. There are three kinds:
// solid (16 steps), see-through (8 steps), and see-through with 4 steps for the colour and 4 of its own for the alpha.
uniform sampler2D picture : filter_nearest_mipmap;
uniform ivec2 size;
uniform int wide;  // of the target, in pixels

const vec4 COLOUR = vec4(1.0, 1.0, 1.0, 0.0);

// The nearest value that a block can hold, as its lowest bits and a third (0, 1, 2) in bit 6 and 7. `fine` has 192 values, otherwise 48.
int code(float value, bool fine) {
	int v = int(clamp(value, 0.0, 255.0) + 0.5);
	int a = v >> 7;
	int u = a == 1 ? 255 - v : v;
	int i = min((u * 188 + 510) / 1020, 23);
	return a | (fine ? ((u >> 2) << 1) | (min(u & 3, 2) << 6) : ((i / 3) << 1) | ((i % 3) << 6));
}

float decode(int c, bool fine) {
	int k = (c >> 1) & 31;
	int u = fine ? k * 4 + (c >> 6) : (22 * (c >> 6) + 65 * k) >> 2;
	return float((c & 1) == 1 ? 255 - u : u);
}

vec4 decode4(ivec4 c, bool fine) {
	return vec4(decode(c.x, fine), decode(c.y, fine), decode(c.z, fine), decode(c.w, fine));
}

void put(inout uvec4 block, int at, int value) {
	int word = at >> 5;
	int shift = at & 31;
	block[word] |= uint(value) << uint(shift);
	if (shift > 24 && word < 3) {
		block[word + 1] |= uint(value) >> uint(32 - shift);
	}
}

// Five thirds in eight bits.
int thirds(int a, int b, int c, int d, int e) {
	int k = c == 2 ? (b == 2 ? 12 | a : 3 | (a << 2) | (b << 4)) : a | (b << 2) | (c << 4);
	return d == 2 && e == 2 ? (k & 3) | 28 | ((k >> 2) << 5) : e == 2 ? k | 96 | (d << 7) : k | (d << 5) | (e << 7);
}

// Finds two ends and the step of each pixel between them, for the channels that count. Returns how wrong it is.
float fit(vec4 p[16], vec4 much[16], float steps, bool fine, out ivec4 best_a, out ivec4 best_b, out int best_w[16]) {
	vec4 mean = vec4(0.0);
	vec4 all = vec4(0.00001);
	for (int i = 0; i < 16; i++) {
		mean += p[i] * much[i];
		all += much[i];
	}
	mean /= all;
	// The line through the colours: the direction in which they differ most.
	mat4 spread = mat4(0.0);
	for (int i = 0; i < 16; i++) {
		vec4 d = (p[i] - mean) * sqrt(much[i]);
		spread += outerProduct(d, d);
	}
	vec4 own = vec4(spread[0][0], spread[1][1], spread[2][2], spread[3][3]);
	float most = max(max(own.x, own.y), max(own.z, own.w));
	vec4 axis = own.x == most ? spread[0] : own.y == most ? spread[1] : own.z == most ? spread[2] : spread[3];
	for (int i = 0; i < 3; i++) {
		axis /= max(max(max(abs(axis.x), abs(axis.y)), max(abs(axis.z), abs(axis.w))), 0.001);
		axis = spread * axis;
	}
	axis /= max(length(axis), 0.001);
	float first = 1e9;
	float last = -1e9;
	for (int i = 0; i < 16; i++) {
		float t = dot((p[i] - mean) * much[i], axis) / max(dot(axis * axis, much[i]), 0.00001);
		if (dot(much[i], vec4(1.0)) > 0.01) {
			first = min(first, t);
			last = max(last, t);
		}
	}
	vec4 from = mean + axis * first;
	vec4 to = mean + axis * last;
	float best = 1e12;
	for (int round = 0; round < 2; round++) {
		ivec4 a = ivec4(code(from.x, fine), code(from.y, fine), code(from.z, fine), code(from.w, fine));
		ivec4 b = ivec4(code(to.x, fine), code(to.y, fine), code(to.z, fine), code(to.w, fine));
		vec4 start = decode4(a, fine);
		vec4 line = decode4(b, fine) - start;
		int w[16];
		float wrong = 0.0;
		vec4 aa = vec4(0.0);
		vec4 ab = vec4(0.0);
		vec4 bb = vec4(0.0);
		vec4 ax = vec4(0.0);
		vec4 bx = vec4(0.0);
		for (int i = 0; i < 16; i++) {
			float t = floor(clamp(dot((p[i] - start) * much[i], line) / max(dot(line * line, much[i]), 0.001), 0.0, 1.0) * steps + 0.5);
			w[i] = int(t);
			t /= steps;
			vec4 off = start + line * t - p[i];
			wrong += dot(off * off, much[i]);
			aa += much[i] * (1.0 - t) * (1.0 - t);
			ab += much[i] * (1.0 - t) * t;
			bb += much[i] * t * t;
			ax += much[i] * p[i] * (1.0 - t);
			bx += much[i] * p[i] * t;
		}
		if (wrong < best) {
			best = wrong;
			best_a = a;
			best_b = b;
			best_w = w;
		}
		// With these steps, which ends would have been best?
		vec4 det = aa * bb - ab * ab;
		vec4 sure = step(0.0001, det);
		det = max(det, 0.0001);
		from = mix(from, (ax * bb - bx * ab) / det, sure);
		to = mix(to, (bx * aa - ax * ab) / det, sure);
	}
	return best;
}

void fragment() {
	ivec2 at = ivec2(FRAGCOORD.xy);
	int index = at.y * wide + at.x;
	int nr = index >> 2;
	int level = 0;
	ivec2 now = size;
	ivec2 blocks = (now + 3) >> 2;
	while (nr >= blocks.x * blocks.y && level < 13) {
		nr -= blocks.x * blocks.y;
		level++;
		now = max(now >> 1, ivec2(1));
		blocks = (now + 3) >> 2;
	}
	ivec2 corner = ivec2(nr % blocks.x, nr / blocks.x) * 4;
	vec4 p[16];
	vec4 much[16];  // How much each channel counts: colour less where it is see-through.
	vec4 low = vec4(255.0);
	vec4 high = vec4(0.0);
	for (int i = 0; i < 16; i++) {
		p[i] = floor(texelFetch(picture, min(corner + ivec2(i & 3, i >> 2), now - 1), level) * 255.0 + 0.5);
		low = min(low, p[i]);
		high = max(high, p[i]);
	}
	uvec4 block = uvec4(0u);
	if (low == high || high.a == 0.0) {
		uvec4 c = uvec4(low) * 257u;  // One colour, exactly.
		block = uvec4(0xFFFFFDFCu, 0xFFFFFFFFu, c.r | (c.g << 16u), c.b | (c.a << 16u));
	} else {
		bool clear = low.a < 255.0;
		for (int i = 0; i < 16; i++) {
			much[i] = vec4(vec3(p[i].a * p[i].a / 65025.0), clear ? 1.0 : 0.0);
		}
		ivec4 a;
		ivec4 b;
		int w[16];
		float wrong = fit(p, much, clear ? 7.0 : 15.0, true, a, b, w);
		bool apart = false;
		int w2[16];
		if (clear) {
			vec4 colour[16];
			vec4 alpha[16];
			for (int i = 0; i < 16; i++) {
				colour[i] = much[i] * COLOUR;
				alpha[i] = vec4(0.0, 0.0, 0.0, 1.0);
			}
			ivec4 a1;
			ivec4 b1;
			ivec4 a2;
			ivec4 b2;
			int w1[16];
			float other = fit(p, colour, 3.0, false, a1, b1, w1) + fit(p, alpha, 3.0, false, a2, b2, w2);
			apart = other < wrong;
			if (apart) {
				a = ivec4(a1.xyz, a2.w);
				b = ivec4(b1.xyz, b2.w);
				w = w1;
			}
		}
		// The brighter end comes last, or it means something else.
		bool turned = dot(decode4(b, !apart), COLOUR) < dot(decode4(a, !apart), COLOUR);
		if (turned) {
			ivec4 keep = a;
			a = b;
			b = keep;
		}
		put(block, 0, (apart ? 1090 : clear ? 83 : 578) & 255);
		put(block, 8, (apart ? 1090 : clear ? 83 : 578) >> 8);
		put(block, 13, clear ? 12 : 8);
		int v[8] = int[8](a.x, b.x, a.y, b.y, a.z, b.z, clear ? a.w : 0, clear ? b.w : 0);
		int t0 = thirds(v[0] >> 6, v[1] >> 6, v[2] >> 6, v[3] >> 6, v[4] >> 6);
		int t1 = thirds(v[5] >> 6, v[6] >> 6, v[7] >> 6, 0, 0);
		int own = apart ? 4 : 6;  // bits of each value, and then its part of the thirds
		int third[8] = int[8](t0 & 3, (t0 >> 2) & 3, (t0 >> 4) & 1, (t0 >> 5) & 3, t0 >> 7, t1 & 3, (t1 >> 2) & 3, (t1 >> 4) & 1);
		int spot = 17;
		for (int i = 0; i < (clear ? 8 : 6); i++) {
			put(block, spot, (v[i] & 63) | (third[i] << own));
			spot += own + ((i % 5 == 2 || i % 5 == 4) ? 1 : 2);
		}
		if (apart) {
			put(block, 62, 3);
		}
		// The steps are written from the other end, back to front.
		int bits = apart ? 2 : clear ? 3 : 4;
		int most = (1 << bits) - 1;
		int top = 127;
		for (int i = 0; i < 16; i++) {
			for (int plane = 0; plane < (apart ? 2 : 1); plane++) {
				int s = plane == 0 ? w[i] : w2[i];
				s = turned ? most - s : s;
				for (int j = 0; j < bits; j++) {
					block[top >> 5] |= uint((s >> j) & 1) << uint(top & 31);
					top--;
				}
			}
		}
	}
	uint four = block[index & 3];
	COLOR = vec4(float(four & 255u), float((four >> 8u) & 255u), float((four >> 16u) & 255u), float(four >> 24u)) / 255.0;
}
