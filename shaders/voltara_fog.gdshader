shader_type canvas_item;
uniform vec2 clearings[24];
uniform int count;
void fragment() {
	float nearest = 1.0;
	for (int i=0; i<24; i++) {
		if (i>=count) break;
		vec2 delta = UV-clearings[i];
		nearest = min(nearest, dot(delta,delta));
	}
	float fog = smoothstep(0.008,0.041,nearest);
	vec3 town = texture(TEXTURE,UV).rgb;
	COLOR = vec4(mix(town, vec3(0.025,0.054,0.105) + town*0.095, fog),1.0);
}
