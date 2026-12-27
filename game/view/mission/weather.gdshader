shader_type canvas_item;
// Rain or fog over the drawn level. It doesn't move by itself: no TIME here, or the screen would be drawn all the time.
uniform sampler2D paper : repeat_enable, filter_linear_mipmap;
uniform bool is_fog;
uniform vec4 mist : source_color;
uniform vec4 drops : source_color;
uniform float far;  // how far yours see, in pixels of the picture
uniform float flat_;  // how much a circle on the ground is squeezed
uniform vec2 eyes[12];
uniform int count = 0;
varying vec2 place;

void vertex() {
	place = VERTEX;
}

float chance(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

// Slanting strokes of a pen, one in most cells.
float strokes(vec2 at, vec2 size) {
	at.x += at.y * 0.32;
	vec2 cell = floor(at / size);
	at.y += size.y * chance(vec2(cell.x, 3.0));
	cell.y = floor(at.y / size.y);
	vec2 in_ = at - cell * size;
	float dice = chance(cell);
	float width = 1.3 + fwidth(at.x) * 0.5;
	float side = abs(in_.x - size.x * (0.2 + 0.6 * chance(cell + 7.0)));
	float long_ = size.y * (0.25 + 0.4 * dice);
	float along = smoothstep(0.0, long_ * 0.4, in_.y) * (1.0 - smoothstep(long_ * 0.9, long_, in_.y));
	return step(0.3, dice) * along * (1.0 - smoothstep(width * 0.5, width * 1.5, side));
}

void fragment() {
	if (is_fog) {
		float near = 1e9;
		for (int i = 0; i < count; i++) {
			vec2 away = place - eyes[i];
			away.y /= flat_;
			near = min(near, length(away));
		}
		float wisps = texture(paper, place / vec2(5200.0, 2600.0)).r * 0.6 + texture(paper, place / vec2(1900.0, 1100.0) + 0.37).r * 0.4;
		float thick = smoothstep(far * 0.86, far * 1.08, near + (wisps - 0.5) * far * 0.25);
		COLOR = vec4(mist.rgb, mix(0.06, 0.62 + 0.5 * (wisps - 0.5), thick));
	} else {
		float line = max(strokes(place, vec2(46.0, 210.0)), 0.7 * strokes(place + 91.0, vec2(33.0, 150.0)));
		COLOR = vec4(drops.rgb, 0.13 + 0.42 * line);
	}
}
