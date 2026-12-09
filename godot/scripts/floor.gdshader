// The two-colour pattern of floors and walls, worked out from where each point is in the world so it lines up everywhere.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 a : source_color = vec4(1.0); // main colour
uniform vec4 b : source_color = vec4(0.8); // second tile, seams or stripe
uniform float tile = 40.0; // the pattern repeats every this many metres
uniform int kind = 0; // 0 plain, 1 checker, 2 planks, 3 stripes, 4 bricks
uniform bool upright = false; // true on a wall: the pattern runs along the wall and up it, not across the floor

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = (upright ? vec2(world.x + world.z, world.y) : world.xz) / tile; // (the game's walls run along x or along z, so x + z is distance along either)
	if (upright && kind == 2) {
		// boards on a wall stand upright, like a fence or panelling: a seam every sixth of a tile, and one rail along the top
		ALBEDO = mix(a.rgb, b.rgb, (fract(p.x * 6.0) < 0.08 || fract(p.y) > 0.93) ? 1.0 : 0.0);
	} else {
	float m = 0.0; // 0 = colour a, 1 = colour b
	float mean = 0.5; // how much of the pattern is colour b on average
	if (kind == 1) {
		m = mod(floor(p.x * 2.0) + floor(p.y * 2.0), 2.0);
	} else if (kind == 2 || kind == 4) {
		float seam = kind == 2 ? 0.03 : 0.07; // planks have thin seams, bricks thick mortar
		float row = floor(p.y * 4.0);
		vec2 q = fract(vec2(p.x * (kind == 2 ? 1.0 : 2.0) + row * 0.37, p.y * 4.0)); // each row is shifted along, so the joints stagger
		m = (q.y < seam * 2.0 || q.x < seam) ? 1.0 : 0.0;
		mean = seam * 3.0;
	} else if (kind == 3) {
		m = step(0.5, fract(p.x));
	}
	// Far away, where a tile is only a few pixels, the pattern fades to its average colour instead of shimmering.
	float small = (kind == 1 ? 2.0 : (kind == 3 ? 1.0 : 4.0)) * max(fwidth(p.x), fwidth(p.y)); // pattern cells per pixel
	m = mix(m, mean, smoothstep(0.25, 0.7, small));
	if (kind == 0) {
		m = 0.0;
	}
	ALBEDO = mix(a.rgb, b.rgb, m);
	}
}
