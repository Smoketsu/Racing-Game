// The base stays attached to the hips. A wave travels out along the curl.
// Use the same displacement for the silhouette and its painted surface.
uniform float phase = 0.;
vec3 swish(float u, float time) {
	float t = 3.7 * time + phase - 2.3 * u;
	return u*u * vec3(.085*sin(t), .059*cos(t), .083*cos(t*.89));
}
