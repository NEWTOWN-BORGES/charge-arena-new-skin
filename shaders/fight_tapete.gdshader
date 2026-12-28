shader_type spatial;
// O chão de quem se transformou (scripts/fight/fight_forms.gd): espalha-se dos pés dele com uma orla acesa. estilo 0 = o musgo claro e as
// pétalas do BROTO EM FLOR; 1 = as ondas de energia dos outros, nas cores deles; 2 = o mar de nuvens do FAÍSCA CELESTE, com o selo dos
// oito tambores ao meio; 3 = a água baixa e clara do REI DOS MARES. Só acende e clareia: nunca escurece o chão. Com os dois transformados há dois tapetes, um de cada lado de uma
// fronteira acesa que anda com a luta.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D nuvens : filter_linear_mipmap, repeat_enable;
uniform vec2 centro = vec2(0.0);
uniform float onda = 0.0;
uniform float fim = 17.0;                       // onde acaba o campo
uniform int estilo = 0;
uniform vec3 cor_a = vec3(0.68, 0.82, 0.50);
uniform vec3 cor_b = vec3(0.84, 0.92, 0.66);
uniform vec3 cor_c = vec3(1.0, 0.88, 0.55);     // a orla
uniform vec3 cor_d = vec3(1.0, 0.72, 0.85);     // as pétalas caídas
uniform float noite = 0.0;
uniform vec4 corte = vec4(0.0);                 // a fronteira: para que lado fica este mundo (xz), a que distância do meio, e 1 ou -1 (0 = não há outro)
uniform vec3 outra = vec3(0.0);                 // de onde veio a onda do outro e até onde já chegou
uniform vec3 pe_a = vec3(99.0, 99.0, 0.0);      // na água: onde estão os pés de cada um (xz) e com que força a mexem
uniform vec3 pe_b = vec3(99.0, 99.0, 0.0);
uniform float miudo = 1.0;                      // no hangar, que se vê de perto, o desenho é mais miúdo (e tudo o resto se mede nele)
varying vec2 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz * miudo;
}

float acaso(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// As pétalas caídas: uma por casa, cada uma virada para seu lado.
float petalas(vec2 p, float menos) {
	vec2 casa = floor(p);
	float r = acaso(casa);
	vec2 q = fract(p) - 0.5 - 0.26 * (vec2(acaso(casa + 3.1), acaso(casa + 7.7)) * 2.0 - 1.0);
	float a = r * 40.0;
	q = vec2(q.x * cos(a) + q.y * sin(a), q.y * cos(a) - q.x * sin(a));
	q.x += q.y * q.y * 1.6;
	return (1.0 - smoothstep(0.80, 1.0, length(q / vec2(0.105, 0.19)))) * step(menos, acaso(casa + 1.7));
}

// O selo dos tambores: duas rodas finas, oito círculos entre elas (o que bate acende-se) e as três vírgulas do trovão a rodar.
float selo(vec2 p, float bate) {
	float d = length(p);
	float t = TIME * 0.10;
	float rodas = smoothstep(0.055, 0.02, abs(d - 4.55)) + smoothstep(0.04, 0.015, abs(d - 2.35)) * 0.8;
	float a = atan(p.y, p.x) + t;
	float casa = floor(a / 0.7853982 + 0.5);
	float b = a - casa * 0.7853982;
	vec2 q = vec2(cos(b), sin(b)) * d - vec2(3.45, 0.0);
	float r = length(q);
	float tambor = smoothstep(0.05, 0.02, abs(r - 0.74)) + smoothstep(0.62, 0.0, r) * 0.30;
	float s = atan(p.y, p.x) - t * 3.0;
	float volta = sin((s + d * 1.35) * 3.0);
	float virgulas = smoothstep(0.10, 0.42, volta) * smoothstep(1.85, 1.65, d) * smoothstep(0.12, 0.30, d);
	return clamp(rodas + tambor + virgulas * 0.75, 0.0, 1.0);
}

// Os círculos na água à volta de uns pés.
float circulos(vec3 pe) {
	float d = distance(w, pe.xy);
	return smoothstep(0.55, 1.0, sin(d * 9.0 - TIME * 7.0) * 0.5 + 0.5) * exp(-d * 1.15) * smoothstep(0.10, 0.45, d) * pe.z;
}

void fragment() {
	float d = distance(w, centro);
	vec4 n = texture(ruido, w * 0.085);
	vec4 m = texture(ruido, w * 0.43);
	float e = onda - d + (n.r - 0.5) * 2.4 + (m.g - 0.5) * 0.9;
	float longe = 1.0 - smoothstep(fim - 1.4, fim, length(w));
	float orla = exp(-abs(e - 0.22) * 3.2) * step(0.02, onda) * (1.0 - smoothstep(fim - 2.0, fim + 1.5, onda) * 0.0);
	float dentro = smoothstep(0.0, 1.0, e);
	float costura = 0.0;
	float s_ = 9.0;
	if (corte.w != 0.0) {
		s_ = dot(w, corte.xy) - corte.z + corte.w * ((n.r - 0.5) * 2.0 + (m.g - 0.5) * 0.9 + 0.22 * sin(dot(w, vec2(-corte.y, corte.x)) * corte.w * 1.7 + TIME * 2.3));
		float la = smoothstep(0.0, 1.0, outra.z - distance(w, outra.xy) + (n.r - 0.5) * 2.4 + (m.g - 0.5) * 0.9);
		float fica = 1.0 - la * smoothstep(0.10, -0.10, s_);
		if (fica < 0.01) {
			discard;
		}
		costura = la * dentro * exp(-abs(s_) * 3.4);
		dentro *= fica;
		orla *= fica;
	}
	vec3 c;
	float forte;
	if (estilo == 0) {
		c = mix(cor_a, cor_b, smoothstep(0.30, 0.70, n.g * 0.55 + m.r * 0.45));
		c *= 0.94 + 0.12 * m.a;
		forte = mix(0.74, 0.97, smoothstep(0.30, 0.52, n.a * 0.6 + m.b * 0.25 + 0.10));
		float um = petalas(w * 2.3, 0.52);
		float dois = petalas(w * 3.4 + 5.0, 0.66);
		c = mix(c, mix(cor_d, vec3(1.0, 0.96, 0.95), acaso(floor(w * 2.3))), um);
		c = mix(c, vec3(1.0, 0.93, 0.90), dois);
		forte = max(forte, max(um, dois) * 0.96);
	} else if (estilo == 2) {
		// As nuvens (tools/luta_nuvens.py): duas camadas que andam devagar uma por cima da outra; nas abertas vê-se o céu lá em baixo.
		vec3 baixo = texture(nuvens, w * 0.105 + vec2(TIME * 0.0050, 0.0)).rgb;
		vec3 cima = texture(nuvens, w.yx * 0.158 + vec2(0.37, -TIME * 0.0085)).rgb;
		float acima = smoothstep(0.30, 0.62, cima.r);
		float tufo = max(smoothstep(0.04, 0.40, baixo.r), acima);
		float luz = mix(baixo.g, cima.g, acima);
		c = mix(cor_a, mix(vec3(0.66, 0.80, 1.0), cor_b * 1.12, smoothstep(0.18, 0.74, luz)), tufo);
		c = mix(c, cor_c * 1.08, smoothstep(0.74, 1.0, luz) * tufo * 0.40);
		forte = mix(0.88, 0.97, tufo);
		float s = selo(w, 0.0) * (0.42 + 0.22 * sin(TIME * 2.1));
		c = mix(c, cor_d, s);
		// Um anel de relâmpagos que corre do meio para fora.
		float volta = fract(TIME * 0.33);
		float ra = volta * (fim + 3.0) + (n.b - 0.5) * 1.5;
		float fio = exp(-abs(length(w) - ra) * 9.0) * (1.0 - volta) * smoothstep(0.35, 0.60, m.r + 0.10);
		c = mix(c, vec3(1.0, 0.98, 0.86), clamp(fio * 1.4, 0.0, 1.0));
	} else if (estilo == 3) {
		// Água pelos tornozelos, em cima de areia clara: a rede de luz no fundo (onde duas camadas de ruído se igualam), a rebentação a
		// vir do anel para o meio em linhas de espuma, e o sol a piscar à tona.
		vec2 torce = (vec2(m.g, n.g) - 0.5) * 0.22;
		float a1 = texture(ruido, w * 0.150 + torce + vec2(TIME * 0.0150, TIME * 0.0100)).r;
		float a2 = texture(ruido, w.yx * 0.150 - torce + vec2(-TIME * 0.0130, TIME * 0.0170)).r;
		float rede = pow(clamp(1.0 - abs(a1 - a2) * 5.5, 0.0, 1.0), 5.0);
		float b1 = texture(ruido, w * 0.290 + vec2(-TIME * 0.021, TIME * 0.012)).g;
		float fina = pow(clamp(1.0 - abs(b1 - a2) * 6.0, 0.0, 1.0), 6.0);
		c = mix(cor_a, cor_b, smoothstep(0.25, 0.75, n.g * 0.5 + a1 * 0.5));
		c = mix(c, vec3(0.93, 1.0, 0.97), clamp(rede * 0.62 + fina * 0.30, 0.0, 1.0));
		float vem = length(w) * 0.155 + TIME * 0.085 + (n.r - 0.5) * 0.55 + (m.r - 0.5) * 0.12;
		float linha = fract(vem);
		float espuma = (smoothstep(0.0, 0.035, linha) * smoothstep(0.30, 0.05, linha)) * smoothstep(0.30, 0.62, m.b * 0.6 + n.b * 0.4 + 0.10) * smoothstep(2.0, 6.0, length(w));
		c = mix(c, vec3(1.0), clamp(espuma * 0.85, 0.0, 1.0));
		vec2 casa = floor(w * 3.0);
		float pisca = step(0.86, acaso(casa)) * smoothstep(0.75, 1.0, sin(TIME * (2.0 + 3.0 * acaso(casa + 2.0)) + acaso(casa + 5.0) * 40.0));
		vec2 q = fract(w * 3.0) - 0.5;
		c = mix(c, cor_d, pisca * smoothstep(0.22, 0.02, abs(q.x) + abs(q.y)) * 0.95);
		c = mix(c, vec3(1.0), clamp(circulos(pe_a) + circulos(pe_b), 0.0, 1.0) * 0.80);
		forte = 0.90 + 0.08 * rede;
	} else {
		float corre = fract(d * 0.22 - TIME * 0.55);
		float anel = exp(-corre * 7.0) * smoothstep(0.0, 0.04, corre);
		float a = atan(w.y - centro.y, w.x - centro.x);
		float raios = smoothstep(0.86, 1.0, sin(a * 24.0 + n.r * 5.0) * 0.5 + 0.5) * smoothstep(0.42, 0.62, m.r);
		c = mix(cor_a, cor_b, clamp(anel + raios, 0.0, 1.0));
		forte = 0.16 + 0.50 * anel + 0.30 * raios;
	}
	c = mix(c, cor_c, clamp(orla * 1.1, 0.0, 1.0));
	// Onde os dois mundos se tocam: cada um acende a sua beira, com um fio branco ao meio.
	c = mix(c, mix(cor_c, vec3(1.0), exp(-abs(s_) * 11.0)), clamp(costura * 1.25, 0.0, 1.0));
	ALBEDO = c * (1.0 - 0.45 * noite) + cor_c * (orla * 0.45 + costura * 0.35);
	ALPHA = clamp(max(dentro * forte + orla, costura), 0.0, 1.0) * longe;
}
