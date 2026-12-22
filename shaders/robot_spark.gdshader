shader_type spatial;
// Electricity (the new FAÍSCA's crest, the bolts between his thunder drums and the struck drumheads): a
// light of its own that never holds still. Every shard and every bolt crackles at its own beat, a brighter
// wave runs through them now and then, and the points shiver a little. The facets keep a hint of shade,
// so the blades of the crest still read as blades.
render_mode unshaded, shadows_disabled, cull_disabled;

uniform vec4 color : source_color = vec4(0.36, 0.71, 1.0, 1.0);
uniform vec4 hot : source_color = vec4(0.86, 0.96, 1.0, 1.0);
uniform float power = 1.0;       // 0 out, 1 as always, above it a thunderclap
uniform float shiver = 0.006;    // how far a point jumps, in metres
varying float beat;

float dice(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	float tick = floor(TIME * 14.0);
	vec3 cell = floor(VERTEX * 9.0);      // neighbours crackle together
	beat = dice(cell + tick * 0.37);
	VERTEX += (vec3(dice(cell.yzx + tick), dice(cell.zxy - tick), dice(cell + tick)) - 0.5) * 2.0 * shiver;
}

void fragment() {
	float facet = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float wave = pow(0.5 + 0.5 * sin(TIME * 5.0 + UV.y), 8.0);
	float lit = (0.84 + 0.34 * facet) * (0.92 + 0.26 * step(0.62, beat) + 0.24 * wave) * power;
	ALBEDO = mix(color.rgb * lit, hot.rgb * lit, clamp(0.18 + 0.4 * step(0.86, beat) + (power - 1.0) * 0.4, 0.0, 1.0));
}
