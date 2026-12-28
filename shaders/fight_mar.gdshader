shader_type spatial;
// O mar à volta do navio, ao fim da tarde: o relevo das ondas vem de uma imagem (tools/fight/navio.py) em três tamanhos, o céu reflete-se, o sol
// faz a esteira de brilhos, e há espuma nas cristas, ao longo do casco e na esteira da popa. O navio anda para -z: a água passa para +z.
render_mode unshaded, shadows_disabled, fog_disabled;
uniform sampler2D ondas : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sol = vec3(0.65, 0.55, 0.53);
uniform float andar = 2.6;        // metros por segundo
uniform float noite = 0.0;
uniform vec4 clima = vec4(1.0, 1.0, 1.0, 0.0);      // a cor de quem se transformou e quanto dela (fight_forms.gd)
uniform vec3 brilho_cor = vec3(1.0);
uniform float brilho = 0.0;
uniform vec3 ilhas[8];             // x, z e raio do que passa ao longe
uniform int quantas = 0;
varying vec3 aqui;
varying vec3 at;

vec3 ceu(vec3 d) {
	float h = max(d.y, 0.0);
	float perto = max(dot(normalize(d.xz + vec2(1e-4)), normalize(sol.xz)), 0.0);
	vec3 c = mix(mix(vec3(0.80, 0.50, 0.38), vec3(1.05, 0.62, 0.26), perto * perto), vec3(0.42, 0.58, 0.78), smoothstep(0.0, 0.34, h));
	return mix(c, vec3(0.09, 0.27, 0.60), smoothstep(0.25, 0.95, h));
}

void vertex() {
	aqui = VERTEX;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = aqui.xz + vec2(0.0, -TIME * andar);
	vec3 para = at - CAMERA_POSITION_WORLD;
	float longe = length(para);
	vec3 v = para / longe;
	vec4 a = texture(ondas, p / 13.0 + TIME * vec2(0.012, 0.021));
	vec4 b = texture(ondas, p.yx / 31.0 + TIME * vec2(-0.010, 0.014));
	vec4 c = texture(ondas, p / 118.0 + TIME * vec2(0.004, 0.006));
	float perto = 1.0 - smoothstep(20.0, 260.0, longe);
	vec2 dn = (a.rg - 0.5) * (0.42 * perto + 0.10) + (b.rg - 0.5) * (0.46 * perto + 0.16) + (c.rg - 0.5) * 0.50;
	vec3 n = normalize(vec3(dn.x, 1.0, dn.y));
	float cruza = clamp(dot(-v, n), 0.0, 1.0);
	float f = 0.03 + 0.97 * pow(1.0 - cruza, 5.0);
	vec3 r = reflect(v, n);
	r.y = abs(r.y);
	// A água por dentro: verde e clara nas cristas, funda nos vales.
	float alto = (a.b + b.b * 1.4 + c.b * 1.2) / 3.6;
	vec3 agua = mix(vec3(0.006, 0.085, 0.150), vec3(0.030, 0.34, 0.36), smoothstep(0.36, 0.72, alto));
	agua += vec3(0.05, 0.22, 0.18) * pow(max(dot(v, normalize(sol)), 0.0), 3.0) * smoothstep(0.45, 0.8, alto);
	vec3 x = mix(agua, ceu(r), f * 0.92);
	// O sol na água: uma esteira larga e quente, com faíscas em cima.
	float s = max(dot(r, normalize(sol)), 0.0);
	x += vec3(1.0, 0.60, 0.26) * (pow(s, 14.0) * 0.30 + pow(s, 90.0) * 1.6) * (1.0 - 0.8 * noite);
	x += vec3(1.0, 0.86, 0.62) * smoothstep(0.55, 0.95, pow(s, 420.0) * (0.6 + a.a * 2.0)) * 2.2 * perto * (1.0 - noite);
	// A espuma, em renda: nos carneirinhos das cristas, ao longo do casco e na esteira. Quanto menos há, mais fina é a renda.
	float fino = texture(ondas, p / 5.3 + TIME * vec2(0.018, -0.012)).a;
	float fio = mix(max(a.a, b.a * 0.7), a.a * 0.45 + fino * 0.65, perto * 0.8);
	float crista = smoothstep(0.64, 0.92, alto + (b.b - 0.5) * 0.30) * 0.52;
	float t = clamp((-aqui.z - 10.5) / 24.5, 0.0, 1.0);
	float meia = aqui.z < -35.0 ? 0.0 : 12.15 * pow(max(1.0 - pow(t, 2.2), 0.0), 0.62) - max(0.0, aqui.z - 14.2) * 0.10;
	float fora = aqui.z > 30.0 ? 99.0 : max(abs(aqui.x) - meia, 0.0) + max(-aqui.z - 35.0, 0.0);
	float franja = exp(-max(fora - (a.b - 0.5) * 1.6, 0.0) * mix(0.85, 0.38, smoothstep(-30.0, 25.0, aqui.z)));
	float esteira = smoothstep(26.0, 34.0, aqui.z) * exp(-pow(abs(aqui.x) / (9.0 + (aqui.z - 28.0) * 0.16), 4.0)) * exp(-max(aqui.z - 28.0, 0.0) * 0.012);
	// À volta das ilhotas a onda quebra num anel que respira.
	float praia = 0.0;
	for (int k = 0; k < quantas; k++) {
		float d = length(aqui.xz - ilhas[k].xy) / ilhas[k].z;
		praia = max(praia, smoothstep(0.86, 1.0, d) * (1.0 - smoothstep(1.02, 1.26 + 0.05 * sin(TIME * 0.9 + float(k)), d + (b.b - 0.5) * 0.25)));
	}
	float quanta = max(max(max(crista, franja), esteira * 0.85), praia * 0.72);
	float esp = smoothstep(0.98 - quanta, 1.30 - quanta * 0.95, fio * 0.72 + quanta * 0.42) * smoothstep(0.04, 0.22, quanta);
	esp *= 1.0 - smoothstep(70.0, 260.0, longe) * 0.55;
	x = mix(x, vec3(0.92, 0.82, 0.72) * (0.66 + 0.46 * a.b), clamp(esp, 0.0, 0.92));
	// O ar da tarde ao longe.
	vec3 linha = ceu(normalize(vec3(v.x, 0.012, v.z)));
	x = mix(x, linha, smoothstep(60.0, 400.0, longe) * 0.82);
	x *= 1.0 - 0.78 * noite;
	x = mix(x, mix(x, vec3(dot(x, vec3(0.3, 0.6, 0.1))), 0.30) * clima.rgb, clima.a);
	x += brilho_cor * brilho * 0.06;
	x = x / (1.0 + dot(x, vec3(0.2126, 0.7152, 0.0722)) * 0.20);
	ALBEDO = mix(x * 12.92, 1.055 * pow(max(x, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), x));
}
