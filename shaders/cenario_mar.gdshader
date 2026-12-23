shader_type spatial;
// O mar à volta do barco: ondas, o céu refletido e o caminho do sol, a perder-se no horizonte.
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 deep = vec3(0.03, 0.26, 0.36);
uniform vec3 crest = vec3(0.16, 0.60, 0.64);
uniform vec3 air = vec3(1.0, 0.85, 0.66);
uniform vec3 sun_color = vec3(1.0, 0.86, 0.6);
uniform float sun_side = 0.1;
uniform float glitter = 1.0;
uniform sampler2D ruido : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float swell(vec2 p) {
	return texture(ruido, p * 0.021 + vec2(TIME * 0.011, TIME * 0.006)).r * 0.6 + texture(ruido, p.yx * 0.067 - vec2(TIME * 0.018, -TIME * 0.012)).r * 0.4;
}

void fragment() {
	vec3 way = at - CAMERA_POSITION_WORLD;
	float far = length(way);
	float near = 1.0 - smoothstep(10.0, 90.0, far);
	float h = swell(at.xz);
	vec2 slope = vec2(swell(at.xz + vec2(0.7, 0.0)) - h, swell(at.xz + vec2(0.0, 0.7)) - h);
	vec3 c = mix(deep, crest, smoothstep(0.40, 0.78, h) * mix(0.35, 0.9, near));
	float graze = pow(1.0 - clamp(-normalize(way).y, 0.0, 1.0), 4.0);
	c = mix(c, air, clamp(graze * 0.55 + slope.y * 2.0 * near, 0.0, 0.75));
	float path = exp(-pow((way.x / max(-way.z, 1.0) - sun_side) * 7.0, 2.0));
	float spark = smoothstep(0.62, 0.80, texture(ruido, at.xz * 0.16 + vec2(TIME * 0.03, -TIME * 0.02)).g + slope.x * 1.6);
	c += sun_color * path * (0.16 + spark * 0.9) * glitter;
	float foam = smoothstep(0.74, 0.86, h + (texture(ruido, at.xz * 0.11).b - 0.5) * 0.14) * near;
	c = mix(c, vec3(0.94, 0.98, 0.97), foam * 0.55);
	ALBEDO = mix(c, air, smoothstep(30.0, 260.0, far));
}
