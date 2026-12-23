shader_type sky;
// The studio the robots are lit in: a quiet dome, blue above and slate below, with the horizon between them. The same curve
// as the engine's procedural sky, without its sun: a sky that reads the lights is baked again whenever one of them changes.
uniform vec3 top : source_color = vec3(0.447, 0.616, 0.831);
uniform vec3 horizon : source_color = vec3(0.725, 0.835, 0.937);
uniform vec3 ground_horizon : source_color = vec3(0.439, 0.541, 0.678);
uniform vec3 ground : source_color = vec3(0.153, 0.243, 0.357);

void sky() {
	float up = clamp(1.0 - acos(clamp(EYEDIR.y, -1.0, 1.0)) / 1.5707963, -1.0, 1.0);
	vec3 above = mix(horizon, top, clamp(1.0 - pow(1.0 - max(up, 0.0), 1.0 / 0.15), 0.0, 1.0));
	vec3 below = mix(ground_horizon, ground, clamp(1.0 - pow(1.0 + min(up, 0.0), 1.0 / 0.02), 0.0, 1.0));
	COLOR = up >= 0.0 ? above : below;
}
