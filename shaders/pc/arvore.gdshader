shader_type spatial;
// As árvores ao longe, à volta das arenas ao ar livre, na versão para PC (pc_look.gd, woods): copa ao sol e à sombra, tronco, e a
// mesma névoa do chão em que estão.
render_mode unshaded, shadows_disabled, fog_disabled;
uniform vec3 copa : source_color = vec3(0.35, 0.60, 0.26);
uniform vec3 tronco : source_color = vec3(0.42, 0.30, 0.20);
uniform vec3 ar : source_color = vec3(0.85, 0.92, 0.95);
uniform vec3 sol = vec3(0.35, 0.42, -0.84);
uniform vec3 sol_cor : source_color = vec3(1.0, 0.93, 0.80);
uniform float some = 420.0;
uniform sampler2D ruido : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 at;
varying vec3 para_fora;
varying float alto;
varying float pau;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	para_fora = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	alto = clamp((VERTEX.y - 0.9) / 2.2, 0.0, 1.0);
	pau = step(length(VERTEX.xz), 0.17) * step(VERTEX.y, 1.3);
}

void fragment() {
	vec3 n = normalize(para_fora);
	float luz = smoothstep(-0.25, 0.85, dot(n, normalize(sol)));
	vec3 folhas = copa * COLOR.rgb * mix(0.46, 1.12, luz) * mix(0.66, 1.10, alto) * mix(vec3(1.0), sol_cor * 1.10, luz * 0.6);
	folhas *= mix(0.70, 1.24, texture(ruido, at.xz * 0.19 + at.y * 0.15).r * 0.55 + texture(ruido, at.xy * 0.47 + at.z * 0.36).g * 0.45);
	vec3 c = mix(folhas, tronco * mix(0.55, 1.0, luz), pau);
	ALBEDO = mix(c, ar, smoothstep(40.0, some, length(at - CAMERA_POSITION_WORLD)) * 0.92);
}
