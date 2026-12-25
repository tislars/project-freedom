shader_type canvas_item;
// For what lies on the ground, such as rings and red dots: hidden behind everything that stands on it.
uniform sampler2D heights : filter_linear;
uniform vec4 frame;  // corner and size of the level's picture
uniform vec3 view = vec3(0.0, 0.0, 1.0);  // where the picture is on the canvas, and how large
varying vec2 place;

void vertex() {
	place = ((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - view.xy) / view.z;
}

void fragment() {
	COLOR.a *= 1.0 - smoothstep(0.15, 0.30, texture(heights, (place - frame.xy) / frame.zw).r * 12.75);
}
