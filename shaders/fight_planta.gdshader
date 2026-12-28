shader_type spatial;
// As plantas do BROTO na LUTA (scripts/fight/fight_flora.gd; malhas de tools/blender/luta_flora.py), com o acabamento dos robôs: luz da
// cena, sombra de contacto cozida no Blender, relevo fino da textura, folhas lustrosas, madeira baça e seiva acesa nas gretas.
// CUSTOM0 = (o miolo para onde encolhe, a altura da planta em que nasce); COLOR.a = o acabamento; UV2 = (sombra cozida, musgo ou baloiço).
// Nas soltas (MultiMesh), INSTANCE_CUSTOM = (altura em que nasce, fase, tom da pétala).
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D flora : filter_linear_mipmap, repeat_enable;
uniform float cresce = 1.0;
uniform float murcha = 0.0;
uniform float abalo = 0.0;            // a tremer depois do golpe (metros na ponta)
uniform float calor = 0.0;            // quanta seiva ainda brilha nas gretas
uniform float enxame = 0.0;           // 1 nas soltas
uniform float relevo = 1.0;           // 0 no telemóvel mais fraco
uniform vec3 madeira = vec3(1.0);     // tinge a casca (a do BROTO SELVAGEM é mais escura e arroxeada)
uniform vec3 verde = vec3(1.0);
uniform vec3 petala_a = vec3(1.0, 0.97, 0.96);
uniform vec3 petala_b = vec3(1.0, 0.45, 0.68);
uniform vec3 seiva = vec3(0.72, 1.0, 0.24);
varying float frente;
varying float tom;

vec3 to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
}

vec3 luz(vec3 c) {
	return c * c * (c * 0.305306 + 0.682171) + c * 0.012522;
}

void vertex() {
	float s = CUSTOM0.w + INSTANCE_CUSTOM.x * enxame;
	vec3 miolo = CUSTOM0.xyz;
	vec3 braco = VERTEX - miolo;
	frente = cresce * 1.18 - s;
	float vai = clamp(((1.0 - murcha) * 1.18 - s) / 0.18, 0.0, 1.0);
	float k;
	if (COLOR.a > 0.95) {
		k = sqrt(clamp(frente / 0.18, 0.0, 1.0) * vai);
	} else {
		k = clamp((frente - 0.04) / 0.13, 0.0, 1.0);
		k *= (1.0 + 1.5 * (1.0 - k) * k) * vai;          // rebenta, passa um bocadinho e assenta
	}
	float fase = TIME * 3.4 + (miolo.x + miolo.z) * 5.0 + INSTANCE_CUSTOM.y * 6.28 + MODEL_MATRIX[3].x;
	if (COLOR.a > 0.55 && COLOR.a < 0.85) {
		braco += vec3(sin(fase), 0.5 * sin(fase * 1.7), cos(fase * 0.8)) * 0.09 * UV2.y * length(braco);
	}
	VERTEX = miolo + braco * k;
	VERTEX.x += sin(TIME * 74.0 + s * 5.0) * abalo * s;
	VERTEX.z += cos(TIME * 61.0 + s * 4.0) * abalo * s * 0.7;
	tom = mix(COLOR.g, INSTANCE_CUSTOM.z, enxame);
}

void fragment() {
	float fim = COLOR.a;
	bool casca = fim > 0.95;
	bool cerne = fim > 0.85 && !casca;
	bool folha = fim > 0.75 && fim < 0.85;
	bool petala = fim > 0.65 && fim < 0.75;
	bool musgo = fim > 0.55 && fim < 0.65;
	bool terra = fim > 0.45 && fim < 0.55;
	vec4 t = texture(flora, UV);
	bool lisa = !(casca || folha || petala || musgo || terra);
	// O relevo da textura, com a escala certa em qualquer peça (sem tangentes: pelas derivadas do ecrã).
	float alto = lisa ? 0.0 : (casca ? 0.0165 : (folha ? 0.0062 : (petala ? 0.0036 : 0.0100)));
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec2 rampa = (t.rg - 0.5) * 0.11 * alto * relevo * 1024.0;
	float hx = dot(rampa, dFdx(UV));
	float hy = dot(rampa, dFdy(UV));
	vec3 n = normalize(NORMAL);
	vec3 r1 = cross(py, n);
	vec3 r2 = cross(n, px);
	float det = dot(px, r1);
	n = normalize(abs(det) * n - sign(det) * (hx * r1 + hy * r2) + n * 1e-9);
	NORMAL = n;
	vec3 c = COLOR.rgb;
	float aspero = 0.55;
	float brilho = 0.4;
	vec3 acesa = vec3(0.0);
	if (casca) {
		c *= madeira * mix(0.20, 1.55, smoothstep(0.08, 0.82, t.b)) * mix(vec3(0.70, 0.66, 0.66), vec3(1.26, 1.20, 1.06), t.a);
		// O musgo agarra-se às costas da casca e às bordas das gretas.
		float m = smoothstep(0.42, 0.72, UV2.y + (t.a - 0.5) * 0.7 + (t.b - 0.6) * 0.35);
		c = mix(c, verde * mix(vec3(0.045, 0.110, 0.012), vec3(0.28, 0.46, 0.06), t.b * (0.55 + 0.9 * t.a)), m * 0.92);
		aspero = mix(0.86, 0.62, t.b) + 0.12 * m;
		brilho = 0.35;
		// A seiva corre no fundo das gretas: branca onde está mais quente, verde à volta, e não em todas.
		float fundo = clamp((0.17 - t.b) / 0.17, 0.0, 1.0) * smoothstep(0.34, 0.62, t.a + 0.12);
		float quente = calor + 1.5 * exp(-abs(frente - 0.10) * 9.0) * step(cresce, 0.985);
		acesa = (seiva * fundo * 1.5 + vec3(1.0, 1.0, 0.75) * fundo * fundo * fundo) * quente + seiva * exp(-abs(frente - 0.03) * 34.0) * step(cresce, 0.985);
	} else if (folha) {
		c = c * verde * mix(0.72, 1.22, t.b) + vec3(0.16, 0.24, 0.035) * smoothstep(0.52, 0.98, t.a);
		aspero = 0.36;
		brilho = 0.5;
		acesa = c * 0.10;
	} else if (petala) {
		vec3 a = luz(petala_a);
		vec3 b = luz(petala_b);
		c = mix(b * vec3(0.80, 0.46, 0.60), mix(a, b, 0.06 + 0.50 * tom), smoothstep(0.02, 0.50, COLOR.r + 0.20 * (t.a - 0.5)));
		c = mix(c, b, 0.28 * smoothstep(0.62, 1.0, COLOR.r) * (1.0 - 0.6 * t.a) + 0.28 * COLOR.b);
		c *= mix(0.86, 1.06, t.b + 0.25);
		aspero = 0.58;
		acesa = c * 0.40;
	} else if (musgo) {
		c *= verde * mix(0.42, 1.35, t.b) * mix(0.8, 1.2, t.a);
		aspero = 0.95;
		brilho = 0.15;
	} else if (terra) {
		c *= mix(0.62, 1.12, t.b) * mix(0.88, 1.12, t.a);
		aspero = 0.88;
		brilho = 0.25;
	} else if (cerne) {
		aspero = 0.72;
	} else if (fim < 0.3) {
		acesa = c * 1.5;
	} else {
		aspero = 0.28;
	}
	float sombra = mix(1.0, pow(clamp(UV2.x, 0.0, 1.0), 0.75), petala ? 0.50 : 0.86);
	ALBEDO = c * sombra;
	ROUGHNESS = aspero;
	SPECULAR = brilho;
	AO = sombra;
	AO_LIGHT_AFFECT = 0.30;
	EMISSION = acesa;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = to_srgb(ALBEDO);
	EMISSION = to_srgb(EMISSION);
#endif
}
