shader_type canvas_item;
// What the rules say about the ground, in one quad: red where they see you (hatched) or notice you (dots), blue where he can go, and the hexes of an action.
// The hexes come as a small picture, one pixel for CELL centimetres. It is softened here, so areas are round and not made of hexes.
uniform sampler2D danger : filter_linear, repeat_disable;  // r sees, g notices, b sneaks there, a walks there
uniform sampler2D marks : filter_linear, repeat_disable;  // r may be a target, g the lane or blast that is shown, b a lane that lies there, a the light at night
uniform sampler2D rooms : filter_linear, repeat_disable;  // r a part of a room that nobody sees, g where a lamp burns in the picture but not any more
uniform sampler2D touching : filter_linear, repeat_disable;  // r a target where it does something to an enemy you know
uniform sampler2D heights : filter_linear;
uniform vec4 frame;  // corner and size of the level's picture
uniform vec2 size;  // of the level, in centimetres
uniform vec4 red : source_color;
uniform vec4 blue : source_color;
uniform vec4 ink : source_color;
uniform float strength = 1.0;  // of the red
varying vec2 place;

void vertex() {
	place = VERTEX;
}

vec4 soft(sampler2D from, vec2 uv) {
	vec2 near = 18.0 / size;
	vec2 wide = 36.0 / size;
	vec4 sum = texture(from, uv) * 2.0;
	sum += texture(from, uv + vec2(near.x, 0.0)) + texture(from, uv - vec2(near.x, 0.0)) + texture(from, uv + vec2(0.0, near.y)) + texture(from, uv - vec2(0.0, near.y));
	sum += texture(from, uv + vec2(wide.x, wide.y) * 0.7) + texture(from, uv - vec2(wide.x, wide.y) * 0.7) + texture(from, uv + vec2(wide.x, -wide.y) * 0.7) + texture(from, uv - vec2(wide.x, -wide.y) * 0.7);
	return sum / 10.0;
}

// How much of a pattern line covers this pixel: `at` counts lines, `thick` is their share.
float line(float at, float thick) {
	float off = abs(fract(at) - 0.5) * 2.0;
	float blur = fwidth(at) * 2.0;
	return smoothstep(1.0 - thick - blur, 1.0 - thick + blur, off);
}

float edge(float value, float thick) {
	float far = abs(value - 0.5) / max(fwidth(value), 0.0001);
	return (1.0 - smoothstep(thick - 0.7, thick + 0.7, far)) * step(0.02, value) * step(value, 0.98);
}

void paint(inout vec4 under, vec4 over, float alpha) {
	alpha *= over.a;
	float a = alpha + under.a * (1.0 - alpha);
	under.rgb = a > 0.0 ? (over.rgb * alpha + under.rgb * under.a * (1.0 - alpha)) / a : over.rgb;
	under.a = a;
}

void fragment() {
	vec2 at = UV * size;
	vec4 d = soft(danger, UV);
	vec4 m = soft(marks, UV);
	vec4 c = vec4(0.0);
	// Where he can go: sneaking is the fuller blue, walking the paler, each with its own edge.
	float all = max(d.b, d.a);
	paint(c, blue, 0.13 * smoothstep(0.35, 0.65, d.a) + 0.24 * smoothstep(0.35, 0.65, d.b));
	paint(c, blue, 0.85 * edge(all, 1.6) * step(0.35, fract((at.x - at.y) / 70.0)));
	paint(c, blue, 0.9 * edge(d.b, 1.4));
	// A lamp that was put out: its glow in the picture goes.
	paint(c, vec4(0.09, 0.085, 0.075, 1.0), 0.55 * smoothstep(0.3, 0.7, soft(rooms, UV).g));
	// In the light they see you as by day: a warm glow with a pencilled edge.
	float light = smoothstep(0.3, 0.7, m.a);
	paint(c, vec4(1.0, 0.80, 0.38, 1.0), 0.20 * light);
	paint(c, vec4(1.0, 0.86, 0.55, 1.0), 0.55 * edge(m.a, 1.2) * step(0.45, fract((at.x + at.y) / 46.0)));
	// Nobody sees that part of the room: in shadow, with pencil strokes.
	float unseen = smoothstep(0.3, 0.7, texture(rooms, UV).r);
	paint(c, ink, 0.42 * unseen);
	paint(c, ink, 0.55 * line((at.x - at.y) / 26.0, 0.3 * unseen) * step(0.05, unseen));
	// They notice: small dots. They see: thick hatching.
	vec2 grid = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * at / 27.0;
	float far = length(fract(grid) - 0.5);
	float round_ = 0.27 * smoothstep(0.3, 0.75, d.g + d.r) * (1.0 - smoothstep(0.35, 0.6, d.r));
	float blur = fwidth(grid.x) * 0.8;
	paint(c, red, strength * 0.9 * (1.0 - smoothstep(round_ - blur, round_ + blur, far)) * step(0.02, round_));
	float sees = smoothstep(0.35, 0.65, d.r);
	paint(c, red, strength * 0.2 * sees);
	paint(c, red, strength * 0.95 * line((at.x + at.y) / 34.0, 0.42 * sees) * step(0.05, sees));
	// Targets on the ground.
	paint(c, blue, 0.10 * smoothstep(0.35, 0.65, m.r) + 0.20 * smoothstep(0.35, 0.65, soft(touching, UV).r));
	paint(c, ink, 0.9 * edge(m.r, 1.8) * step(0.4, fract((at.x - at.y) / 50.0)));
	float lies = max(m.g, m.b);
	paint(c, blue, 0.30 * smoothstep(0.35, 0.65, lies));
	paint(c, blue, 0.9 * line((at.x - at.y) / 40.0, 0.28 * smoothstep(0.35, 0.65, lies)) * step(0.05, lies));
	paint(c, blue, edge(lies, 1.8));
	// Crops, hedges and low walls let it through faintly: you can go into the crops, so you must see that.
	float high = texture(heights, (place - frame.xy) / frame.zw).r * 12.75;
	c.a *= mix(1.0, 0.45, smoothstep(0.15, 0.30, high)) * (1.0 - smoothstep(1.1, 1.4, high));
	COLOR = c;
}
