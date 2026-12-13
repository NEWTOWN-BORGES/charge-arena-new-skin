shader_type spatial;
// The Leve profile (the Redmi 15C): no per-light passes. The robots carry the Blender studio
// with them (its grey dome and its three lights, seen from the camera) and a small highlight, so
// they look as in the renders at the cost of an unlit material. The scenery keeps its painted light.
render_mode unshaded;

// Colour and finish come from the vertices (see robots.gd); alpha 1 marks lights. UV2 brings
// the contact shadows baked in Blender (occlusion, 1 on the robots; 0 elsewhere).
uniform float wear : hint_range(0.0, 1.0) = 0.4;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.72;
uniform float ao_curve = 0.65;
// The Blender studio (design_sheet.studio) seen from its 3/4 camera, in view space (x right, y up,
// z towards the camera): the key (900 W), fill (420 W) and rim (700 W) area lights in their
// balance, and how bright they are here, where nothing else lights the robots.
const vec3 STUDIO_KEY = vec3(0.748, 0.514, 0.420);
const vec3 STUDIO_FILL = vec3(-0.485, 0.110, 0.868);
const vec3 STUDIO_RIM = vec3(-0.577, 0.637, -0.511);
uniform float studio_gain = 1.35;
uniform float dome_gain = 1.0;
uniform float sheen_gain = 1.0;
// The Blender studio as the metal sees it (design_sheet.studio), in view space, measured on a chrome
// sphere rendered there (tools/blender/studio_probe.py; roughness 0.32, the robots' metal): the lit
// studio floor below the horizon, the grey world (with the lamps' soft glow) above, and the key, fill
// and rim lamps as soft lobes (their peak and spread). Mirrored in the brass, the bright floor and
// those broad lobes are what make it read as gold in the renders; lower at night (robots.gd), where
// there is no bright studio.
const vec3 STUDIO_UP = vec3(0.0, 0.950, 0.313);
const vec3 STUDIO_SKY = vec3(0.577, 0.605, 0.633);
const vec3 STUDIO_FLOOR = vec3(1.785, 1.947, 2.105);
const vec3 STUDIO_PEAK = vec3(15.66, 10.69, 19.09);
const vec3 STUDIO_SPREAD = vec3(0.32, 0.368, 0.329);
uniform float studio_reflection = 1.0;

vec3 studio_env(vec3 r) {
	vec3 env = mix(STUDIO_FLOOR, STUDIO_SKY, smoothstep(-0.4, 0.0, dot(r, STUDIO_UP)));
	// 2 (1 - cos) is the angle squared, near enough for these lobes.
	vec3 angle2 = 2.0 * (1.0 - vec3(dot(r, STUDIO_KEY), dot(r, STUDIO_FILL), dot(r, STUDIO_RIM)));
	vec3 lobes = STUDIO_PEAK * exp(-angle2 / (STUDIO_SPREAD * STUDIO_SPREAD));
	return (env + vec3(lobes.x + lobes.y + lobes.z)) * studio_reflection;
}

varying vec3 world_normal;
// The roster's paint as it is, like the Blender renders (no extra boost).
vec3 studio(vec3 paint, float finish) {
 return paint;
}

// The Compatibility renderer reads ALBEDO as sRGB and turns it into linear light itself; the
// studio light is worked out here in linear light, so it is handed over in sRGB (see
// robot_paint.gdshader: before, every colour was converted twice and came out far too dark).
vec3 to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
}

// Godot's own environment formula (its scene shader, Lazarov 2013): how much of the mirrored studio
// a surface of this roughness gives back, so the metal here matches robot_paint.gdshader.
vec2 env_brdf(float roughness, float ndotv) {
	const vec4 c0 = vec4(-1.0, -0.0275, -0.572, 0.022);
	const vec4 c1 = vec4(1.0, 0.0425, 1.04, -0.04);
	vec4 r = roughness * c0 + c1;
	float a004 = min(r.x * r.x, exp2(-9.28 * ndotv)) * r.x + r.y;
	return vec2(-1.04, 1.04) * a004 + r.zw;
}

void vertex() {
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(world_normal);
	float finish = COLOR.a;
	vec3 key_dir = normalize(vec3(-0.45, 0.8, 0.45));
	float wrap = clamp(dot(n, key_dir) * 0.5 + 0.5, 0.0, 1.0);
	vec3 fill = mix(vec3(0.42, 0.44, 0.47), vec3(0.78, 0.8, 0.83), n.y * 0.5 + 0.5);
	// Satin, like the Blender renders: a soft highlight (a little tighter on metal), none on
	// rubber and rust.
	bool metal = finish > 0.65 && finish < 0.9;
	float gloss = finish > 0.9 ? 0.0 : ((finish > 0.4 && finish < 0.48) || (finish > 0.29 && finish < 0.3) ? 0.03 : (metal ? 0.22 : 0.12));
	// The contact shadows baked in Blender darken the gaps, rivets and joints.
	float occlusion = mix(1.0, UV2.x, UV2.y);
	float shade = mix(1.0, pow(occlusion, ao_curve), ao_strength);
	// The Blender studio, carried with the camera as in robot_paint.gdshader: its grey dome and
	// its three lights (key from the upper right, fill from the left, rim from behind), smooth
	// all the way (no hard band, no blue shadow, no tinted rim).
	vec3 nv = normalize(NORMAL);
	float lamps = max(dot(nv, STUDIO_KEY), 0.0) + 0.87 * max(dot(nv, STUDIO_FILL), 0.0) + 1.3 * max(dot(nv, STUDIO_RIM), 0.0);
	vec3 dome = vec3(0.341, 0.3685, 0.396) * mix(0.6, 1.0, n.y * 0.5 + 0.5);
	// The key's highlight, seen from the camera, and the studio mirrored at grazing angles (the
	// sheen that keeps the dark chassis and the rubber grey instead of black, as in the renders).
	float studio_shine = pow(clamp(dot(nv, normalize(STUDIO_KEY + vec3(0.0, 0.0, 1.0))), 0.0, 1.0), metal ? 30.0 : 16.0);
	float sheen = (0.03 + 0.35 * pow(1.0 - clamp(nv.z, 0.0, 1.0), 3.0)) * sheen_gain;
	vec3 lit = studio(COLOR.rgb, finish) * (dome * dome_gain + vec3(lamps * studio_gain)) * shade + vec3((studio_shine * gloss * 1.6 + sheen) * shade);
	if (metal) {
		// The metal as in robot_paint.gdshader (85% metal, roughness 0.32): a little of the studio's
		// light and the studio mirrored (studio_env), tinted by the metal's colour.
		vec3 view = normalize(VIEW);
		vec3 f0 = mix(vec3(0.04), COLOR.rgb, 0.85);
		vec2 brdf = env_brdf(0.32, clamp(dot(nv, view), 0.0, 1.0));
		vec3 mirror = studio_env(reflect(-view, nv)) * (brdf.x * f0 + brdf.y * clamp(50.0 * f0.g, 0.85, 1.0));
		lit = COLOR.rgb * (dome * dome_gain + vec3(lamps * studio_gain)) * 0.15 * shade + mirror * shade;
	}
	ALBEDO = finish > 0.9 ? COLOR.rgb * 1.9 : lit;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// (the grass keeps its old tuning: only the robots' paint and lights go over to sRGB)
	if (!(finish > 0.2 && finish < 0.24)) {
		ALBEDO = to_srgb(ALBEDO);
	}
#endif
	float sun = dot(n, key_dir);
	if (finish < 0.1) {
		ALBEDO = COLOR.rgb * (fill * 0.6 + vec3(1.0, 0.97, 0.9) * wrap * 0.65);
	} else if (finish < 0.2) {
		// Cloud, painted: warm white in the sun, a cool blue shade underneath.
		float lit = sun * 0.55 + n.y * 0.45;
		vec3 cloud = mix(vec3(0.56, 0.64, 0.8), vec3(0.83, 0.87, 0.94), smoothstep(-0.12, -0.02, lit));
		ALBEDO = COLOR.rgb * mix(cloud, vec3(1.0, 0.97, 0.9), smoothstep(0.3, 0.4, lit)) * 1.2;
	} else if (finish > 0.26 && finish < 0.29) {
		ALBEDO = COLOR.rgb * (fill * 0.6 + vec3(1.0, 0.97, 0.9) * wrap * 0.7);
	} else if (finish > 0.3 && finish < 0.4) {
		// Foliage, painted: a teal shade, the leaf green and a warm sunlit green.
		float lit = sun * 0.8 + 0.1;
		vec3 leaves = mix(COLOR.rgb * vec3(0.5, 0.64, 0.7), COLOR.rgb * 0.95, smoothstep(-0.14, -0.06, lit));
		leaves = mix(leaves, COLOR.rgb * vec3(1.3, 1.26, 0.82), smoothstep(0.42, 0.5, lit));
		ALBEDO = leaves * mix(0.72, 1.0, smoothstep(-0.8, 0.1, n.y)) * 1.25;
	}
}
