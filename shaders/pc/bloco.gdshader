shader_type spatial;
// O bloco em que assenta cada tijolo na versão para PC (arena_view.gd, build_stands): aço escuro com ranhuras, as arestas gastas e
// um friso aceso na cor da equipa. Um só desenho para todos; COLOR = a cor da equipa.
render_mode diffuse_burley, specular_schlick_ggx;
uniform float alto = 0.42;                       // a altura do bloco (a malha vai de -0,5 a 0,5 dessa altura)
uniform vec3 aco : source_color = vec3(0.23, 0.26, 0.32);
varying vec3 at;
varying vec3 face;

void vertex() {
	at = VERTEX;
	face = NORMAL;
	COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
}

void fragment() {
	float h = at.y / alto + 0.5;                  // 0 no chão, 1 no cimo
	float lado = abs(face.x) > abs(face.z) ? at.z : at.x;
	float vertical = 1.0 - step(0.6, abs(face.y));
	float px = max(fwidth(lado), 0.0008);
	// Três painéis por face, com ranhuras fundas entre eles.
	float passo = 0.165;
	float r = abs(fract(lado / passo + 0.5) - 0.5) * passo;
	float ranhura = smoothstep(0.010 + px, 0.005, r) * step(0.10, h) * step(h, 0.72) * vertical;
	float rodape = smoothstep(0.12, 0.10, h) * vertical;
	float friso = smoothstep(0.045, 0.025, abs(h - 0.84)) * vertical;
	vec3 c = aco * mix(0.80, 1.12, h);
	c = mix(c, aco * 0.28, max(ranhura, rodape * 0.7));
	// O cimo e a aresta de cima, mais claros de tanto uso.
	c = mix(c, vec3(0.42, 0.46, 0.52), smoothstep(0.93, 1.0, h) * 0.55);
	ALBEDO = mix(c, COLOR.rgb * 0.5, friso);
	METALLIC = 0.65;
	ROUGHNESS = mix(0.36, 0.7, max(ranhura, rodape));
	AO = mix(0.45, 1.0, smoothstep(0.0, 0.35, h)) * (1.0 - ranhura * 0.5);
	EMISSION = COLOR.rgb * friso * 1.7;
}
