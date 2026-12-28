shader_type spatial;
// A poalha de luz que anda no ar de quem se transformou (scripts/fight/fight_forms.gd): pólen, brasas ou faíscas, conforme as cores e a
// pressa. Sobe devagar, cintila e está sempre virada para quem vê. INSTANCE_CUSTOM = quatro números ao acaso.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 caixa = vec3(16.0, 5.0, 16.0);
uniform float quanto = 0.0;
uniform float sobe = 0.5;
uniform float tamanho = 0.07;
uniform float estica = 1.0;                     // 1 = redondas; mais = riscos a subir
uniform vec3 cor_a = vec3(1.0, 0.92, 0.55);
uniform vec3 cor_b = vec3(1.0, 0.70, 0.85);
uniform vec4 corte = vec4(0.0);                 // com dois mundos: do outro lado da fronteira o ar é o do outro
uniform vec3 cor_c = vec3(1.0);
uniform vec3 cor_d = vec3(1.0);
varying vec3 cor;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float h = fract(r.y + TIME * sobe * (0.5 + r.w) / caixa.y);
	vec3 c = vec3((r.x * 2.0 - 1.0) * caixa.x + sin(TIME * (0.4 + r.w) + r.z * 30.0) * 0.6, h * caixa.y,
		(r.z * 2.0 - 1.0) * caixa.z + cos(TIME * (0.5 + r.w) + r.x * 30.0) * 0.6);
	float s = tamanho * (0.45 + 1.1 * fract(r.w * 5.3)) * smoothstep(0.0, 0.08, h) * smoothstep(1.0, 0.7, h) * step(fract(r.w * 9.1), quanto);
	bool meu = corte.w == 0.0 || dot(c.xz, corte.xy) > corte.z;
	cor = (meu ? mix(cor_a, cor_b, r.z) : mix(cor_c, cor_d, r.z)) * (0.55 + 0.45 * sin(TIME * (2.0 + 4.0 * r.x) + r.z * 40.0));
	VERTEX = c + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + mix(INV_VIEW_MATRIX[1].xyz, vec3(0.0, 1.0, 0.0), clamp(estica - 1.0, 0.0, 1.0)) * VERTEX.y * estica) * s;
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = max(1.0 - d, 0.0);
	ALBEDO = mix(cor, vec3(1.0), smoothstep(0.45, 0.0, d) * 0.7) * a * a;
}
