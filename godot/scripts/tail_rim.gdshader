shader_type spatial;
render_mode unshaded, cull_front;
#include "res://scripts/swish.gdshaderinc"

void vertex() {
	VERTEX += swish(UV.x, TIME) + .014 * NORMAL;
}

void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? vec3(.153,.098,.192) : vec3(.02,.01,.031);
}
