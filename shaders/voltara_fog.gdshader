shader_type canvas_item;
uniform vec2 clearings[36];
uniform int count;
void fragment() {
	float nearest = 1.0;
	for (int i=0; i<36; i++) {
		if (i>=count) break;
		vec2 delta = UV-clearings[i];
		nearest = min(nearest, dot(delta,delta));
	}
	float fog = smoothstep(0.016,0.071,nearest);
	vec3 town = texture(TEXTURE,UV).rgb;
	COLOR = vec4(mix(town, vec3(0.025,0.061,0.115) + town*vec3(0.17,0.23,0.29), fog),1.0);
}
