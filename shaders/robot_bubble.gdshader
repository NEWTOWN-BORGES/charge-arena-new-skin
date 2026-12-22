shader_type spatial;
// The glass of a robot's helmet (the new ÓRBITA's bubble): nearly clear, so the little robot inside is
// seen; it brightens towards the rim, and carries the curved window glint of a cartoon bubble, fixed to
// the view so it never slides off the part that faces the camera.
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.78, 0.85, 1.0, 1.0);

float arc(vec2 n, float r, float width, float centre, float half_span) {
	// A stroke of a circle, round at both ends: `centre` and `half_span` in radians.
	float a = atan(n.y, n.x) - centre;
	a = atan(sin(a), cos(a));
	vec2 q = vec2(cos(clamp(a, -half_span, half_span) + centre), sin(clamp(a, -half_span, half_span) + centre)) * r;
	return length(n - q) - width;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float rim = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 2.6);
	float glint = min(arc(n.xy, 0.74, 0.055, 2.36, 0.42), arc(n.xy, 0.74, 0.05, 1.62, 0.05));
	glint = min(glint, arc(n.xy, 0.82, 0.02, -0.75, 0.4) + 0.012);
	float aa = max(fwidth(glint), 0.004);
	float lit = 1.0 - smoothstep(-aa, aa, glint);
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(rim * 0.6 + lit, 0.0, 1.0));
	ALPHA = clamp(0.05 + 0.62 * rim + 0.6 * lit, 0.0, 0.92);
}
