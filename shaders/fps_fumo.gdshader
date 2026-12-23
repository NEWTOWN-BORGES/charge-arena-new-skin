shader_type spatial;
// O fumo de uma granada (fps_smoke.gd): folhas viradas para a câmara, com o miolo cheio e a beira desfeita por ruído que sobe.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float quanto = 1.0;
uniform float dentro = 0.0;
uniform vec3 claro : source_color = vec3(0.93, 0.86, 0.80);
uniform vec3 escuro : source_color = vec3(0.52, 0.50, 0.56);
varying float acaso;
varying float altura;

void vertex() {
	acaso = INSTANCE_CUSTOM.x;
	float vira = INSTANCE_CUSTOM.y * (TIME * 0.10) + acaso * 6.283;
	vec3 centro = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	centro += vec3(sin(TIME * 0.35 + acaso * 20.0), sin(TIME * 0.27 + acaso * 31.0) * 0.6, cos(TIME * 0.31 + acaso * 13.0)) * 0.12;
	float lado = length(MODEL_MATRIX[0].xyz);
	vec2 p = mat2(vec2(cos(vira), sin(vira)), vec2(-sin(vira), cos(vira))) * VERTEX.xy * lado;
	altura = clamp((centro.y + p.y * 0.5) * 0.32, 0.0, 1.0);
	VERTEX = centro + INV_VIEW_MATRIX[0].xyz * p.x + INV_VIEW_MATRIX[1].xyz * p.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	// (O ruído lido grande e esbatido: novelos, em vez de areia.)
	float n = textureLod(ruido, UV * 0.13 + vec2(acaso * 3.1, acaso * 7.7 - TIME * 0.008), 1.5).r * 0.62 + textureLod(ruido, UV * 0.30 + vec2(acaso * 5.3 + TIME * 0.012, acaso), 1.5).g * 0.38;
	float corpo = smoothstep(1.0, 0.18, r + (n - 0.5) * 1.1);
	float luz = clamp(0.28 + altura * 0.55 + (n - 0.5) * 0.8 - q.y * 0.16, 0.0, 1.0);
	ALBEDO = mix(escuro, claro, luz) * mix(1.0, 0.62, dentro);
	ALPHA = corpo * corpo * 0.86 * quanto;
}
