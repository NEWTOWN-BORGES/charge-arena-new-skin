shader_type spatial;
// Robot parts in the studio look, with real surfaces: glossy lacquered paint with a clear coat,
// polished metal, graphite chassis and lit sensors. A fine grain in the finish (orange peel on
// the paint, brushing on the metal) and a rim of light on the silhouettes keep them from
// reading as matte rubber.
render_mode diffuse_burley, specular_schlick_ggx;

// Colour and finish come from the vertices (see robots.gd): rgb is the paint in linear
// colour, alpha the finish: 1 glow, 0.75 metal, 0.5 dark chassis, 0.45 rubber, 0.25 paint.
uniform float wear : hint_range(0.0, 1.0) = 0.4;
uniform sampler2D surface_grain : filter_linear_mipmap, repeat_enable;
uniform float surface_detail = 1.0;
// The colour of the air far away (scenery fades into it).
uniform vec3 haze = vec3(0.55, 0.68, 0.82);
// Towards the sun (world space) and the strength of the painted scenery.
uniform vec3 sun_dir = vec3(-0.45, 0.75, 0.48);
uniform float paint_gain = 1.25;
// The contact shadows baked in Blender (UV2 = occlusion, 1 on the robots; 0 elsewhere): how much
// they darken, and a curve that keeps the open plates bright and the crevices deep.
uniform float ao_strength : hint_range(0.0, 1.0) = 0.72;
uniform float ao_curve = 0.65;
varying vec3 model_position;
// The roster's paint as it is, like the Blender renders (no extra boost).
vec3 studio(vec3 paint, float finish) {
 return paint;
}

// The Compatibility renderer (the phones') reads ALBEDO and EMISSION as sRGB and turns them into
// linear light itself (SHADER_IS_SRGB in its scene shader). The paint is worked out here in linear
// light (the vertex colours are linear), so it is handed over in sRGB: before, every colour was
// converted twice and came out far darker and more saturated than in the Blender renders.
vec3 to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
}

// The Blender studio (design_sheet.studio) seen from its 3/4 camera, in view space (x right, y up,
// z towards the camera): where its key (900 W), fill (420 W) and rim (700 W) area lights are.
const vec3 STUDIO_KEY = vec3(0.748, 0.514, 0.420);
const vec3 STUDIO_FILL = vec3(-0.485, 0.110, 0.868);
const vec3 STUDIO_RIM = vec3(-0.577, 0.637, -0.511);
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

varying vec3 model_normal;
varying vec3 world_position;
varying vec3 world_normal;
// Foliage and clouds are lit as one volume: the normal of the whole crown (from its middle,
// about 1.6 m above the tree's base at its scale) blended with the tuft's own.
varying vec3 volume_normal;

void vertex() {
	if (COLOR.a > 0.2 && COLOR.a < 0.24) {
		// Grass: the blades sway in the wind, the tips most, each tuft a little out of step.
		vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float sway = sin(TIME * 2.1 + root.x * 0.7 + root.z * 0.45) * 0.6 + sin(TIME * 3.4 + root.x * 1.3 - root.z) * 0.25;
		float bend = max(VERTEX.y, 0.0);
		VERTEX.x += sway * bend * bend * 1.6;
		VERTEX.z += sway * bend * bend * 0.9;
	}
	model_position = VERTEX;
	model_normal = NORMAL;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 middle = (MODEL_MATRIX * vec4(0.0, COLOR.a < 0.2 ? 0.5 : 1.6, 0.0, 1.0)).xyz;
	vec3 outward = normalize(world_position - middle + vec3(0.0, 0.0001, 0.0));
	volume_normal = normalize(mix(world_normal, outward, 0.65));
}

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float grain(vec3 p) {
	// Value noise: the grain of the finish.
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void fragment() {
	if (COLOR.a < 0.1) {
		// Rock: matte stone in strata and blotches, darker in the cracks facing down.
		float strata = 0.5 + 0.5 * sin(world_position.y * 3.1);
		float blotch = 0.5;
		float up = normalize(world_normal).y;
		vec3 stone = COLOR.rgb * (0.78 + 0.22 * strata + 0.2 * (blotch - 0.5)) * mix(0.7, 1.05, smoothstep(-0.5, 0.6, up));
		// Aerial perspective: far stone fades into the blue of the air.
		float far = smoothstep(25.0, 110.0, length(world_position - CAMERA_POSITION_WORLD));
		ALBEDO = mix(stone, haze, far * 0.6);
		// Light bounced up from the ground and the clouds below: undersides are never black.
		EMISSION = haze * far * 0.25 + stone * 0.22 * smoothstep(0.3, -0.8, up);
		ROUGHNESS = 0.92;
		SPECULAR = 0.2;
	} else if (COLOR.a < 0.2) {
		// Cloud, painted the anime way: warm white where the sun falls, a cool lavender-blue
		// shade underneath, the edge between them broken like brush strokes.
		vec3 n = normalize(mix(world_normal, volume_normal, 0.5));
		float brush = 0.5;
		float lit = dot(n, sun_dir) * 0.55 + n.y * 0.45 + (brush - 0.5) * 0.7;
		vec3 shade = vec3(0.56, 0.64, 0.8);
		vec3 mid = vec3(0.83, 0.87, 0.94);
		vec3 bright = vec3(1.0, 0.97, 0.9);
		vec3 cloud = mix(shade, mid, smoothstep(-0.12, -0.02, lit));
		cloud = mix(cloud, bright, smoothstep(0.3, 0.4, lit));
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		EMISSION = cloud * COLOR.rgb * paint_gain;
	} else if (COLOR.a > 0.26 && COLOR.a < 0.29) {
		// Turf: a meadow painted on the top of an island, sunlit and shaded patches.
		float patches = 0.5;
		vec3 turf = COLOR.rgb * mix(vec3(0.74, 0.86, 0.9), vec3(1.2, 1.16, 0.84), smoothstep(0.35, 0.7, patches));
		ALBEDO = turf;
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	} else if (COLOR.a > 0.2 && COLOR.a < 0.24) {
		// Grass blades: deep at the root, sunlit and warm at the tips.
		float t = clamp(model_position.y / 0.45, 0.0, 1.0);
		ALBEDO = COLOR.rgb * mix(vec3(0.55, 0.72, 0.74), vec3(1.28, 1.22, 0.86), t);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	} else if (COLOR.a > 0.3 && COLOR.a < 0.4) {
		// Foliage, painted the anime way: three flat tones (a teal shade, the leaf green and a
		// warm sunlit green), the borders between them broken into leaf-clump strokes, and the
		// underside of the crown in deep shade.
		vec3 n = normalize(volume_normal);
		float brush = 0.5;
		float lit = dot(n, sun_dir) * 0.8 + (brush - 0.5) * 1.0 + 0.1;
		vec3 base = COLOR.rgb;
		vec3 shade = base * vec3(0.5, 0.64, 0.7);
		vec3 mid = base * 0.95;
		vec3 bright = base * vec3(1.3, 1.26, 0.82) + vec3(0.02, 0.02, 0.0);
		vec3 leaves = mix(shade, mid, smoothstep(-0.14, -0.06, lit));
		leaves = mix(leaves, bright, smoothstep(0.42, 0.5, lit));
		leaves *= mix(0.72, 1.0, smoothstep(-0.8, 0.1, n.y));
		float far = smoothstep(25.0, 110.0, length(world_position - CAMERA_POSITION_WORLD));
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		EMISSION = mix(leaves, haze, far * 0.5) * paint_gain;
	} else {
		vec3 paint = studio(COLOR.rgb, COLOR.a);
		float finish = COLOR.a;
		bool glow = finish > 0.9;
		bool metal = finish > 0.65 && finish < 0.9;
		bool rubber = finish > 0.4 && finish < 0.48;
		bool dark = finish >= 0.48 && finish < 0.65;
		bool rust = finish > 0.29 && finish < 0.3;
		// A breath of dust towards the feet grounds the figure without dirtying it.
		float grime = smoothstep(0.5, 0.0, model_position.y) * 0.06 * (0.5 + wear);
		// One filtered lookup, shared by the roster: lacquer grain and brushed alloy.
		// Dominant-axis projection avoids stretching on the kit's differently oriented parts.
		vec3 axis = abs(normalize(model_normal));
		vec2 surface_uv = axis.y > max(axis.x, axis.z) ? model_position.xz : (axis.x > axis.z ? model_position.zy : model_position.xy);
		float texture_amount = 0.5;
		if (surface_detail > 0.5 && !glow) {
			vec2 repeat_scale = metal ? vec2(4.0, 0.7) : vec2(2.0);
			texture_amount = texture(surface_grain, surface_uv * repeat_scale).r;
		}
		// The contact shadows baked in Blender: every gap, rivet and joint darkens as in the renders.
		// (held in range: at the edge of a multisampled triangle the value runs a hair below zero, and its power is no number)
		float occlusion = clamp(mix(1.0, UV2.x, UV2.y), 0.0, 1.0);
		float shade = glow ? 1.0 : mix(1.0, pow(occlusion, ao_curve), ao_strength);
		ALBEDO = paint * (1.0 - grime) * (0.96 + 0.06 * texture_amount) * shade;
		// The finish of the Blender renders (design_sheet.materials): satin paint, polished metal,
		// a graphite chassis, matte rubber and dry rust; no lacquer coat, no tinted rim.
		METALLIC = metal ? 0.85 : (dark ? 0.35 : 0.0);
		ROUGHNESS = (metal ? 0.32 : (rubber ? 0.85 : (rust ? 0.9 : (dark ? 0.55 : 0.42)))) + (texture_amount - 0.5) * (metal ? 0.12 : 0.08);
		SPECULAR = rubber || rust ? 0.3 : 0.5;
		// The brass and the steel mirror the Blender studio (studio_env) instead of the arenas' blue dome
		// or the cards' empty sky; Godot tints the reflection with the metal's own colour.
		if (metal) {
			RADIANCE = vec4(studio_env(reflect(-VIEW, normalize(NORMAL))) * shade, 1.0);
		}
		AO = shade;
		AO_LIGHT_AFFECT = 0.25;
		EMISSION = glow ? paint * 2.1 : vec3(0.0);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		ALBEDO = to_srgb(ALBEDO);
		EMISSION = to_srgb(EMISSION);
#endif
	}
}
