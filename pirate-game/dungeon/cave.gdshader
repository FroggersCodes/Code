shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
// The inside of the mountain. cave.gd stores what's where in each corner's colour: red is light
// from lava, green is cut stone, blue is fire in the rock, and alpha is shade. Under the sea, red is
// light from a lake of brine, and blue is where coral has spread over the rock.

#include "res://models/daylight.gdshaderinc"

uniform sampler2DArray surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray bumps : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ripples : filter_linear_mipmap_anisotropic, repeat_enable; // blue is a lace of thin lines
uniform vec3 rock : source_color = vec3(0.4);
uniform vec3 stone : source_color = vec3(0.4);
uniform vec3 ground : source_color = vec3(0.4);
uniform float ground_look = 20.0; // which picture the floor uses
uniform float ground_size = 2.6; // how many metres of floor it covers
uniform float veins = 0.0;
uniform vec3 heat_tint = vec3(3.4, 0.86, 0.13);
uniform float caustics = 0.0; // wobbling lines of light from the waves above
uniform float crust = 0.0; // coral that grows flat on the rock
uniform float specks = 0.0; // tiny things that glow in the dark

uniform vec2 turned = vec2(1.0, 0.0); // which way its walls run

const float PLAIN = 0.0;
const float MASONRY = 3.0;
const float ROCK = 4.0;

varying vec3 local;
varying vec3 out_way;
varying mat3 turn; // from the model to the camera

void vertex() {
	local = VERTEX;
	out_way = NORMAL;
	turn = mat3(MODELVIEW_MATRIX);
}

const vec3 CRUSTS[6] = vec3[](vec3(0.80, 0.40, 0.48), vec3(0.88, 0.58, 0.34), vec3(0.58, 0.45, 0.72), vec3(0.82, 0.74, 0.44), vec3(0.40, 0.66, 0.60), vec3(0.82, 0.76, 0.68));

float chance(vec3 cell) {
	return fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

// Two laces drifting across each other. Where their lines meet, the light is brightest.
float wobbling_light(vec2 p) {
	float a = texture(ripples, p / 5.3 + vec2(TIME * 0.012, TIME * 0.008)).b;
	float b = texture(ripples, p.yx / 4.1 - vec2(TIME * 0.010, TIME * 0.013)).b;
	return smoothstep(0.16, 0.8, min(a, b));
}

// Turned to line up with the walls, so that rows of stones run along them.
vec3 lined_up(vec3 v) {
	return vec3(v.x * turned.x - v.z * turned.y, v.y, v.x * turned.y + v.z * turned.x);
}

vec3 turned_back(vec3 v) {
	return vec3(v.x * turned.x + v.z * turned.y, v.y, v.z * turned.x - v.x * turned.y);
}

void fragment() {
	vec3 up = normalize(out_way);
	float away = length(VERTEX);
	float broad = texture(surfaces, vec3(local.xz / 23.0 + local.y / 31.0, PLAIN)).g; // big soft patches
	float fine = texture(surfaces, vec3(local.xz / 6.1 + local.y / 7.3, PLAIN)).g;
	float vary = (broad - 0.5) * 2.4 + (fine - 0.5) * 1.3;
	float far = smoothstep(9.0, 45.0, away);

	// Bare rock, seen from three sides so nothing stretches. A second, bigger copy hides the fact
	// that the picture repeats.
	vec3 share = pow(abs(up), vec3(4.0));
	share /= share.x + share.y + share.z;
	vec3 p = local / 4.0;
	vec3 look = texture(surfaces, vec3(p.zy, ROCK)).rgb * share.x + texture(surfaces, vec3(p.xz, ROCK)).rgb * share.y + texture(surfaces, vec3(p.xy, ROCK)).rgb * share.z;
	vec3 q = local.zxy / 17.0;
	vec3 look_far = texture(surfaces, vec3(q.xz, ROCK)).rgb * share.x + texture(surfaces, vec3(q.xy, ROCK)).rgb * share.y + texture(surfaces, vec3(q.yz, ROCK)).rgb * share.z;
	vec3 bx = texture(bumps, vec3(p.zy, ROCK)).rgb;
	vec3 by = texture(bumps, vec3(p.xz, ROCK)).rgb;
	vec3 bz = texture(bumps, vec3(p.xy, ROCK)).rgb;
	float layers = texture(surfaces, vec3((local.x + local.y * 0.4) / 60.0, local.y / 5.2 + broad * 0.5, PLAIN)).g;
	vec3 color = rock * mix(look, look_far, 0.35 + far * 0.4) * 2.0 * clamp(1.0 + (layers - 0.5) * 1.9 + vary * 0.16, 0.5, 1.5);
	vec3 bend = vec3(0.0, bx.y - 0.5, bx.x - 0.5) * share.x + vec3(by.x - 0.5, 0.0, by.y - 0.5) * share.y + vec3(bz.x - 0.5, bz.y - 0.5, 0.0) * share.z;
	float rough = bx.z * share.x + by.z * share.y + bz.z * share.z;
	vec3 normal = up + bend * 2.2;

	vec3 at = lined_up(local);
	vec3 facing = lined_up(up);
	float cut = COLOR.g * smoothstep(0.86, 0.6, abs(up.y));
	if (cut > 0.01) { // blocks of stone, in level rows
		bool side = abs(facing.x) > abs(facing.z);
		vec2 uv = vec2(side ? at.z : at.x, -at.y) / 2.4;
		vec3 wall = texture(surfaces, vec3(uv, MASONRY)).rgb;
		vec3 bump = texture(bumps, vec3(uv, MASONRY)).rgb;
		float worn = smoothstep(0.75, 0.25, broad + (wall.g - 0.5) * 0.5) * 0.55; // here and there you can see the rock behind
		cut *= 1.0 - worn * 0.6;
		color = mix(color, stone * wall * 2.0 * (1.0 + vary * 0.13), cut);
		vec3 tilt = side ? vec3(0.0, 0.5 - bump.y, bump.x - 0.5) : vec3(bump.x - 0.5, 0.5 - bump.y, 0.0);
		normal = mix(normal, up + turned_back(tilt) * 1.9, cut);
		rough = mix(rough, bump.z, cut);
	}
	float level = smoothstep(0.7, 0.86, up.y + vary * 0.06);
	if (level > 0.01) { // the floor, worn smooth down the middle and gritty at the sides
		vec2 uv = at.xz / ground_size;
		vec3 dirt = texture(surfaces, vec3(uv, ground_look)).rgb;
		vec3 bump = texture(bumps, vec3(uv, ground_look)).rgb;
		level *= 1.0 - 0.75 * smoothstep(0.62, 0.86, 1.0 - COLOR.a + vary * 0.2);
		color = mix(color, ground * dirt * 2.0 * (1.0 + vary * 0.2), level);
		normal = mix(normal, up + turned_back(vec3(bump.x - 0.5, 0.0, bump.y - 0.5)) * 1.7, level);
		rough = mix(rough, bump.z, level);
	}
	if (crust > 0.0) { // it grows in round lumps, each a colour of its own, with a pale edge
		vec3 k = local / 1.1;
		float knobs = texture(ripples, k.zy).b * share.x + texture(ripples, k.xz).b * share.y + texture(ripples, k.xy).b * share.z;
		vec3 s = local / 1.55;
		vec3 first = floor(s - 0.5);
		float best = 0.0;
		float rim = 0.0;
		vec3 tint = vec3(0.0);
		vec3 lean = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			vec3 cell = first + vec3(float(i & 1), float((i >> 1) & 1), float((i >> 2) & 1));
			float luck = chance(cell);
			if (luck > 0.06 + 0.8 * COLOR.b) {
				continue;
			}
			vec3 to = s - cell - 0.3 - 0.4 * vec3(chance(cell + 7.1), chance(cell + 3.7), chance(cell + 5.3));
			float size = 0.3 + 0.28 * fract(luck * 37.0); // any bigger and they'd get cut off
			float d = length(to) / size + (knobs - 0.35) * 0.22 + (fine - 0.5) * 0.9;
			float got = smoothstep(1.0, 0.94, d);
			if (got > best) {
				best = got;
				rim = smoothstep(0.72, 0.95, d);
				tint = CRUSTS[int(luck * 173.0) % 6];
				lean = to / size;
			}
		}
		best *= crust * (1.0 - level * 0.92) * (1.0 - cut * 0.45);
		tint = mix(tint, vec3(0.90, 0.85, 0.76), rim * 0.6);
		color = mix(color, tint * (1.0 - 0.5 * knobs + vary * 0.12), best * 0.9);
		normal += lean * best * 0.8;
		rough = mix(rough, 0.85, best);
	}
	vec3 paint = real(color);
	normal = normalize(normal);

	// Water runs down some of the walls.
	float damp = smoothstep(0.56, 0.72, texture(surfaces, vec3(local.xz / 13.0 + 0.3, PLAIN)).g) * (1.0 - veins);
	paint *= 1.0 - 0.4 * damp;
	rough = mix(rough, rough * 0.5, damp);

	// Lava lights things up from below, and in the deepest parts there's fire in the rock itself.
	float pulse = 0.9 + 0.1 * sin(TIME * 0.9 + local.x * 0.23 + local.z * 0.31);
	vec3 lit = paint * heat_tint * COLOR.r * pulse * (0.3 + 0.7 * smoothstep(1.0, -0.4, normal.y));
	if (veins * COLOR.b > 0.0) { // cracks, along the lines of the lace
		vec3 r = local / 11.0 + broad * 0.12;
		float lace = texture(ripples, r.zy).b * share.x + texture(ripples, r.xz).b * share.y + texture(ripples, r.xy).b * share.z;
		float embers = smoothstep(0.5, 0.98, lace - rough * 0.12) * COLOR.b * veins * (0.75 + 0.25 * sin(TIME * 1.1 + broad * 40.0)) * (1.0 - level * 0.6);
		lit += vec3(2.4, 0.42, 0.03) * embers + vec3(1.6, 0.8, 0.12) * pow(embers, 5.0);
	}

	if (caustics > 0.0) {
		float glitter = wobbling_light(local.xz + local.y * vec2(0.35, 0.2));
		lit += paint * vec3(0.85, 1.5, 1.35) * glitter * caustics * (0.25 + 0.75 * smoothstep(-0.1, 0.9, normal.y)) * COLOR.a * (1.0 - far * 0.6);
	}
	if (specks > 0.0) {
		vec3 cell = floor(local * 1.9);
		float luck = chance(cell);
		vec3 middle = 0.3 + 0.4 * vec3(chance(cell + 7.1), chance(cell + 3.7), chance(cell + 5.3));
		float away_from = length(fract(local * 1.9) - middle) / (0.05 + 0.09 * luck);
		float spark = (smoothstep(1.0, 0.5, away_from) + 0.16 * smoothstep(3.4, 0.0, away_from)) * step(0.62, luck) * smoothstep(0.25, 0.7, COLOR.b);
		lit += mix(vec3(0.10, 1.5, 1.35), vec3(0.45, 0.5, 2.1), step(0.86, luck)) * spark * specks * (0.55 + 0.45 * sin(TIME * (0.5 + luck) + luck * 60.0));
	}

	NORMAL = normalize(turn * normal);
	vec3 up_there = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	_paint = paint;
	_finish = vec4(rough, 0.0, 0.0, COLOR.a);
	_shade = shade(paint, up_there, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, rough, 0.0, COLOR.a) + lit;
	SHOW;
}
