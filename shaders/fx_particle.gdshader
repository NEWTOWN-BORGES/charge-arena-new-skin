shader_type spatial;
// GPU particles for the arena's effects. Each instance is written once when it is born and
// the shader animates it from then on, so a burst costs nothing per frame on the CPU.
// Instance transform packs the launch: origin = position, basis x = velocity,
// basis y = (size at birth, size at death, gravity), basis z = (drag, stretch, rise).
// INSTANCE_CUSTOM = (birth time, lifetime, seed, spin). COLOR = tint.
// kind: 0 glow, 1 spark (stretched along its motion), 2 star, 3 shock ring on the floor, 4 fire.
// Light with the alpha already multiplied in: it adds its glow and still covers a little of
// what is behind, so it burns on a dark court and reads on a bright one. Everything is born
// white-hot and cools down to its own colour.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;

uniform float now = 0.0;
uniform int kind = 0;
varying vec4 tint;
varying float age_k;
varying vec2 quad;
varying flat float seed;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	seed = c.z;
	float age = now - c.x;
	float k = age / max(c.y, 0.001);
	tint = COLOR;
	age_k = k;
	quad = UV;
	if (k < 0.0 || k > 1.0) {
		VERTEX = vec3(0.0, 0.0, 100.0);
	} else {
		vec3 p0 = MODEL_MATRIX[3].xyz;
		vec3 v0 = MODEL_MATRIX[0].xyz;
		vec3 prm = MODEL_MATRIX[1].xyz;
		vec3 ext = MODEL_MATRIX[2].xyz;
		float drag = max(ext.x, 0.0001);
		float travel = (1.0 - exp(-drag * age)) / drag;
		vec3 p = p0 + v0 * travel + vec3(0.0, 0.5 * prm.z * age * age + ext.z * age, 0.0);
		// Sizes swell quickly then ease towards their end size.
		float size = mix(prm.x, prm.y, 1.0 - pow(1.0 - k, 2.0));
		vec2 corner = VERTEX.xy;
		vec3 view_p;
		if (kind == 3) {
			view_p = (VIEW_MATRIX * vec4(p + vec3(corner.x, 0.0, corner.y) * size, 1.0)).xyz;
		} else {
			view_p = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
			if (kind == 1) {
				vec3 vel = v0 * exp(-drag * age) + vec3(0.0, prm.z * age + ext.z, 0.0);
				vec2 dir = (VIEW_MATRIX * vec4(vel, 0.0)).xy;
				float speed = length(dir);
				vec2 ax = speed > 0.001 ? dir / speed : vec2(1.0, 0.0);
				vec2 ay = vec2(-ax.y, ax.x);
				view_p.xy += ax * corner.x * size * (1.9 + speed * ext.y * 1.6) + ay * corner.y * size * 0.80;
			} else {
				float turn = c.w * age + c.z * 6.283;
				mat2 r = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
				view_p.xy += r * corner * size;
			}
		}
		VERTEX = view_p;
	}
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 q = quad * 2.0 - 1.0;
	float d = length(q);
	float age = clamp(age_k, 0.0, 1.0);
	float grey = dot(tint.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 vivid = clamp(mix(vec3(grey), tint.rgb, 1.5), 0.0, 1.0);
	// White-hot at birth, its own colour in the middle, a deeper one as it dies.
	vec3 body = mix(vivid, vivid * vivid * 0.9, smoothstep(0.45, 1.0, age));
	float heat = 1.0 - smoothstep(0.0, 0.62, age);
	float halo = 0.0;                  // the soft light around it
	float solid = 0.0;                 // its body
	float core = 0.0;                  // the white in the middle
	float fade = (1.0 - age) * smoothstep(0.0, 0.05, age + 0.02);
	if (kind == 1) {
		// A streak like a sliver of a laser: a thin white line inside its own glow, brighter at the tip.
		float along = smoothstep(-1.0, 0.35, q.x) * smoothstep(1.0, 0.72, q.x);
		float side = abs(q.y) / mix(0.30, 1.0, smoothstep(-1.0, 0.5, q.x));
		halo = pow(max(0.0, 1.0 - side), 2.4) * along * 0.75;
		solid = smoothstep(0.34, 0.16, side) * along;
		core = smoothstep(0.17, 0.06, side) * along;
		fade = pow(1.0 - age, 0.8);
	} else if (kind == 2) {
		// A flare: four long thin rays, four short ones between them, and a burning centre.
		vec2 k = abs(q);
		vec2 g = abs(vec2(q.x + q.y, q.x - q.y)) * 0.7071;
		float rays = max(smoothstep(0.10, 0.0, k.y * (1.0 + k.x * 3.0)) * pow(max(0.0, 1.0 - k.x), 1.5), smoothstep(0.10, 0.0, k.x * (1.0 + k.y * 3.0)) * pow(max(0.0, 1.0 - k.y), 1.5));
		float minor = max(smoothstep(0.08, 0.0, g.y) * pow(max(0.0, 1.0 - g.x * 1.9), 1.5), smoothstep(0.08, 0.0, g.x) * pow(max(0.0, 1.0 - g.y * 1.9), 1.5));
		halo = pow(max(0.0, 1.0 - d), 3.0) * 0.9 + rays * 0.35;
		solid = clamp(rays + minor * 0.8 + smoothstep(0.34, 0.14, d), 0.0, 1.0);
		core = clamp(smoothstep(0.24, 0.06, d) + rays * smoothstep(0.85, 0.15, d), 0.0, 1.0);
	} else if (kind == 3) {
		// A shock wave along the floor: a hard bright front, the light it drags behind it breaking into rays.
		float front = 0.90;
		float behind = clamp((front - d) / 0.62, 0.0, 1.0);
		float a = atan(q.y, q.x);
		float ray = noise(vec2(a * 9.0 + seed * 40.0, d * 3.0 - age * 5.0)) * 0.65 + noise(vec2(a * 23.0 - seed * 17.0, d * 5.0)) * 0.35;
		float aa = max(fwidth(d), 0.010);
		float line = 1.0 - smoothstep(0.022, 0.022 + aa * 1.5, abs(d - front));
		float wake = step(d, front) * pow(1.0 - behind, 2.6) * (0.35 + ray);
		halo = wake * 0.85 + smoothstep(0.10, 0.0, abs(d - front)) * 0.45;
		solid = line;
		core = 1.0 - smoothstep(0.007, 0.016 + aa, abs(d - front));
		fade = pow(1.0 - age, 1.25);
		heat = 1.0 - smoothstep(0.0, 0.85, age);
	} else if (kind == 4) {
		// Fire: a ball of flame with its edge eaten away as it burns out, from white through its colour to soot.
		vec2 flow = q * 1.7 + vec2(seed * 31.0, seed * 17.0 - age * 1.8);
		float n = noise(flow) * 0.55 + noise(flow * 2.3 + 7.0) * 0.30 + noise(flow * 4.9 + 3.0) * 0.15;
		float ball = 1.0 - d;
		float eaten = ball * 1.35 + (n - 0.5) * 1.15 - age * 1.05;
		solid = smoothstep(0.02, 0.16, eaten) * smoothstep(1.0, 0.86, d);
		core = smoothstep(0.42, 0.85, eaten);
		halo = pow(max(0.0, 1.0 - d), 2.2) * (1.0 - age) * 0.7;
		float cold = smoothstep(0.35, 0.95, age + (0.5 - n) * 0.5);
		// Real fire goes yellow inside and ends in soot; plasma of any other colour pales inside and sinks into a deeper one.
		float warm = smoothstep(0.05, 0.40, vivid.r - vivid.b) * smoothstep(-0.15, 0.10, vivid.r - vivid.g);
		vec3 inside = mix(mix(vivid, vec3(1.0), 0.62), vec3(1.0, 0.86, 0.45), warm);
		vec3 ash = mix(vivid * vivid * 0.28, vec3(0.10, 0.085, 0.10), warm);
		body = mix(mix(vivid, inside, smoothstep(0.18, 0.55, eaten)), ash, cold);
		heat = 1.0 - smoothstep(0.10, 0.55, age);
		fade = 1.0 - smoothstep(0.72, 1.0, age);
		vec3 flame = body * solid + vivid * halo * (1.0 - cold);
		flame = mix(flame, vec3(1.0, 0.97, 0.88), core * heat);
		ALBEDO = flame * fade * tint.a;
		ALPHA = clamp(max(solid, halo * 0.5) * fade * tint.a, 0.0, 1.0);
	} else {
		// A mote of energy.
		halo = pow(max(0.0, 1.0 - d), 2.0);
		solid = pow(smoothstep(0.62, 0.05, d), 1.6);
		core = pow(smoothstep(0.40, 0.02, d), 1.5);
	}
	if (kind != 4) {
		vec3 hot = mix(vivid, vec3(1.0, 0.99, 0.94), 0.45 + 0.50 * heat);
		vec3 color = body * halo;
		color = mix(color, body * 1.05, solid);
		color = mix(color, hot, core);
		float cover = clamp(max(max(halo * 0.78, solid), core), 0.0, 1.0);
		ALBEDO = color * fade * tint.a;
		float seen = fade * tint.a;
		ALPHA = cover * seen * mix(0.35, 1.0, seen);
	}
}
