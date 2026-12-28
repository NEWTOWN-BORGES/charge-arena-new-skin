shader_type spatial;
// A erva e as florinhas do jardim do BROTO EM FLOR (scripts/fight/fight_garden.gd): crescem quando a onda lhes chega, dobram-se debaixo
// de quem passa e baloiçam ao vento. As cores são daqui; das malhas (tools/blender/luta_flora.py) só vem de que é feita cada face.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
uniform vec2 centro = vec2(0.0);
uniform float onda = 0.0;                       // até onde o jardim já chegou
uniform vec3 pe_a = vec3(99.0);
uniform vec3 pe_b = vec3(99.0);
uniform float noite = 0.0;
uniform vec4 corte = vec4(0.0);                 // a fronteira com o mundo do outro, e a onda dele (ver fight_tapete.gdshader)
uniform vec3 outra = vec3(0.0);
varying vec3 cor;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float k = clamp((onda - distance(base.xz, centro)) / 1.5, 0.0, 1.0);
	if (corte.w != 0.0) {
		k *= 1.0 - clamp((outra.z - distance(base.xz, outra.xy)) / 1.5, 0.0, 1.0) * smoothstep(1.3, 0.3, dot(base.xz, corte.xy) - corte.z);
	}
	k *= 1.0 + 1.6 * (1.0 - k) * k;                // rebenta, passa um bocadinho e assenta
	vec3 p = (VERTEX - base) * k;
	float alto = max(p.y, 0.0);
	float grande = length(MODEL_MATRIX[1].xyz);
	p.xz += vec2(sin(TIME * 1.9 + base.x * 0.9 + base.z * 0.5), cos(TIME * 1.5 + base.z * 0.8)) * 0.16 * alto;
	for (int i = 0; i < 2; i++) {
		vec3 pe = i == 0 ? pe_a : pe_b;
		vec2 foge = base.xz - pe.xz;
		float perto = length(foge);
		float n = (1.0 - smoothstep(0.20, 0.95, perto)) * (1.0 - smoothstep(0.4, 1.4, pe.y));
		p.xz += foge / max(perto, 0.05) * n * alto * 0.95;
		p.y -= n * alto * 0.60;
	}
	VERTEX = base + p;
	float t = clamp((VERTEX.y - base.y) / max(grande * max(k, 0.05), 0.001), 0.0, 1.0);
	float r = INSTANCE_CUSTOM.y;
	if (COLOR.a > 0.65 && COLOR.a < 0.75) {
		// Pétalas: brancas, cor-de-rosa, amarelas e lilases.
		vec3 tom = r < 0.34 ? vec3(1.0, 0.97, 0.93) : (r < 0.68 ? vec3(1.0, 0.66, 0.82) : (r < 0.86 ? vec3(1.0, 0.87, 0.50) : vec3(0.86, 0.76, 1.0)));
		cor = mix(tom * vec3(0.94, 0.74, 0.80), tom, smoothstep(0.0, 0.7, COLOR.r));
	} else if (COLOR.a < 0.45) {
		cor = vec3(1.0, 0.80, 0.28);
	} else {
		cor = mix(vec3(0.44, 0.62, 0.30), mix(vec3(0.72, 0.86, 0.46), vec3(0.86, 0.92, 0.62), r), t);
	}
	cor *= 1.0 - 0.55 * noite;
}

void fragment() {
	ALBEDO = cor;
}
