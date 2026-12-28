shader_type spatial;
// As imagens de impacto da luta (scripts/fight/fight_show.gd): durante dois ou três fotogramas a arena desaparece e fica isto por
// trás dos lutadores, como numa página de BD: uma cor lisa e riscos de velocidade a apontar para o sítio do golpe.
// Tapa o ecrã inteiro ao fundo de tudo. Sai mais barato do que um fotograma normal, porque a arena não se desenha.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 fundo : source_color = vec3(0.98, 0.94, 0.84);
uniform vec3 risco : source_color = vec3(0.08, 0.06, 0.12);
uniform vec2 foco = vec2(0.5);            // onde foi o golpe, no ecrã
uniform float quantos = 0.6;              // que parte dos riscos se desenha
uniform float perto = 0.20;               // até onde chegam ao meio
uniform float semente = 0.0;
uniform float aspeto = 2.0;
uniform float tamanho = 1.0;              // do ecrã; um grão no arranque, só para o telemóvel compilar já este sombreador

float acaso(float n) {
	return fract(sin(n * 12.9898 + 4.1) * 43758.5453);
}

float riscos(float a, float r, float many, float s) {
	float k = a * many;
	float id = floor(k);
	float h = acaso(id + s * 31.0);
	float from = perto + h * 0.34;
	float thick = 0.44 * smoothstep(from, from + 0.62, r) * (0.35 + 0.65 * acaso(id * 3.1 + s));
	return step(h, quantos) * step(abs(fract(k) - 0.5), thick);
}

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0 * tamanho, CLIP_SPACE_FAR, 1.0);
}

void fragment() {
	vec2 d = (SCREEN_UV - foco) * vec2(aspeto, 1.0);
	float r = length(d);
	float a = atan(d.y, d.x) / 6.28318 + 0.5;
	ALBEDO = mix(fundo, risco, max(riscos(a, r, 90.0, semente), riscos(a, r, 41.0, semente + 5.0)));
}
