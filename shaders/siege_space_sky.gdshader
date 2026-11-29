shader_type sky;
// O céu do mapa ESPAÇO do Castle Siege (o da Estação Orbital do jogo): violeta em degradê (ou o
// panorama de nebulosa do Kenney), mais claro por baixo das plataformas, estrelas, uma nebulosa
// suave, o sol e o planeta laranja com anel. Tudo de contas simples e sem TIME (o céu não se refaz a cada imagem: leve para os
// telemóveis fracos).

uniform vec4 sky_top : source_color = vec4(0.090, 0.102, 0.290, 1.0);       // 171a4a
uniform vec4 sky_horizon : source_color = vec4(0.231, 0.165, 0.525, 1.0);   // 3b2a86
uniform vec4 ground_bottom : source_color = vec4(0.639, 0.357, 0.741, 1.0); // a35bbd
uniform float stars = 1.0;
uniform vec4 nebula : source_color = vec4(0.95, 0.45, 0.80, 1.0);
uniform float nebula_amount = 0.32;
uniform vec3 sun_dir = vec3(-0.5, 0.55, 0.65);
uniform float sun_amount = 1.0;
uniform vec3 planet_dir = vec3(0.62, -0.06, -0.78);
uniform float planet_radius = 0.19;
uniform vec4 planet_color : source_color = vec4(1.0, 0.616, 0.361, 1.0);    // ff9d5c
uniform vec4 planet_band : source_color = vec4(0.878, 0.400, 0.243, 1.0);   // e0663e
uniform vec4 ring_color : source_color = vec4(1.0, 0.851, 0.659, 1.0);      // ffd9a8
uniform float planet_light = 1.0;
// O fundo pintado: um panorama do espaço (Skyboxes Space do Kenney, CC0) por trás das estrelas.
uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform float panorama_amount = 0.0;
uniform float panorama_bright = 1.0;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 col = d.y > 0.0
		? mix(sky_horizon.rgb, sky_top.rgb, smoothstep(0.0, 0.75, d.y))
		: mix(sky_horizon.rgb, ground_bottom.rgb, smoothstep(0.0, 0.65, -d.y));
	// Nebulosa: manchas largas e suaves (somas de senos), numa faixa inclinada.
	float band = exp(-pow(dot(d, normalize(vec3(0.35, 1.0, 0.25))) * 2.4, 2.0));
	float blob = sin(d.x * 3.1 + 1.3) * sin(d.y * 4.3 + 0.4) * sin(d.z * 2.7 + 2.1)
		+ 0.5 * sin(d.x * 7.3 + d.z * 5.1 + 0.7) * sin(d.y * 6.1 - d.z * 3.3);
	col += nebula.rgb * nebula_amount * band * clamp(blob * 0.7 + 0.45, 0.0, 1.0);
	if (panorama_amount > 0.0) {
		vec2 uv = vec2(atan(d.x, -d.z) / 6.2831853 + 0.5, acos(clamp(d.y, -1.0, 1.0)) / 3.1415927);
		col = mix(col, texture(panorama, uv).rgb * panorama_bright, panorama_amount);
	}
	// Estrelas: uma por célula (das raras), menos onde o céu é claro (por baixo).
	vec3 p = d * 260.0;
	vec3 cell = floor(p);
	float h = hash13(cell);
	if (h > 0.972) {
		float s = 1.0 - smoothstep(0.0, 0.22, length(fract(p) - 0.5));
		float bright = (h - 0.972) / 0.028;
		vec3 tint = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.9, 0.75), hash13(cell + 7.0));
		col += tint * s * (0.35 + 0.9 * bright) * stars * (1.0 - 0.75 * smoothstep(-0.05, -0.55, d.y));
	}
	// O sol (uma estrela branca com o halo) do lado de onde vem a luz.
	vec3 sun = normalize(sun_dir);
	float sd = max(dot(d, sun), 0.0);
	col += vec3(1.0, 0.96, 0.9) * (pow(sd, 1400.0) * 3.0 + pow(sd, 60.0) * 0.18) * sun_amount;
	// O planeta com anel (projeção no plano à frente dele, em raios do planeta).
	vec3 P = normalize(planet_dir);
	float along = dot(d, P);
	if (along > 0.0) {
		vec3 U = normalize(cross(vec3(0.0, 1.0, 0.0), P));
		vec3 V = cross(P, U);
		vec2 l = vec2(dot(d, U), dot(d, V)) / (along * tan(planet_radius));
		float r2 = dot(l, l);
		float ca = cos(0.38);
		float sa = sin(0.38);
		vec2 rl = vec2(ca * l.x + sa * l.y, -sa * l.x + ca * l.y);
		float rr = length(vec2(rl.x, rl.y / 0.26));
		float ring = smoothstep(1.32, 1.4, rr) * (1.0 - smoothstep(2.05, 2.2, rr)) * (0.62 + 0.38 * sin(rr * 36.0));
		vec3 ring_lit = ring_color.rgb * (0.35 + 0.65 * planet_light);
		if (r2 < 1.0) {
			float z = sqrt(1.0 - r2);
			vec3 n = normalize(l.x * U + l.y * V - z * P);
			float lit = clamp(dot(n, sun) * 0.85 + 0.3, 0.06, 1.0) * planet_light + 0.04;
			float lat = -sa * l.x + ca * l.y;
			float stripes = smoothstep(0.25, 0.85, 0.5 + 0.5 * sin(lat * 9.5 + sin(l.x * 3.0) * 0.8));
			vec3 surface = mix(planet_color.rgb, planet_band.rgb, stripes * 0.65) * lit;
			surface += vec3(1.0, 0.72, 0.55) * pow(1.0 - z, 3.0) * 0.4 * (0.3 + 0.7 * planet_light);
			col = mix(col, surface, smoothstep(1.0, 0.97, r2));
			if (rl.y < 0.0) {
				col = mix(col, ring_lit, ring * 0.85);   // a metade da frente passa por cima
			}
		} else {
			col = mix(col, ring_lit, ring * 0.8);
			col += planet_color.rgb * 0.1 * (0.3 + 0.7 * planet_light) * exp(-(sqrt(r2) - 1.0) * 5.0);
		}
	}
	COLOR = col;
}
