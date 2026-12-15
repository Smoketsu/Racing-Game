shader_type spatial;
render_mode unshaded, cull_disabled;

// The CPU positions the stripe from race time. TIME only animates the lights.
uniform float offset;
uniform float half_width = 3.0;
uniform vec4 paint : source_color;
void fragment() {
	float x = abs(UV.x - offset) / half_width;
	if (x > 1.0) discard;
	float phase = fract(UV.y*3.0 + x*.42 - TIME*1.7);
	vec3 base = mix(paint.rgb * .54, paint.rgb, 1.0 - x*.55);
	if (x > .88 || (phase < .31 && x < .75)) base = vec3(1.,.97,.84);
	if (x > .96 || UV.y < .035 || UV.y > .965) base = paint.rgb*.33;
	ALBEDO = base;
}
