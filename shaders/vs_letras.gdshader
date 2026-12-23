shader_type canvas_item;
// As letras do VS: metal branco em cima, a cor de cada um em baixo (o V é teu, o S é do rival), e um brilho que as varre.
render_mode unshaded;

uniform vec4 left_tone : source_color = vec4(0.2, 0.78, 1.0, 1.0);
uniform vec4 right_tone : source_color = vec4(1.0, 0.36, 0.4, 1.0);
uniform float high = 200.0;
uniform float clock = 0.0;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	// Só o enchimento (desenhado a branco puro) leva a pintura; os contornos ficam como vêm.
	if (COLOR.r > 0.98 && COLOR.g > 0.98 && COLOR.b > 0.98) {
		vec3 tone = at.x < 0.0 ? left_tone.rgb : right_tone.rgb;
		float y = clamp(at.y / high + 0.5, 0.0, 1.0);
		vec3 metal = mix(vec3(1.0), mix(tone, vec3(1.0), 0.30), smoothstep(0.30, 0.54, y));
		metal = mix(metal, tone * 0.80, smoothstep(0.54, 0.57, y));
		metal = mix(metal, mix(tone, vec3(1.0), 0.45), smoothstep(0.62, 1.0, y));
		float sweep = abs(at.x + at.y * 0.35 - (fract(clock * 0.55) * 900.0 - 450.0));
		metal += smoothstep(46.0, 0.0, sweep) * 0.55;
		COLOR.rgb = metal;
	}
}
