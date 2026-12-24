shader_type spatial;
// The soft outline of a toy: a slightly swollen copy drawn inside-out, in a deep shade of the toy's own colour.
render_mode unshaded, cull_front;

#include "res://scripts/swish.gdshaderinc"
uniform bool tail = false;  // a tail: UV.x runs from hip to tip
uniform float width = 0.016;  // how far the outline stands out (m, before the model is scaled)

void vertex() {
	if (tail) VERTEX += swish(UV.x, TIME);
	VERTEX += width * NORMAL;
}

void fragment() {
	vec3 pigment = max(1.055 * pow(COLOR.rgb, vec3(1.0 / 2.4)) - 0.055, vec3(0.0));
	vec3 ink = mix(vec3(.17, .10, .22), pigment * vec3(.62, .50, .62), .55);
	ALBEDO = OUTPUT_IS_SRGB ? ink : pow(ink, vec3(2.2));
}
