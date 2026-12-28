shader_type spatial;
// As coisas do mundo de quem se transforma (scripts/fight/fight_world.gd; malhas de tools/blender/luta_mundos.py): metal, laca, pano e
// madeira, nuvem, papel aceso e luz, conforme o A da cor. CUSTOM0 = (o miolo para onde encolhe, a altura em que nasce); UV2 = (sombra
// cozida, quanto baloiça). Nas soltas (MultiMesh), INSTANCE_CUSTOM = (quanto falta para nascer, fase, tom, a batida: 0..1).
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, shadows_disabled, fog_disabled;
uniform float cresce = 1.0;
uniform float enxame = 0.0;           // 1 nas soltas
uniform float bate = 0.0;             // a batida de uma peça só
uniform float noite = 0.0;
uniform float boia = 0.0;             // metros a que sobe e desce
uniform float gira = 0.0;             // voltas por segundo sobre si
uniform float foge = 0.0;             // 1: encolhe-se à volta dos pés de quem luta
uniform vec3 pe_a = vec3(99.0);
uniform vec3 pe_b = vec3(99.0);
uniform vec3 tinge = vec3(1.0);
uniform vec4 ar = vec4(0.0);           // quanto se perde na cor do ar, ao longe (no hangar)
uniform vec3 luzes = vec3(1.0, 0.86, 0.42);   // a cor de que se acende
uniform vec3 corada = vec3(1.0, 0.86, 0.80);  // a cor com que as nuvens (ou a espuma) se tingem
uniform float volta = 0.0;            // as que andam às voltas ao campo: quantas já deram (cada uma ao seu passo)
uniform float nada = 0.0;             // 1: nada como um peixe, de lado; -1: como uma baleia, para cima e para baixo
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying float acende;
varying float tom;
varying vec3 onde;                    // a água: ao longo da onda, da base à crista, e a fase

vec3 to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
}

void vertex() {
	float s = CUSTOM0.w + INSTANCE_CUSTOM.x * enxame;
	float fase = INSTANCE_CUSTOM.y * 6.283 + MODEL_MATRIX[3].x * 1.7;
	acende = mix(bate, INSTANCE_CUSTOM.w, enxame);
	tom = mix(0.5, INSTANCE_CUSTOM.z, enxame);
	float k = clamp((cresce * 1.25 - s) / 0.25, 0.0, 1.0);
	k *= 1.0 + 0.9 * (1.0 - k) * k;                         // passa um bocadinho e assenta
	vec3 braco = VERTEX - CUSTOM0.xyz;
	braco.x += sin(TIME * 1.9 + fase + VERTEX.y * 3.0) * 0.06 * UV2.y * step(COLOR.a, 0.45);
	braco *= 1.0 + 0.10 * acende;
	if (COLOR.a > 0.45 && COLOR.a < 0.55) {
		// As nuvens respiram.
		braco *= 1.0 + 0.022 * sin(TIME * 0.9 + fase + VERTEX.x * 2.0) + 0.018 * sin(TIME * 1.3 + VERTEX.y * 4.0);
	}
	onde = vec3(VERTEX.x, UV2.y, fase);
	if (COLOR.a > 0.84 && COLOR.a < 0.90) {
		// A água: a onda incha e a crista vai e vem.
		braco.z += sin(TIME * 1.3 + fase + VERTEX.x * 1.2) * 0.07 * UV2.y * UV2.y;
		braco.y *= 1.0 + 0.045 * sin(TIME * 0.9 + fase + VERTEX.x * 0.9);
	}
	if (nada > 0.0) {
		braco.x += sin(TIME * 7.5 + fase * 3.0 + braco.z * 6.5) * 0.085 * (0.55 - braco.z) * nada;
	} else if (nada < 0.0) {
		braco.y += sin(TIME * 1.5 + fase + braco.z * 4.2) * 0.075 * (0.70 - braco.z) * -nada;
	}
	float a = TIME * gira * 6.283 + fase * step(0.0001, abs(gira));
	braco.xz = vec2(braco.x * cos(a) + braco.z * sin(a), braco.z * cos(a) - braco.x * sin(a));
	NORMAL.xz = vec2(NORMAL.x * cos(a) + NORMAL.z * sin(a), NORMAL.z * cos(a) - NORMAL.x * sin(a));
	if (foge > 0.5) {
		vec3 meio = MODEL_MATRIX[3].xyz;
		float perto = min(distance(meio.xz, pe_a.xz) + pe_a.y * 0.8, distance(meio.xz, pe_b.xz) + pe_b.y * 0.8);
		k *= smoothstep(0.45, 1.75, perto);
	}
	VERTEX = CUSTOM0.xyz + braco * k;
	VERTEX.y += sin(TIME * 1.1 + fase) * boia;
	if (volta != 0.0) {
		// Às voltas ao campo (fight_world.gd faz a mesma conta para saber onde cada uma está).
		float t = volta * (0.7 + 0.6 * INSTANCE_CUSTOM.y) * 6.2831853;
		mat4 r = mat4(vec4(cos(t), 0.0, -sin(t), 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(sin(t), 0.0, cos(t), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_MATRIX = VIEW_MATRIX * r * MODEL_MATRIX;
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

void fragment() {
	float fim = COLOR.a;
	bool metal = fim > 0.90;
	bool agua = fim > 0.84 && !metal;
	bool laca = fim > 0.72 && !metal && !agua;
	bool nuvem = fim > 0.42 && fim < 0.58;
	bool papel = fim > 0.28 && fim < 0.42;
	bool luz = fim < 0.28;
	vec3 c = COLOR.rgb * tinge;
	vec3 n = normalize(NORMAL);
	float borda = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 3.0);
	vec3 acesa = vec3(0.0);
	float aspero = 0.75;
	float brilho = 0.35;
	float sombra = mix(1.0, pow(clamp(UV2.x, 0.0, 1.0), 0.8), nuvem ? 0.30 : 0.80);
	if (metal) {
		// Sem reflexos a sério nos telemóveis: um céu fingido, claro em cima, com a linha do horizonte quente.
		vec3 w = (INV_VIEW_MATRIX * vec4(reflect(-normalize(VIEW), n), 0.0)).xyz;
		float alto = smoothstep(-0.35, 0.75, w.y);
		c *= mix(0.42, 1.55, alto) + 0.55 * exp(-pow((w.y - 0.10) * 5.5, 2.0));
		aspero = 0.24;
		brilho = 0.9;
		acesa = c * 0.12 + luzes * borda * 0.10 + luzes * acende * 0.55;
	} else if (agua) {
		// A água corre onda acima, com fios de espuma, e a crista deixa passar a luz.
		float corre = texture(ruido, vec2(onde.x * 0.34 + onde.z * 0.13, onde.y * 0.42 - TIME * 0.16)).r;
		float fio = texture(ruido, vec2(onde.x * 0.85 + corre * 0.25, onde.y * 0.30 - TIME * 0.24)).g;
		float espuma = smoothstep(0.60, 0.74, fio) * (0.25 + 0.75 * onde.y);
		c = mix(c, vec3(0.86, 1.0, 1.0), espuma * 0.75);
		c += vec3(0.05, 0.30, 0.30) * onde.y * onde.y * (0.5 + corre);
		aspero = 0.12;
		brilho = 0.7;
		acesa = c * (0.30 + 0.16 * onde.y) + vec3(0.75, 0.97, 1.0) * borda * 0.30 + luzes * acende * 0.35;
	} else if (laca) {
		aspero = 0.22;
		brilho = 0.6;
		acesa = c * 0.05 + vec3(1.0) * borda * 0.06 + c * acende * 0.35;
	} else if (nuvem) {
		aspero = 1.0;
		brilho = 0.0;
		c = mix(c, corada, 0.16 * tom * (1.0 - COLOR.b * 0.4));
		acesa = c * 0.36 + vec3(1.0, 0.97, 0.90) * borda * 0.20 + luzes * acende * (0.55 + 0.6 * UV2.y);
	} else if (papel) {
		acesa = c * (0.42 + 0.75 * acende + 0.35 * noite);
	} else if (luz) {
		acesa = c * (1.25 + 1.6 * acende);
	} else {
		acesa = c * 0.06;
	}
	ALBEDO = c * sombra;
	ROUGHNESS = aspero;
	SPECULAR = brilho;
	AO = sombra;
	AO_LIGHT_AFFECT = 0.25;
	EMISSION = acesa * mix(1.0, sombra, 0.5);
	if (!(papel || luz)) {
		ALBEDO *= 1.0 - 0.25 * noite;
		EMISSION *= 1.0 - 0.45 * noite * (1.0 - acende);
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = to_srgb(ALBEDO);
	EMISSION = to_srgb(EMISSION);
#endif
	ALBEDO *= 1.0 - ar.a;
	EMISSION = mix(EMISSION, ar.rgb, ar.a);
}
