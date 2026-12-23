shader_type spatial;
// O campo na versão do A15: as placas, os veios, as juntas e as marcas já vêm pintados numa textura (tools/a15/cozer_campo.gd, a
// partir de court.gdshader). Aqui só se lhes põe a luz do sítio e a do momento.
render_mode unshaded, cull_back;
uniform sampler2D campo : repeat_disable, filter_linear_mipmap;      // rgb: a pintura; a (de 0,25 para cima): as juntas por onde corre a luz da equipa
uniform sampler2D shade : hint_default_white, repeat_disable, filter_linear;
uniform vec4 shade_box = vec4(-8.0, -12.0, 16.0, 24.0);
// O que as luzes fazem à pintura (medido contra o campo iluminado a sério) e quanto estão agora acima ou abaixo do costume.
uniform vec3 ganho = vec3(1.0);
uniform vec3 brilho = vec3(0.0);        // o reflexo do céu, que cresce para o fundo: + brilho_1 · altura no ecrã + brilho_2 · altura²
uniform vec3 brilho_1 = vec3(0.0);
uniform vec3 brilho_2 = vec3(0.0);
uniform vec3 luz = vec3(1.0);
uniform int lampadas = 0;
uniform vec4 onde[4];
uniform vec3 cores[4];
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 paint = texture(campo, vec2((at.x + 8.0) / 16.0, (at.z + 12.0) / 24.0));
	vec3 shaded = paint.rgb * mix(vec3(1.0), texture(shade, vec2((at.x - shade_box.x) / shade_box.z, (at.z - shade_box.y) / shade_box.w)).rgb * 1.25, 0.75);
	float low = 1.0 - SCREEN_UV.y;
	vec3 seen = sqrt(max(shaded * shaded * ganho + brilho + (brilho_1 + brilho_2 * low) * low, vec3(0.0))) * luz;
	float wave = max(0.0, sin(abs(at.z) * 1.8 - TIME * 2.0));
	wave *= wave; wave *= wave; wave *= wave;
	seen += (at.z > 0.0 ? vec3(0.0, 0.79, 1.0) : vec3(1.0, 0.165, 0.294)) * ((paint.a - 0.25) * wave * 0.067);
	if (lampadas > 0) {
		vec3 glow = vec3(0.0);
		for (int i = 0; i < lampadas; i++) {
			vec3 away = onde[i].xyz - at;
			float d = max(length(away), 0.05);
			float edge = d / onde[i].w;
			edge *= edge;
			edge = max(1.0 - edge * edge, 0.0);
			glow += cores[i] * (edge * edge * pow(d, -0.8) * max(away.y / d, 0.0));
		}
		seen += shaded * sqrt(glow) * 0.55;
	}
	ALBEDO = seen;
}
