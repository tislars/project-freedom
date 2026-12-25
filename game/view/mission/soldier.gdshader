shader_type canvas_item;
// A soldier stands upright on the spot of his feet. Per pixel: if the level is higher there than he is, it stands in front of him.
// Then only a faint shape is left.
uniform sampler2D heights : filter_linear;
uniform vec4 frame;  // corner and size of the level's picture
uniform vec2 foot;
uniform float lying = -1.0;  // his height in metres when he lies down
uniform vec4 shape : source_color;
varying vec2 place;

const float UPRIGHT = 61.707;  // pixels of the picture for each metre up: 96 * cos 50

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec4 c = COLOR;
	float body = smoothstep(0.66, 0.90, c.a);  // his shadow is never this dark
	float own = lying >= 0.0 ? lying : max(-place.y, 0.0) / UPRIGHT;
	float level = texture(heights, (foot + place - frame.xy) / frame.zw).r * 12.75;
	float hidden = smoothstep(0.15, 0.30, level - own * body);
	COLOR = mix(c, vec4(shape.rgb, shape.a * body), hidden);
}
