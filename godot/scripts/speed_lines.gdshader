// Anime speed lines: thin white streaks round the edge of the screen, pointing at the middle, that flicker.
shader_type canvas_item;

uniform float strength = 0.0; // 0 = invisible, 1 = full (set by the game from the kart's speed)

void fragment() {
	vec2 p = UV - vec2(0.5);
	float angle = atan(p.y, p.x) / 6.2831853 + 0.5; // 0-1 round the screen
	float spin = floor(TIME * 24.0) * 0.137; // a new random-looking turn 24 times a second makes the lines flicker
	float cell = fract(angle * 46.0 + spin);
	float pick = fract(sin(floor(angle * 46.0 + spin) * 91.7) * 43758.5); // which cells have a line, and how thick
	float line = step(cell, 0.08 + 0.1 * pick) * step(0.45, pick);
	float edge = smoothstep(0.22, 0.42, length(p)); // nothing in the middle, where the kart is
	COLOR = vec4(1.0, 1.0, 1.0, line * edge * strength);
}
