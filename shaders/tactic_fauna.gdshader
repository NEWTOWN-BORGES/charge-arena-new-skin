shader_type spatial;
// Os bichos da estufa: cada um voa (ou nada) à volta do seu sítio, só aqui no sombreador.
// INSTANCE_CUSTOM: x raio da volta, y velocidade, z fase, w o que é (0 borboleta, 1 pássaro, 2 peixe, 3 pólen).
render_mode unshaded, cull_disabled;

void vertex() {
	float r = INSTANCE_CUSTOM.x;
	float sp = INSTANCE_CUSTOM.y;
	float ph = INSTANCE_CUSTOM.z;
	float kind = INSTANCE_CUSTOM.w;
	float t = TIME * sp + ph;
	vec3 p = VERTEX;
	vec3 off = vec3(0.0);
	vec2 way = vec2(0.0, -1.0);
	if (kind < 0.5) {
		float flap = sin(TIME * 17.0 + ph * 7.0) * 1.05;
		float a = abs(p.x);
		p.y += sin(flap) * a;
		p.x = sign(p.x) * cos(flap) * a;
		off = vec3(sin(t) * r, sin(t * 2.7) * 0.25 + sin(t * 0.7) * 0.2, sin(t * 1.9) * r * 0.6);
		way = vec2(cos(t) * r, cos(t * 1.9) * r * 1.14);
	} else if (kind < 1.5) {
		float a = abs(p.x);
		p.y += sin(sin(TIME * 7.0 + ph * 3.0) * 0.7) * max(a - 0.04, 0.0);
		off = vec3(cos(t) * r, sin(t * 2.0) * 0.8, sin(t) * r);
		way = vec2(-sin(t), cos(t)) * sign(sp);
	} else if (kind < 2.5) {
		p.x += sin(TIME * 6.0 + ph * 5.0) * 0.04 * smoothstep(0.02, 0.2, p.z);
		off = vec3(cos(t) * r, 0.0, sin(t) * r * 0.62);
		way = vec2(-sin(t), cos(t) * 0.62) * sign(sp);
	} else {
		off = vec3(sin(t) * r, mod(TIME * sp * 0.5 + ph, 2.6) - 1.3, cos(t * 0.8) * r);
	}
	way = normalize(way + vec2(0.00001, 0.0));
	// A cabeça está em -z: roda para que -z aponte para onde vai.
	p.xz = mat2(vec2(-way.y, way.x), vec2(-way.x, -way.y)) * p.xz;
	VERTEX = p + off;
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
