shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
// Draws everything built with MeshMaker. Each corner carries its paint, how much light reaches
// it, what it's made of, how far it sways and how much it glows.

#include "daylight.gdshaderinc"

uniform sampler2DArray surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray bumps : filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec3 coat = vec3(1.0); // the colour of PAINTED parts, so ships can share a mesh

const int ROCK = 4;
const int IRON = 10;
const int POLISHED = 11;
const int SKIN = 14;
const int WINDOW = 24;
const int GEM = 25;
const int PAINTED = 26;
const int FEATHERS = 27;
const int HORN = 28;
const int CHARRED = 29;
const int MAGMA = 30;
const int COINS = 31;

varying flat int kind;
varying float glowing;
varying vec3 world;
varying vec3 local;
varying vec3 local_normal;
varying mat3 turn; // from the model to the camera

void vertex() {
	int extra = int(CUSTOM0.x + 0.5); // three small numbers packed into one
	kind = extra & 31;
	float sway = float((extra >> 5) & 255) / 255.0;
	glowing = float((extra >> 13) & 255) / 255.0;
	local = VERTEX;
	local_normal = NORMAL;
	turn = mat3(MODELVIEW_MATRIX);
	vec3 where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (sway > 0.0) {
		float gust = 0.5 + 0.6 * sin(TIME * 1.7 + where.x * 0.35 + where.z * 0.27) + 0.25 * sin(TIME * 3.1 + where.x * 0.9);
		VERTEX += vec3(wind.x, 0.0, wind.y) * mat3(MODEL_MATRIX) * gust * sway;
	}
	world = where;
}

// Tilts a normal by a bump map without needing tangents: `u` and `v` are the ways the picture
// runs across the surface, worked out from how the uv changes between pixels.
vec3 bend(vec3 normal, vec3 spot, vec2 uv, vec2 tilt) {
	vec3 across = dFdx(spot);
	vec3 down = dFdy(spot);
	vec2 uv_across = dFdx(uv);
	vec2 uv_down = dFdy(uv);
	vec3 a = cross(down, normal);
	vec3 b = cross(normal, across);
	vec3 u = a * uv_across.x + b * uv_down.x;
	vec3 v = a * uv_across.y + b * uv_down.y;
	float size = inversesqrt(max(max(dot(u, u), dot(v, v)), 1e-20));
	float side = dot(cross(across, down), normal) < 0.0 ? -1.0 : 1.0;
	return normalize(normal + (u * tilt.x + v * tilt.y) * size * side);
}

// Rows of round-tipped feathers, each lying over the next. Gives how far along its feather a
// point is, how far from the feather's middle, and how far from the tip of the one on top.
vec3 feather(vec2 spot) {
	float row = floor(spot.x);
	float along = spot.x - row;
	float odd = 0.5 * mod(row, 2.0);
	float side = fract(spot.y + 0.5 - odd) - 0.5; // the row on top reaches into this one
	float tip = 0.85 * sqrt(max(1.0 - 4.0 * side * side, 0.0));
	if (along < tip) {
		return vec3((along + 1.0) / (tip + 1.0), side, 1.0);
	}
	return vec3(along * 0.55, fract(spot.y + odd) - 0.5, along - tip);
}

// Coins lying every which way, over and under each other. Gives which way the one you can see
// leans, how far you are from its middle (1 is its edge), and its luck, which is 0 in the gaps.
vec4 coins(vec2 spot) {
	vec4 seen = vec4(0.0, 0.0, 1.0, 0.0);
	vec2 cell = floor(spot);
	for (int i = 0; i < 9; i++) {
		vec2 at = cell + vec2(float(i % 3), float(i / 3)) - 1.0;
		vec3 luck = fract(sin(vec3(dot(at, vec2(127.1, 311.7)), dot(at, vec2(269.5, 183.3)), dot(at, vec2(419.2, 371.9)))) * 43758.5453);
		vec2 to = spot - at - luck.xy;
		float far = length(to) / 0.78;
		if (far < 1.0 && luck.z > seen.w) {
			seen = vec4((luck.yx - 0.5) * 1.1 + to * smoothstep(0.7, 1.0, far) * 1.2, far, luck.z);
		}
	}
	return seen;
}

float luck(vec3 p) { // looks random, from 0 to 1, for whole numbers
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

// Smooth hills and valleys, from 0 to 1. Worked out instead of looked up, because pictures are
// squeezed to save memory, and that shows as soon as you ask where exactly one is half bright.
float hills(vec3 p) {
	vec3 at = floor(p);
	vec3 f = p - at;
	f = f * f * (3.0 - 2.0 * f);
	vec2 step = vec2(0.0, 1.0);
	vec4 low = vec4(luck(at), luck(at + step.yxx), luck(at + step.xyx), luck(at + step.yyx));
	vec4 high = vec4(luck(at + step.xxy), luck(at + step.yxy), luck(at + step.xyy), luck(at + step.yyy));
	vec4 row = mix(low, high, f.z);
	vec2 pair = mix(row.xz, row.yw, f.x);
	return mix(pair.x, pair.y, f.y);
}

void fragment() {
	vec3 normal = normalize(NORMAL);
	vec3 look;
	float rough;
	float embers = 0.0; // how much fire you can see inside it
	if (kind == ROCK || kind == MAGMA) { // seen from three sides and blended, because rocks have no edges to follow
		vec3 n = normalize(local_normal);
		vec3 share = pow(abs(n), vec3(4.0));
		share /= share.x + share.y + share.z;
		vec3 p = local / 4.0;
		look = texture(surfaces, vec3(p.zy, 4.0)).rgb * share.x + texture(surfaces, vec3(p.xz, 4.0)).rgb * share.y
				+ texture(surfaces, vec3(p.xy, 4.0)).rgb * share.z;
		vec3 q = local.zxy / 19.0; // a second, bigger copy hides the fact that the picture repeats
		vec3 broad = texture(surfaces, vec3(q.xz, 4.0)).rgb * share.x + texture(surfaces, vec3(q.xy, 4.0)).rgb * share.y
				+ texture(surfaces, vec3(q.yz, 4.0)).rgb * share.z;
		look = mix(look, broad, mix(0.35, 0.72, smoothstep(10.0, 60.0, length(VERTEX))));
		vec3 x = texture(bumps, vec3(p.zy, 4.0)).rgb;
		vec3 y = texture(bumps, vec3(p.xz, 4.0)).rgb;
		vec3 z = texture(bumps, vec3(p.xy, 4.0)).rgb;
		rough = x.z * share.x + y.z * share.y + z.z * share.z;
		vec3 tilt = vec3(0.0, x.y - 0.5, x.x - 0.5) * share.x + vec3(y.x - 0.5, 0.0, y.y - 0.5) * share.y + vec3(z.x - 0.5, z.y - 0.5, 0.0) * share.z;
		normal = normalize(turn * normalize(n + tilt * 2.0));
		if (kind == MAGMA) { // molten veins, along the lines where the hills are exactly half high
			float wide = hills(local * 0.9 + 7.0);
			float vein = abs(hills(local * 2.7 + 1.3 * hills(local * 4.3)) - 0.5);
			float crack = abs(hills(local * 8.0 + 2.0 * hills(local * 11.0)) - 0.5);
			embers = max(smoothstep(0.1, 0.0, vein), 0.7 * smoothstep(0.09, 0.0, crack)) * smoothstep(0.2, 0.55, wide) * (0.78 + 0.22 * sin(TIME * 1.1 + wide * 30.0));
		}
	} else if (kind == COINS) { // looked at from whichever side it faces most
		vec3 n = normalize(local_normal);
		vec3 faces = abs(n);
		bool is_flat = faces.y > max(faces.x, faces.z) * 0.8;
		bool is_side = faces.x > faces.z;
		vec4 coin = coins((is_flat ? local.xz : is_side ? local.zy : local.xy) / 0.056);
		float clear = 1.0 - smoothstep(0.3, 1.1, length(fwidth(local)) / 0.056); // too small to see from further away
		vec3 lean = is_flat ? vec3(coin.x, 0.0, coin.y) : is_side ? vec3(0.0, coin.y, coin.x) : vec3(coin.xy, 0.0);
		normal = normalize(turn * normalize(n + lean * clear));
		float seen = coin.w == 0.0 ? 0.12 : mix(0.45, 1.12, coin.w) * (1.0 - 0.5 * smoothstep(0.84, 0.97, coin.z)) * (1.0 - 0.2 * smoothstep(0.1, 0.0, abs(coin.z - 0.7)));
		look = vec3(0.5) * mix(0.72, seen, clear);
		if (fract(coin.w * 37.0) < 0.12) { // the odd silver one
			look *= mix(vec3(1.0), vec3(0.82, 1.08, 2.6), clear);
		}
		rough = 0.36;
	} else {
		float picture = kind == PAINTED || kind == CHARRED ? 2.0 : kind == FEATHERS ? 22.0 : kind == HORN ? 14.0 : kind < WINDOW ? float(kind) : 0.0; // 2 is planks, 22 is hair and 14 is skin
		look = texture(surfaces, vec3(UV, picture)).rgb;
		vec3 bump = texture(bumps, vec3(UV, picture)).rgb;
		rough = bump.z;
		if (kind == FEATHERS) {
			vec2 spot = UV * vec2(9.0, 10.0);
			vec3 at = feather(spot);
			float clear = 1.0 - smoothstep(0.25, 0.8, max(fwidth(UV.x) * 9.0, fwidth(UV.y) * 10.0)); // too small to see from further away
			float shine = mix(0.8, 1.12, smoothstep(0.35, 1.0, at.x)) * mix(0.62, 1.0, smoothstep(0.0, 0.22, at.z)) * (1.0 - 0.14 * smoothstep(0.05, 0.0, abs(at.y)));
			look = mix(vec3(0.5), look, 0.3) * mix(0.94, shine, clear);
			bump.xy = mix(vec2(0.5), bump.xy, 0.35) + vec2(-0.1, at.y * 0.45) * clear;
			rough = 0.62;
		}
		if (kind == POLISHED) { // looked after, so it's only a little tarnished
			look = mix(vec3(0.5), look, 0.45);
			rough = mix(0.28, rough, 0.55);
		}
		if (kind == PAINTED) { // it fills in most of the grain and shines a little
			look = mix(vec3(0.47), look, 0.5);
			bump.xy = mix(vec2(0.5), bump.xy, 0.7);
			rough = mix(0.4, rough, 0.35);
		}
		if (kind == CHARRED) { // fire in the gaps between the boards, that comes and goes
			float gust = texture(surfaces, vec3(world.xz / 9.0 + vec2(world.y / 5.0, TIME * 0.05), 0.0)).g;
			embers = (1.0 - smoothstep(0.1, 0.24, look.g)) * smoothstep(0.4, 0.62, gust) + 0.25 * smoothstep(0.58, 0.72, gust) * look.g;
			look *= 0.8;
			rough = 0.95;
		}
		if (kind == SKIN) {
			bump.xy = mix(vec2(0.5), bump.xy, 0.6);
			rough += 0.07;
		} else if (kind == HORN) {
			bump.xy = mix(vec2(0.5), bump.xy, 0.15);
			rough = 0.38;
		}
		normal = bend(normal, VERTEX, UV, bump.xy * 2.0 - 1.0);
	}
	vec3 color = kind == PAINTED ? COLOR.rgb * coat : COLOR.rgb;
	vec3 paint = real(color * look * 2.0);
	float metal = kind == POLISHED || kind == COINS ? 0.95 - 0.5 * how_colourful(paint) : kind == IRON ? 0.75 * (1.0 - smoothstep(0.55, 0.85, rough)) : 0.0;
	vec3 lit = real(COLOR.rgb) * glowing * mix(0.35, 3.2, night);
	if (kind == WINDOW) { // dark and shiny by day, lit from inside at night
		paint *= 0.05;
		rough = 0.12;
		lit *= smoothstep(0.1, 0.6, night);
	} else if (kind == GEM) { // light gets inside and comes back out coloured
		normal = normalize(NORMAL);
		paint = real(COLOR.rgb) * COLOR.a;
		rough = 0.08;
		lit += paint * (sky_light + sun_light * 0.35) * (0.25 + 0.75 * pow(max(dot(normal, VIEW), 0.0), 2.0)) * COLOR.a * COLOR.a;
	}

	lit += vec3(2.9, 0.5, 0.035) * embers * embers + vec3(1.5, 0.75, 0.12) * pow(embers, 6.0);

	vec3 up = (INV_VIEW_MATRIX * vec4(normal, 0.0)).xyz;
	// Things are darker and shinier at the waterline and in the rain.
	float damp = max(1.0 - smoothstep(0.1, 0.75, world.y), wet * smoothstep(0.1, 0.9, up.y) * 0.8);
	paint *= 1.0 - 0.45 * damp * (1.0 - metal);
	rough = mix(rough, rough * 0.45, damp);

	NORMAL = normal;
	_paint = paint;
	_finish = vec4(rough, metal, kind == SKIN || kind == HORN ? -1.0 : 0.0, COLOR.a);
	_shade = shade(paint, up, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, rough, metal, COLOR.a) + lit;
	SHOW;
}
