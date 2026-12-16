// Stable rays move outwards with acceleration. Leave a clear window for the road.
shader_type canvas_item;

uniform float flow = 0.0;
uniform float travel_phase = 0.0;
uniform float rush = 0.0;
uniform float flash = 0.0;
uniform float strength = 0.0;

void fragment() {
	vec2 p = UV - vec2(.5,.46);
	if (flow > 0.0) p.y += .06;
	float r = length(p);
	float wedge = (atan(p.y, p.x+.00001) / 6.2831853 + .5) * 68.0;
	float seed = fract(sin(floor(wedge) * 91.7) * 43758.5);
	float phase = fract(TIME * (1.65+seed) + seed*7.4);
	// Short threads at the sides, longer, faster strokes at boost pace.
	// Use distance rather than multiplying global TIME by a varying speed.
	if (flow > 0.0) phase = fract(travel_phase + seed*7.4);
	float streak = abs(fract(wedge)-.5);
	float line = 1.0 - smoothstep(.015,.095,streak);
	float head = .29 + phase*.53;
	float trail = smoothstep(head-.22,head,r) * (1.0-smoothstep(head,head+.045,r));
	float edge = smoothstep(.24,.43,r);
	if (flow > 0.0) {
		float side = smoothstep(.18,.43,abs(p.x));
		edge *= .40 + .60*side;
		float fine = 1.0 - smoothstep(.012,.07,abs(fract(wedge)-.18));
		float tip = .32 + .48*fract(travel_phase*2.0+seed*3.8);
		float tail = smoothstep(tip-.17,tip,r)*(1.0-smoothstep(tip,tip+.024,r));
		line = line*trail + .76*fine*tail*side*flow;
		trail = 1.0;
	}
	vec3 hue = mix(vec3(.32,1.,.92),vec3(1.,.65,.22),smoothstep(.36,.62,rush));
	hue = mix(hue,vec3(.82,.48,1.),smoothstep(.70,.96,rush));
	vec3 ink = mix(mix(vec3(1.),vec3(.7,1.,.96),seed),hue,smoothstep(.01,.28,rush)*.86);
	float rim = smoothstep(.42,.54,abs(p.x))*flash*.54;
	float trace = smoothstep(.28,.51,r)*rush*.09;
	COLOR = vec4(mix(ink,vec3(.48,1.,.93),flash),min(1.,line*trail*edge*strength+rim+trace));
}
