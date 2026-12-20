shader_type spatial;
// The "bd" look (ArtStyle): the robots, bricks and props drawn like a colour manga, as in the
// story panels (tools/blender/story_panels.py). Flat paint in tones decided by a drawn light
// that always comes from the upper left of the camera: the light, a cold violet shade and a
// glint; dots of screentone in the deep shade; the contact shadows baked in Blender push the
// gaps into the shade. Unlit, so it costs no more than the Leve profile; the ink line around
// each robot is its hull (robots.gd, robot_outline.gdshader).
render_mode unshaded;

// The same inputs as robot_paint.gdshader: colour and finish in the vertices (alpha above 0.9
// marks lights), the baked occlusion in UV2. The other uniforms the game sets are kept so
// switching the look leaves no parameter behind.
uniform float wear : hint_range(0.0, 1.0) = 0.4;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.72;
uniform float studio_reflection = 1.0;
uniform float surface_detail = 0.0;
uniform vec3 haze = vec3(0.7, 0.8, 0.9);
uniform vec3 sun_dir = vec3(-0.45, 0.8, 0.45);
// The drawn light, in view space (x right, y up, z towards the camera).
const vec3 KEY = vec3(-0.5345, 0.5831, 0.5637);
const vec3 SHADE = vec3(0.55, 0.52, 0.72);
const vec3 DOT_INK = vec3(0.7, 0.68, 0.8);
// Screentone: the dot pitch in pixels.
uniform float dot_pitch = 6.0;

vec3 to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
}

float screentone(vec2 frag) {
	vec2 p = frag / dot_pitch;
	vec2 q = vec2(p.x + p.y, p.x - p.y) * 0.7071;
	return step(length(fract(q) - 0.5), 0.3);
}

varying vec3 world_normal;
varying vec3 world_position;

void vertex() {
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 nv = normalize(NORMAL);
	float finish = COLOR.a;
	vec3 paint = COLOR.rgb;
	if (finish > 0.9) {
		// Lights stay lights: flat and bright.
		ALBEDO = paint * 1.7;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		ALBEDO = to_srgb(ALBEDO);
#endif
	} else if (finish < 0.2 || (finish > 0.26 && finish < 0.29) || (finish > 0.3 && finish < 0.4)) {
		// (rock 0.05, cloud 0.15, turf 0.27, leaves 0.35; the robots' paint is 0.25, rust 0.295)
		// The painted scenery (ground, clouds, foliage): two flat tones from the world's sun,
		// the shade cold, as the colour manga does with backgrounds.
		float sun = dot(normalize(world_normal), normalize(sun_dir));
		vec3 c = sun > -0.05 ? paint : paint * mix(SHADE, vec3(1.0), 0.35);
		if (sun < -0.45) {
			c = mix(c, c * DOT_INK, screentone(FRAGCOORD.xy));
		}
		if (finish < 0.1) {
			// Far stone fades into the air, as in the shipped look (robot_paint.gdshader).
			float far = smoothstep(25.0, 110.0, length(world_position - CAMERA_POSITION_WORLD));
			c = mix(c * 1.15, haze, far * 0.6);
		}
		ALBEDO = c * 1.08;
	} else {
		float occlusion = mix(1.0, UV2.x, UV2.y);
		float lit = dot(nv, KEY) - (1.0 - occlusion) * ao_strength * 1.1;
		bool metal = finish > 0.65 && finish < 0.9;
		vec3 c = paint;
		if (lit < 0.04) {
			c *= SHADE;
		} else if (lit > (metal ? 0.7 : 0.86)) {
			c = mix(c, vec3(1.0), metal ? 0.55 : 0.42);
		}
		if (metal && lit >= 0.04) {
			// Anime metal: a bright band where the surface turns to face up.
			c = mix(c, vec3(1.0), 0.35 * step(abs(nv.y - 0.35), 0.06));
		}
		if (lit < -0.32) {
			c = mix(c, c * DOT_INK, screentone(FRAGCOORD.xy));
		}
		ALBEDO = c;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		if (!(finish > 0.2 && finish < 0.24)) {
			ALBEDO = to_srgb(ALBEDO);
		}
#endif
	}
}
