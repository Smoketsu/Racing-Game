shader_type spatial;
render_mode unshaded, cull_disabled;

// UV.x goes across the road, UV.y is metres along the racing line.
// UV2 carries the road half width and a soft shadow under the tunnels.
uniform vec4 paint : source_color;
uniform vec4 accent : source_color;
uniform vec4 lamps : source_color;

void fragment() {
	float x = abs(UV.x);
	float m = x * UV2.x;
	float y = UV.y;
	float edge = UV2.x - m;
	float fade = 1.0 - smoothstep(0.24, 1.5, fwidth(y));
	vec3 asphalt = paint.rgb * (1.09 - 0.26 * x*x);
	asphalt *= 1.0 - 0.075 * smoothstep(0.8, 1.0, cos(m * 2.31 + sin(y * .083)));
	asphalt *= 1.0 + 0.042 * cos(y * 0.19) + .033 * cos(y * .081 + m * .39);
	float tread = abs(fract((y - m * .45) / 7.6) - .5);
	asphalt *= 1.0 - fade * 0.1 * smoothstep(.44,.49,tread) * smoothstep(.56,.98,x);
	// Paired lane stitches, with a contrasting border on the outside.
	if (edge < 1.9) asphalt = mix(asphalt, accent.rgb, .32);
	if (edge < 1.49 && edge > 1.23) asphalt = vec3(.97,.94,.87);
	if (abs(x-.42)<.008 && fract(y / 11.4)<.36) asphalt = mix(asphalt, vec3(1.), .55*fade);
	asphalt = mix(asphalt, asphalt * .61 + lamps.rgb * .07, UV2.y);
	ALBEDO = asphalt;
}
