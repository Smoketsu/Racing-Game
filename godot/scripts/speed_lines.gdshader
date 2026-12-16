// Stable rays move outwards with acceleration. Leave a clear window for the road.
shader_type canvas_item;

uniform float rush = 0.0;
uniform float flash = 0.0;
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
	vec3 hue = mix(vec3(.32,1.,.92),vec3(1.,.65,.22),smoothstep(.36,.62,rush));
	hue = mix(hue,vec3(.82,.48,1.),smoothstep(.70,.96,rush));
	vec3 ink = mix(mix(vec3(1.),vec3(.7,1.,.96),seed),hue,smoothstep(.01,.28,rush)*.86);
	float rim = smoothstep(.42,.54,abs(p.x))*flash*.54;
	float trace = smoothstep(.28,.51,r)*rush*.09;
	COLOR = vec4(mix(ink,vec3(.48,1.,.93),flash),min(1.,line*trail*edge*strength+rim+trace));
}
