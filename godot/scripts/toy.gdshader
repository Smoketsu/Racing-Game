shader_type spatial;
// Cats, karts and wheels: soft toy shading over plain colour, with pictures (a cat's face, a kart's badges) laid on top.
render_mode unshaded;

#include "res://scripts/swish.gdshaderinc"
uniform bool tail = false;  // a tail: UV.x runs from hip to tip and it has no picture
uniform sampler2D picture : filter_linear_mipmap, repeat_disable, hint_default_transparent;  // colours already multiplied by their opacity

void vertex() {
	if (tail) VERTEX += swish(UV.x, TIME);
}

void fragment() {
	// glTF vertex paint is linear. The pictures and the phone-compatible renderer's output are sRGB.
	vec3 pigment = max(1.055 * pow(COLOR.rgb, vec3(1.0 / 2.4)) - 0.055, vec3(0.0));
	vec4 print = texture(picture, UV);
	if (!tail && UV.x >= 0.0) {  // -1 marks plain colour
		if (print.a < .04) discard;  // the see-through part of a decal
		pigment = pigment * (1.0 - print.a) + print.rgb;
	}
	float key = dot(NORMAL, normalize(vec3(-.45, .76, .48)));  // light from the upper left of the picture
	float edge = pow(1.0 - max(0., dot(NORMAL, VIEW)), 3.0);  // 1 at the silhouette
	vec3 shade = mix(vec3(.74, .70, .84), vec3(1.03, 1.01, .97), smoothstep(-.55, .60, key));
	vec3 lit = pigment * shade + vec3(.13, .10, .10) * edge + vec3(.10, .09, .08) * smoothstep(.86, .99, key);
	ALBEDO = OUTPUT_IS_SRGB ? lit : pow(lit, vec3(2.2));
}
