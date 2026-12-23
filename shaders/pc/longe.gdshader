shader_type spatial;
// O chão que continua para lá do cenário de uma arena, na versão para PC (pc_look.gd, world_around), até se perder na névoa.
render_mode unshaded, shadows_disabled, fog_disabled;
uniform vec3 cor_a : source_color = vec3(0.4, 0.7, 0.3);
uniform vec3 cor_b : source_color = vec3(0.3, 0.6, 0.25);
uniform vec3 ar : source_color = vec3(0.85, 0.92, 0.95);
uniform float some = 300.0;
uniform sampler2D ruido : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float far = length(at - CAMERA_POSITION_WORLD);
	float n = texture(ruido, at.xz * 0.006).r * 0.5 + texture(ruido, at.xz * 0.027 + 0.4).g * 0.3 + texture(ruido, at.xz * 0.12).b * 0.2;
	vec3 c = mix(cor_a, cor_b, smoothstep(0.30, 0.70, n));
	ALBEDO = mix(c, ar, pow(smoothstep(8.0, some, far), 0.7));
}
