shader_type spatial;
// Tactical plates: broad shapes, carbon grain and an embossed champion badge.
// Detailed texture is only sampled on the high profile; Leve keeps the same landmarks.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
varying vec3 world_pos;
uniform vec4 floor_color : source_color = vec4(0.78, 0.81, 0.84, 1.0);
uniform vec4 floor_alt : source_color = vec4(0.75, 0.78, 0.82, 1.0);
uniform vec4 seam_color : source_color = vec4(0.62, 0.66, 0.7, 1.0);
uniform vec4 line_color : source_color = vec4(0.97, 0.98, 0.99, 1.0);
uniform vec4 team_near : source_color = vec4(0.45, 0.87, 0.78, 1.0);
uniform vec4 team_far : source_color = vec4(0.94, 0.58, 0.49, 1.0);
uniform float finish_quality = 2.0;
// A polished or wet court (art_style.gd trials): 0 matte plates, 1 a mirror-like finish.
uniform float gloss = 0.0;
// The court of a baked arena (arena_diorama.gd): polished stone plates set in metal, under the light of its world.
uniform float own = 0.0;
uniform vec4 inlay : source_color = vec4(0.79, 0.63, 0.29, 1.0);
uniform sampler2D shade : hint_default_white, repeat_disable, filter_linear;
uniform vec4 shade_box = vec4(-8.0, -12.0, 16.0, 24.0);
uniform sampler2D surface_grain : filter_linear_mipmap_anisotropic, repeat_enable;
// The field seen from its long side (the PC build): the crest turns to whoever looks, 1 from one side and -1 from the other.
uniform float deitado = 0.0;
// The wax of the PC build, whichever way the field is seen.
uniform float encerado = 0.0;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hex_edge(vec2 p) {
	p = abs(p);
	return max(dot(p, normalize(vec2(1.0, 1.7320508))), p.x);
}

float ring_line(float r, float target, float width) {
	float aa = max(fwidth(r), 0.008);
	return 1.0 - smoothstep(max(0.0, width - aa), width + aa, abs(r - target));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 q = p / 0.94;
	const vec2 r = vec2(1.0, 1.7320508);
	vec2 a = mod(q, r) - r * 0.5;
	vec2 b = mod(q - r * 0.5, r) - r * 0.5;
	vec2 cell = dot(a, a) < dot(b, b) ? a : b;
	vec2 id = floor((q - cell) * 2.0 + 0.5);
	float edge = 0.5 - hex_edge(cell);
	float aa = max(fwidth(edge), 0.001);
	float seam = 1.0 - smoothstep(0.01, 0.01 + aa * 1.5, edge);
	float bevel = (1.0 - smoothstep(0.012, 0.06, edge)) * (1.0 - seam);
	float pick = hash(id);
	vec3 base = mix(floor_color.rgb, floor_alt.rgb, step(0.5, pick));
	base *= 0.985 + 0.03 * pick;
	// Each half leans gently towards its team, most in front of the goals.
	float side = p.y > 0.0 ? 1.0 : 0.0;
	vec3 team = mix(team_far.rgb, team_near.rgb, side);
	float reach = smoothstep(2.0, 8.0, abs(p.y));
	base = mix(base, base * mix(vec3(1.0), team, 0.55), reach * 0.35);
	base = mix(base, floor_color.rgb * 0.45, seam * 0.85);
	if (finish_quality > 1.5) {
		float grain = texture(surface_grain, p * 0.7).r;
		base *= 0.94 + grain * 0.10;
	}
	if (own > 0.5) {
		// The stone: slow clouds, thin pale veins and a tone of its own for each plate; the seam is metal.
		vec2 turn = p + (pick - 0.5) * 7.0;
		float cloud = texture(surface_grain, turn * 0.085).r;
		float vein = texture(surface_grain, turn.yx * 0.031 + cloud * 0.05).r;
		base = mix(floor_color.rgb, floor_alt.rgb, clamp(pick * 0.75 + (cloud - 0.5) * 0.9, 0.0, 1.0));
		base *= 0.86 + 0.30 * pick;
		base = mix(base, seam_color.rgb, 0.16 * (1.0 - smoothstep(0.0, 0.035, abs(vein - 0.5))));
		base = mix(base, base * mix(vec3(1.0), team, 0.7), reach * 0.4);
		base = mix(base, inlay.rgb, seam * 0.62);
	}
	// The rounded edge of each plate catches the light.
	base = mix(base, seam_color.rgb, bevel * 0.22);
	// Centre markings: two painted rings, a dial of ticks and the dashed half-way line.
	float rad = length(p);
	float rings = ring_line(rad, 2.12, 0.035) + ring_line(rad, 2.34, 0.014);
	float ticks = step(0.78, fract(atan(p.y, p.x) * 24.0 / 6.28318)) * ring_line(rad, 2.55, 0.06);
	float mid = (1.0 - smoothstep(0.014, 0.014 + fwidth(p.y), abs(p.y))) * step(0.45, fract(p.x * 1.3));
	// A custom champion shield, with a three-point energy crown.
    vec2 crest = (abs(deitado) > 0.5 ? vec2(-p.y, p.x) * deitado : p) / 0.85;
    float shield_edge = max(abs(crest.x) * 0.85 + max(-crest.y, 0.0) * 0.55, abs(crest.y) * 0.8);
    float shield = (1.0 - smoothstep(0.9, 0.94, shield_edge)) * smoothstep(0.76, 0.80, shield_edge);
    float crown_top = 0.18 + 0.34 * abs(crest.x) / 0.60 + 0.40 * max(0.0, 1.0 - abs(crest.x) / 0.20);
    float crown = step(-0.25, crest.y) * step(crest.y, crown_top) * step(abs(crest.x), 0.60);
    float emblem = max(shield, crown);
    float paint = clamp(rings + ticks * 0.8 + mid * 0.9, 0.0, 1.0);
	base = mix(base, line_color.rgb, paint * 0.85);
	base = mix(base, vec3(1.0, 0.57, 0.025), emblem);
	base += vec3(0.10, 0.065, 0.01) * emblem * smoothstep(-0.3, 0.7, crest.y);
	if (own > 0.5) {
		vec3 light = texture(shade, vec2((p.x - shade_box.x) / shade_box.z, (p.y - shade_box.y) / shade_box.w)).rgb * 1.25;
		base *= mix(vec3(1.0), light, 0.75);
	}
    ALBEDO = base;
    float pulse = finish_quality > 0.5 ? pow(max(0.0, sin(abs(p.y) * 1.8 - TIME * 2.0)), 8.0) : 0.0;
    EMISSION = team * seam * reach * pulse * 0.18 + vec3(1.0, 0.44, 0.015) * emblem * 0.12;
	METALLIC = 0.15 + emblem * 0.25;
	ROUGHNESS = mix(mix(0.40, 0.7, seam) - paint * 0.15, 0.08 + seam * 0.3, gloss);
	SPECULAR = mix(0.45, 0.65, gloss);
	if (own > 0.5) {
		METALLIC = max(METALLIC, seam * 0.75);
		ROUGHNESS = mix(0.24, 0.34, seam);
	}
	if (abs(deitado) > 0.5 || encerado > 0.5) {
		// On a computer the stone is waxed: it mirrors the walls, the robots and the lights (pc_look.gd).
		ROUGHNESS = mix(ROUGHNESS * 0.42, ROUGHNESS, paint * 0.5) + pick * 0.05;
		SPECULAR = 0.95;
	}
}

#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
// Seen from low down the wax would throw the whole sun into the camera: its mirror stays a soft sheen.
void light() {
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += facing * ATTENUATION * LIGHT_COLOR / PI;
	float rough = max(ROUGHNESS, 0.24);
	rough *= rough;
	float half_way = clamp(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0, 1.0);
	float spread = half_way * half_way * (rough * rough - 1.0) + 1.0;
	float lobe = rough * rough / (PI * spread * spread) * facing * 0.06;
	SPECULAR_LIGHT += lobe / (1.0 + lobe * 4.5) * ATTENUATION * LIGHT_COLOR / PI * SPECULAR_AMOUNT;
}
#endif
