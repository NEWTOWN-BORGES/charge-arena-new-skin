shader_type spatial;
// Uma chama: um pano virado para a câmara com ruído a subir, por dentro clara e por fora da sua cor.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 fora : source_color = vec3(1.0, 0.45, 0.10);
uniform vec3 dentro : source_color = vec3(1.0, 0.85, 0.45);
uniform float forca = 1.0;
uniform float semente = 0.0;

void vertex() {
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	vec3 at = MODEL_MATRIX[3].xyz + side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0) * mix(0.75, 1.15, clamp(forca, 0.0, 1.5));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float h = 1.0 - UV.y;
	float t = TIME * 0.9 + semente;
	float a = texture(ruido, vec2(UV.x * 0.45 + semente, h * 0.40 - t * 0.55)).r;
	float b = texture(ruido, vec2(UV.x * 0.95 - semente, h * 0.85 - t * 0.95)).r;
	float x = (UV.x - 0.5) * 2.0 + (a - 0.5) * 1.1 * h;
	float wide = mix(0.62, 0.05, pow(h, 0.85)) * smoothstep(0.0, 0.10, h + 0.04);
	float body = 1.0 - smoothstep(wide * 0.35, wide, abs(x));
	float burn = clamp(body * (1.25 - h) - (b - 0.42) * 1.5 * h, 0.0, 1.0);
	ALBEDO = mix(fora, dentro, smoothstep(0.35, 0.85, burn)) * burn * 1.5 * forca;
	ALPHA = burn;
}
