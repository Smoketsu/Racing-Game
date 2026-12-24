shader_type spatial;
render_mode unshaded, cull_disabled;

// Each cat hops at its own moment, stretching on the way up. COLOR is shading times the coat colour.
void vertex() {
	float beat = TIME*5.4 + float(INSTANCE_ID)*2.399;
	float hop = max(0.0, sin(beat));
	VERTEX.y = VERTEX.y*(1.0 + .08*hop) + .75*hop;
	VERTEX.x += .10*VERTEX.y*sin(beat*.5);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) ALBEDO = pow(ALBEDO, vec3(2.2));
}
