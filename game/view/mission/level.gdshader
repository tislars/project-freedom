shader_type canvas_item;
// The drawn level, with the grain of paper. The grain is added here, so the pictures stay small.
uniform sampler2D paper : repeat_enable, filter_linear_mipmap;
varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	COLOR.rgb *= 1.0 + 0.24 * (texture(paper, place / 256.0).r - 0.5);
}
