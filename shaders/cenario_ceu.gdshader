shader_type canvas_item;
// O céu por trás do cenário de um personagem: do horizonte (que segue a câmara) para cima, com o sol, as nuvens
// a passar e as estrelas. Dentro de casa é só a cor que se vê pelas janelas.
render_mode unshaded;
uniform vec3 top = vec3(0.25, 0.5, 0.77);
uniform vec3 mid = vec3(0.61, 0.78, 0.91);
uniform vec3 low = vec3(1.0, 0.85, 0.66);
uniform float horizon = 0.5;
uniform float roll = 0.0;
uniform float aspect = 0.46;
uniform vec3 sun_color = vec3(1.0, 0.86, 0.6);
uniform vec2 sun_at = vec2(0.1, 0.2);
uniform float sun_size = 0.0;
uniform float clouds = 0.0;
uniform vec3 cloud_light = vec3(1.0, 0.95, 0.88);
uniform vec3 cloud_dark = vec3(0.62, 0.66, 0.78);
uniform float stars = 0.0;
uniform float eclipse = 0.0;      // o sol tapado: um disco negro com a coroa a arder
uniform float clarao = 0.0;       // um relâmpago por trás das nuvens
uniform float ganho = 1.0;        // mais escuro enquanto o robô se transforma
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * aspect, horizon - UV.y);
	p = vec2(p.x * cos(roll) + p.y * sin(roll), p.y * cos(roll) - p.x * sin(roll));
	float h = max(p.y, 0.0);
	vec3 c = mix(low, mid, smoothstep(0.0, 0.20, h));
	c = mix(c, top, smoothstep(0.14, 0.72, h));
	if (stars > 0.0) {
		vec2 g = floor(p * 260.0);
		float s = step(0.988, hash(g)) * (0.35 + 0.65 * hash(g + 3.1));
		vec2 f = fract(p * 260.0) - 0.5;
		c += vec3(0.95, 0.97, 1.0) * s * smoothstep(0.42, 0.0, length(f)) * stars * (0.75 + 0.25 * sin(TIME * 2.0 + hash(g) * 40.0)) * smoothstep(0.0, 0.12, h);
	}
	vec2 d = p - sun_at;
	if (sun_size > 0.0 && eclipse > 0.0) {
		float r = length(d);
		float turn = atan(d.y, d.x);
		float ray = texture(ruido, vec2(turn * 0.95, TIME * 0.006)).r * 0.6 + texture(ruido, vec2(turn * 2.86, 0.4 - TIME * 0.010)).r * 0.4;
		float out_ = max(r - sun_size, 0.0);
		c += sun_color * (0.95 * exp(-out_ * 62.0) + (0.20 + 0.75 * ray * ray) * exp(-out_ * mix(22.0, 9.0, ray))) * step(sun_size, r + 0.002);
		c = mix(c, vec3(0.012, 0.006, 0.020), smoothstep(sun_size + 0.0012, sun_size - 0.0012, r));
	} else if (sun_size > 0.0) {
		float r = length(d);
		c += sun_color * (0.42 * exp(-r * r * 42.0) + 0.20 * exp(-r * 6.0));
		c = mix(c, vec3(1.0, 0.98, 0.92), smoothstep(sun_size, sun_size * 0.86, r));
	}
	if (clouds > 0.0) {
		vec2 q = vec2(p.x, 0.9) / (h + 0.16);
		float n = texture(ruido, q * 0.060 + vec2(TIME * 0.0016, 0.0)).r * 0.60 + texture(ruido, q * 0.170 + vec2(TIME * 0.0030, 0.3)).r * 0.28 + texture(ruido, q * 0.43).r * 0.12;
		float cover = smoothstep(0.70 - 0.22 * clouds, 0.88 - 0.16 * clouds, n) * smoothstep(0.015, 0.09, h);
		float lit = clamp(0.55 + (texture(ruido, q * 0.060 + vec2(TIME * 0.0016, 0.0) + normalize(-d + 0.001) * 0.012).r - n) * 2.2, 0.0, 1.0);
		if (eclipse > 0.0) {
			cover *= smoothstep(sun_size * 1.1, sun_size * 3.2, length(d));
		}
		c = mix(c, mix(cloud_light, cloud_dark, lit) * (1.0 + clarao * 1.6), cover * 0.86);
	}
	c += vec3(0.30, 0.34, 0.52) * clarao * smoothstep(0.0, 0.4, h);
	c += (hash(floor(FRAGCOORD.xy)) - 0.5) * 0.008;
	COLOR = vec4(c * pow(ganho, 0.4545), 1.0);
}
