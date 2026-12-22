shader_type spatial;
// The shock wave the new ECLIPSE lets go: a wall of darkness with a torn, burning crest, and the floor cracking under
// it (`ground`). Both meshes have radius 1 and are scaled out as the wave runs: an open band one unit tall
// (ArenaView.shock_wall_shape) and a flat square.
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(0.6, 0.36, 1.0, 1.0);
uniform float fade = 1.0;          // 1 as it leaves, 0 when it is spent
uniform float seed = 0.0;
uniform bool ground = false;

varying vec3 at;

float dice(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p, float lap) {
	// Value noise that closes on itself every `lap` steps along x (once round the wave).
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mod(i.x, lap), b = mod(i.x + 1.0, lap);
	return mix(mix(dice(vec2(a, i.y)), dice(vec2(b, i.y)), f.x), mix(dice(vec2(a, i.y + 1.0)), dice(vec2(b, i.y + 1.0)), f.x), f.y);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	float turn = atan(at.z, at.x) / TAU + 0.5;
	vec3 hot = mix(tint.rgb, vec3(1.0), 0.55);
	if (ground) {
		float r = length(at.xz);
		float gap = 0.985 - r;
		float front = smoothstep(-0.012, 0.0, gap) * exp(-max(gap, 0.0) * 34.0);
		// Cracks running back from the front: ridges of the noise, thinner the older they are.
		float vein = abs(noise(vec2(turn * 72.0, r * 9.0 + seed), 72.0) - 0.5) * 2.0;
		float crack = smoothstep(0.16, 0.0, vein) * smoothstep(0.0, 0.05, gap) * exp(-max(gap, 0.0) * 4.2);
		float dark = step(0.0, gap) * exp(-max(gap, 0.0) * 2.6) * 0.62;
		ALBEDO = hot * front * 2.2 + tint.rgb * crack * 1.7;
		ALPHA = clamp(max(front, max(crack, dark)), 0.0, 1.0) * smoothstep(0.0, 0.35, fade);
	} else {
		float rise = noise(vec2(turn * 44.0, seed + TIME * 5.0), 44.0);
		float spike = pow(noise(vec2(turn * 120.0, seed * 3.0 + TIME * 9.0), 120.0), 3.0);
		float edge = 0.42 + 0.34 * rise + 0.24 * spike;
		float under = edge - at.y;
		if (under < 0.0) discard;
		float up = clamp(at.y / edge, 0.0, 1.0);
		float crest = exp(-under * 15.0);
		float foot = exp(-at.y * 11.0);
		float streak = pow(noise(vec2(turn * 190.0, at.y * 3.0 - TIME * 7.0 + seed), 190.0), 4.0) * (1.0 - 0.6 * up);
		ALBEDO = vec3(0.012, 0.004, 0.03) + tint.rgb * (streak * 1.5 + foot * 0.9) + hot * crest * 1.8;
		ALPHA = clamp(max(mix(0.92, 0.42, up), max(crest, foot)), 0.0, 1.0) * smoothstep(0.0, 0.30, fade);
	}
}
