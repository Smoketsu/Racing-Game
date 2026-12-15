shader_type spatial;
render_mode unshaded, cull_disabled;

// UV.x goes across the road, UV.y is metres along the racing line.
// UV2 carries the road half width and a soft shadow under the tunnels.
uniform vec4 paint : source_color;
uniform vec4 accent : source_color;
uniform vec4 lamps : source_color;
// Room materials stay quieter than playable strips and warning paint.
// All coordinates are in metres, so the pattern carries onto narrow cuts.
uniform int room = -1;

float seam(float x, float period, float width) {
	float d = abs(fract(x / period + .5) - .5) * period;
	return 1.0 - smoothstep(width * .45, width, d);
}

vec3 floor_finish(vec3 base, float x, float y) {
	float m = abs(x);
	if (room == 0 || room == 2) {
		// Glazed kitchen tiles and a smaller pool mosaic.
		float tile = room == 0 ? 6.0 : 3.25;
		float check = mod(floor(x/tile+.5) + floor(y/tile), 2.0);
		float grout = max(seam(x+tile*.5,tile,.14),seam(y,tile,.14));
		base *= 1.0 + check * .15 - grout * .32;
		if (room == 2) base += .035 * lamps.rgb * (1.0 + sin(x*.86 + cos(y*.54 + TIME)));
	} else if (room == 1 || room == 3) {
		// Diamond rug and patchwork quilt with double stitched borders.
		vec2 p = room == 1 ? vec2(x+y,x-y) : vec2(x,y);
		float check = mod(floor(p.x/7.0)+floor(p.y/7.0),2.0);
		base *= .94 + check * .13;
		float thread = max(seam(p.x,7.0,.15),seam(p.y,7.0,.15));
		base = mix(base,accent.rgb,thread * .2);
		if (abs(m-8.0) < .5 && fract(y/1.6) < .65) base *= 1.34;
	} else if (room == 4 || room == 6) {
		// Polished counter slats or attic boards with inset fasteners.
		float board = room == 4 ? 3.6 : 5.3;
		float row = floor(x/board);
		float z = y + mod(row,3.0)*8.0;
		base *= 1.0 + .07 * sin(4.5*x + sin(y*.48)) + .16 * mod(row,2.0);
		base *= 1.0 - .31 * max(seam(x,board,.12),seam(z,24.0,.13));
		if (room == 6) base += vec3(.11) * seam(x-.62,board,.24) * seam(z-.6,24.0,.24);
	} else if (room == 5) {
		// Alternating passes of the mower.
		base *= .96 + .18*mod(floor((y+x*.44)/9.0),2.0);
		base.g *= 1.18;
	} else if (room == 7) {
		base *= 1.0 + .07 * cos((y+x)*3.5);
		float stitches = seam(m-7.0,14.0,.18) + seam(m-7.6,14.0,.18);
		if (fract(y/1.42) < .63) base = mix(base,vec3(.9,.69,.36),.52*stitches);
	} else if (room == 8) {
		float wave = sin(x*.7+sin(y*.68+TIME)) + sin(y*.77+cos(x*.89-TIME));
		base += lamps.rgb * .14 * smoothstep(1.25,1.96,wave);
	} else if (room == 9) {
		vec2 q = abs(vec2(m-8.4,mod(y,14.0)-7.0));
		if (min(q.x,q.y) < .45 && max(q.x,q.y) < 1.4) base = mix(base, lamps.rgb, .32);
	} else if (room == 10) {
		if (m>6.9 && m<9.1) base = mix(base,mod(floor((y+m)/2.3),2.0) < .5 ? accent.rgb : vec3(1.0),.23);
	} else if (room == 11) {
		float offset = mod(floor(y/2.4),2.0)*2.4;
		base *= 1.0 - .37*max(seam(x+offset,4.8,.14),seam(y,2.4,.13));
		base.r *= 1.23;
	}
	return base;
}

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
	asphalt = mix(asphalt, floor_finish(asphalt, UV.x*UV2.x, y), fade);
	// Paired lane stitches, with a contrasting border on the outside.
	if (edge < 1.9) asphalt = mix(asphalt, accent.rgb, .32);
	if (edge < 1.49 && edge > 1.23) asphalt = vec3(.97,.94,.87);
	if (abs(x-.42)<.008 && fract(y / 11.4)<.36) asphalt = mix(asphalt, vec3(1.), .55*fade);
	asphalt = mix(asphalt, asphalt * .61 + lamps.rgb * .07, UV2.y);
	ALBEDO = asphalt;
}
