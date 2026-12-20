shader_type spatial;
// The "bd" look (ArtStyle, ComicLook): one pass over the whole screen that inks every edge of
// the 3D world, as the story panels do with Freestyle. It reads the depth buffer: where the
// inverse depth stops being flat (a silhouette against what is behind it, or a fold between two
// faces) the pixel goes to ink. Planes give a flat inverse depth on screen, so floors and walls
// stay clean however steeply they are seen. The quad covers the screen of whichever camera
// draws it (POSITION), on top of everything (depth test off, drawn last).
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 ink : source_color = vec4(0.035, 0.03, 0.05, 1.0);
// Half the line width in pixels, and how sharp a fold must be to be inked.
uniform float spread = 1.0;
uniform float silhouette = 0.06;
uniform float crease = 0.012;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float inverse_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv * 2.0 - 1.0, d * 2.0 - 1.0);
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 view = inv_proj * vec4(ndc, 1.0);
	return max(-view.w / view.z, 0.0);
}

void fragment() {
	vec2 px = spread / VIEWPORT_SIZE;
	float c = inverse_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	float l = inverse_depth(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float r = inverse_depth(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float u = inverse_depth(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float d = inverse_depth(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float near = max(max(max(l, r), max(u, d)), c) + 1e-6;
	// A jump (silhouette): one neighbour much nearer than this pixel.
	float jump = (near - min(c, near)) / near;
	// A fold (crease): the slope of the inverse depth changes.
	float fold = (abs(l + r - 2.0 * c) + abs(u + d - 2.0 * c)) / near;
	float line = max(smoothstep(silhouette * 0.5, silhouette, jump), smoothstep(crease * 0.5, crease, fold));
	ALBEDO = ink.rgb;
	ALPHA = line * ink.a;
}
