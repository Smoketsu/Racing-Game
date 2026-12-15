shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec4 paint : source_color;
uniform float strength = .7;
uniform float safe_center;
uniform float safe_half;
uniform float wind;
uniform bool burner;

void fragment(){
	float x = UV.x;
	float y = UV.y;
	float gap = abs(x-safe_center);
	float fade = 1.0 - smoothstep(.32, 2.4, fwidth(y));
	float intensity;
	if (abs(wind) > .01) {
		// Wind socks across the line, in the direction of the actual push.
		float v = x * sign(wind) + abs(fract(y / 6.) - .5) * 4.;
		intensity = smoothstep(.64,.72,fract(v*.22 - TIME * 1.6));
	} else if (burner) {
		float ring = length(mod(UV+vec2(3.5),vec2(7.))-vec2(3.5));
		intensity = .5 + .5 * cos(ring*5. - TIME*6.);
	} else {
		intensity = .5 + .5*sin(y*2.1+sin(x+TIME*1.5)*1.4+TIME*2.2);
	}
	intensity = mix(.35,intensity,fade);
	ALBEDO = mix(paint.rgb * .64, paint.rgb, intensity);
	ALPHA = strength * (.42+.58*intensity);
	if (safe_half > 0.0 && gap < safe_half) {
		ALBEDO = vec3(.43,1.,.76);
		ALPHA = (gap > safe_half-.29 ? .98 : .065) * min(1.,strength*2.);
	}
}
