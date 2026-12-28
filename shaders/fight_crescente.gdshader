shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// O rasto de uma lâmina (scripts/fight/fight_edge.gd): uma grelha fixa que aqui se dobra ao comprido dos sítios por onde a ponta passou.
// UV.x = ao comprido (0 cauda, 1 lâmina); UV.y = a fila: 0 halo de fora, 1 borda de fora, 2 borda de dentro, 3 halo de dentro.

const int MOST = 14;
uniform vec4 ombro[14];                        // o centro de cada sítio; w = quanto do arco já ficou para trás (0 a 1)
uniform vec4 braco[14];                        // para onde está a ponta, a partir do centro; w = a que distância
uniform vec4 gume[14];                         // para onde aponta a lâmina
uniform int quantos = 2;
uniform float cauda = 0.0;                     // o primeiro bocado já se apagou até aqui
uniform mat3 deita = mat3(1.0);                // inclina o corte para a câmara, à volta do centro de cada sítio
uniform float largura = 0.6;
uniform float halo = 0.30;
uniform vec3 fora : source_color = vec3(1.0);
uniform vec3 perto : source_color = vec3(1.0, 0.88, 0.29);
uniform vec3 meio : source_color = vec3(1.0, 0.6, 0.12);
uniform vec3 dentro : source_color = vec3(1.0, 0.3, 0.48);
varying float u;
varying float v;

vec3 curva(vec3 a, vec3 b, vec3 c, vec3 d, float x) {
	return 0.5 * (2.0 * b + (c - a) * x + (2.0 * a - 5.0 * b + 4.0 * c - d) * x * x + (3.0 * b - a - 3.0 * c + d) * x * x * x);
}

vec3 sitio(float f) {
	int last = quantos - 1;
	int k = clamp(int(floor(f)), 0, last - 1);
	float x = f - float(k);
	vec4 b = braco[k];
	vec4 c = braco[k + 1];
	vec3 way = normalize(curva(braco[max(k - 1, 0)].xyz, b.xyz, c.xyz, braco[min(k + 2, last)].xyz, x));
	return mix(ombro[k].xyz, ombro[k + 1].xyz, x) + deita * (way * mix(b.w, c.w, x));
}

void vertex() {
	int last = quantos - 1;
	float f = mix(cauda, float(last), UV.x);
	int k = clamp(int(floor(f)), 0, last - 1);
	float x = f - float(k);
	float gone = mix(ombro[0].w, ombro[1].w, min(cauda, 1.0));
	u = clamp((mix(ombro[k].w, ombro[k + 1].w, x) - gone) / max(1.0 - gone, 0.001), 0.0, 1.0);
	vec3 at = sitio(f);
	vec3 blade = deita * normalize(mix(gume[k].xyz, gume[k + 1].xyz, x));
	vec3 along = sitio(min(f + 0.12, float(last))) - sitio(max(f - 0.12, 0.0));
	along = length(along) > 0.0001 ? normalize(along) : vec3(0.0, 1.0, 0.0);
	// Uma estocada anda ao comprido da lâmina: a fita abre-se virada para a câmara.
	float thrust = smoothstep(0.72, 0.94, abs(dot(along, blade)));
	vec3 flat_way = cross(along, INV_VIEW_MATRIX[3].xyz - at);
	flat_way = length(flat_way) > 0.001 ? normalize(flat_way) : blade;
	blade = normalize(mix(blade, flat_way, thrust));
	float wide = largura * pow(u, 0.72) * mix(1.0, 0.5, thrust);
	float row = UV.y;
	v = row - 1.0;
	float off = row < 0.5 ? halo : (row < 1.5 ? 0.0 : (row < 2.5 ? -wide : -wide - halo));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at + blade * off, 1.0)).xyz;
}

void fragment() {
	float aa = max(fwidth(v), 0.004);
	float hot = mix(0.16, 0.44, u * u);
	vec3 c = mix(fora, perto, smoothstep(hot - 0.09, hot + 0.05, v));
	c = mix(c, meio, smoothstep(0.60 - aa, 0.60 + aa, v));
	c = mix(c, dentro, smoothstep(0.82 - aa, 0.82 + aa, v));
	float out_of = max(-v, v - 1.0);
	float body = step(out_of, 0.0);
	float glow = pow(clamp(1.0 - max(out_of, 0.0), 0.0, 1.0), 2.4) * 0.46 * smoothstep(0.0, 0.5, u);
	ALBEDO = mix(mix(perto, meio, 0.35), c, body);
	ALPHA = max(body, glow) * smoothstep(0.9, 2.3, -VERTEX.z);      // colado à câmara tapava o ecrã
}
