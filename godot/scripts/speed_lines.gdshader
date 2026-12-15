// Stable rays move outwards with acceleration. Leave a clear window for the road.
shader_type canvas_item;

uniform float strength = 0.0;

void fragment() {
	vec2 p = UV - vec2(.5,.46);
	float r = length(p);
	float wedge = (atan(p.y, p.x+.00001) / 6.2831853 + .5) * 68.0;
	float seed = fract(sin(floor(wedge) * 91.7) * 43758.5);
	float phase = fract(TIME * (1.65+seed) + seed*7.4);
	float streak = abs(fract(wedge)-.5);
	float line = 1.0 - smoothstep(.015,.095,streak);
	float head = .29 + phase*.53;
	float trail = smoothstep(head-.22,head,r) * (1.0-smoothstep(head,head+.045,r));
	float edge = smoothstep(.24,.43,r);
	COLOR = vec4(mix(vec3(1.),vec3(.7,1.,.96),seed), line*trail*edge*strength);
}
