shader_type spatial;
render_mode unshaded;

#include "res://scripts/swish.gdshaderinc"
uniform bool tail = false;
void vertex() {
	if (tail) VERTEX += swish(UV.x, TIME);
}

// glTF vertex paint is linear. The phone-compatible renderer outputs sRGB.
void fragment() {
	vec3 pigment = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		pigment = max(1.055 * pow(pigment, vec3(1.0 / 2.4)) - 0.055, vec3(0.0));
	}
	float key = dot(NORMAL, normalize(vec3(-.45, .76, .48)));
	float edge = pow(1.0 - max(0.,dot(NORMAL,VIEW)), 3.0);
	vec3 shade = mix(vec3(.62,.61,.73), vec3(1.02,.99,.94), smoothstep(-.3,.63,key));
	ALBEDO = pigment * shade + vec3(.1,.07,.05)*edge + vec3(.08,.07,.06)*smoothstep(.89,.99,key);
}
