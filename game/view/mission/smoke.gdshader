shader_type canvas_item;
// A row of smoke stands upright where its foot is. Where the level is higher than the smoke is at that pixel, it stands in front of it. As in soldier.gdshader.
uniform sampler2D heights : filter_linear;
uniform vec4 frame;  // corner and size of the level's picture
uniform float foot;  // where it stands in the picture, from the top
varying vec2 place;

const float UPRIGHT = 61.707;  // pixels of the picture for each metre up: 96 * cos 50

void vertex() {
	place = VERTEX;
}

void fragment() {
	float level = texture(heights, (vec2(0.0, foot) + place - frame.xy) / frame.zw).r * 12.75;
	COLOR.a *= 1.0 - smoothstep(0.3, 0.6, level - max(-place.y, 0.0) / UPRIGHT);
}
