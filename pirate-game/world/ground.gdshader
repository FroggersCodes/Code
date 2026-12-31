shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
// The land. island.gd decides what goes where and stores it in each corner's colour: red is
// trodden path, green is grass, blue is bare rock, and alpha is shade under trees.

#include "res://models/daylight.gdshaderinc"

uniform sampler2DArray surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray bumps : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sand = vec3(0.8, 0.7, 0.5);
uniform vec3 grass = vec3(0.4, 0.6, 0.3);
uniform vec3 rock = vec3(0.5, 0.5, 0.45);
uniform vec3 path = vec3(0.6, 0.5, 0.35);
uniform float path_look = 20.0; // which picture paths use: dirt or cobbles

const float PLAIN = 0.0;
const float ROCK = 4.0;
const float SAND = 18.0;
const float TURF = 19.0;

varying vec3 world;
varying vec3 out_way;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

// Light bent by the waves into a moving net on the seabed.
float caustics(vec2 p) {
	vec2 i = p;
	float bright = 1.0;
	for (int n = 0; n < 3; n++) {
		float t = TIME * (0.7 - 0.2 * float(n));
		i = p + vec2(cos(t - i.x) + sin(t + i.y), sin(t - i.y) + cos(t + i.x));
		bright += 1.0 / length(vec2(p.x / (sin(i.x + t) * 90.0), p.y / (cos(i.y + t) * 90.0)));
	}
	return pow(clamp(1.35 - bright * 0.028, 0.0, 1.0), 5.0);
}

void fragment() {
	vec2 p = world.xz;
	vec3 up = normalize(out_way);
	float away = length(VERTEX);
	float broad = texture(surfaces, vec3(p / 41.0, PLAIN)).g; // big soft patches
	float fine = texture(surfaces, vec3(p / 9.0, PLAIN)).g;
	float vary = (broad - 0.5) * 2.6 + (fine - 0.5) * 1.2;

	// How much there is of each. The rougher the picture, the more ragged the edges.
	vec3 turf_look = texture(surfaces, vec3(p / 2.2, TURF)).rgb;
	vec3 sand_look = texture(surfaces, vec3(p / 3.0, SAND)).rgb;
	vec3 dirt_look = texture(surfaces, vec3(p / 2.6, path_look)).rgb;
	float steep = 1.0 - smoothstep(0.66, 0.84, up.y + vary * 0.12);
	float rocky = clamp(max(COLOR.b, steep) + vary * 0.25, 0.0, 1.0);
	float grassy = COLOR.g + vary * 0.3 + (turf_look.g - 0.45) * 0.9;
	float trodden = COLOR.r + vary * 0.25 + (dirt_look.g - 0.5) * 0.7;
	grassy = smoothstep(0.42, 0.6, grassy);
	trodden = smoothstep(0.4, 0.62, trodden);
	rocky = smoothstep(0.4, 0.62, rocky);

	// Far away, a second, bigger copy hides the fact that the pictures repeat.
	float far = smoothstep(12.0, 70.0, away);
	vec3 turf_far = texture(surfaces, vec3(p.yx / 13.0, TURF)).rgb;
	vec3 turf = grass * mix(turf_look, turf_far * 0.6 + 0.2, far * 0.7) * 2.0;
	turf *= mix(vec3(1.0), vec3(1.16, 1.06, 0.78), clamp(vary * 0.55 + 0.2, 0.0, 1.0)); // dry patches
	turf *= mix(vec3(1.0), vec3(0.78, 0.86, 0.84), clamp(-vary * 0.6, 0.0, 1.0)); // lush ones
	vec3 beach = sand * mix(sand_look, vec3(0.5), far * 0.6) * 2.0 * (1.0 + vary * 0.05);
	vec3 color = mix(beach, path * mix(dirt_look, vec3(0.5), far * 0.5) * 2.0, trodden);
	color = mix(color, turf, grassy * (1.0 - trodden));

	vec2 tilt = mix(texture(bumps, vec3(p / 3.0, SAND)).xy, texture(bumps, vec3(p / 2.6, path_look)).xy, trodden);
	tilt = mix(tilt, texture(bumps, vec3(p / 2.2, TURF)).xy, grassy * (1.0 - trodden)) - 0.5;
	vec3 normal = up + vec3(tilt.x, 0.0, tilt.y) * 1.7 * (1.0 - far * 0.6);
	if (rocky > 0.01) { // cliffs, seen from three sides so nothing stretches
		vec3 share = pow(abs(up), vec3(4.0));
		share /= share.x + share.y + share.z;
		vec3 q = world / 5.0;
		vec3 stone = texture(surfaces, vec3(q.zy, ROCK)).rgb * share.x + texture(surfaces, vec3(q.xz, ROCK)).rgb * share.y + texture(surfaces, vec3(q.xy, ROCK)).rgb * share.z;
		vec3 big = world.zxy / 23.0; // the same trick for cliffs that are far away
		vec3 stone_far = texture(surfaces, vec3(big.xz, ROCK)).rgb * share.x + texture(surfaces, vec3(big.xy, ROCK)).rgb * share.y + texture(surfaces, vec3(big.yz, ROCK)).rgb * share.z;
		vec2 bx = texture(bumps, vec3(q.zy, ROCK)).xy - 0.5;
		vec2 by = texture(bumps, vec3(q.xz, ROCK)).xy - 0.5;
		vec2 bz = texture(bumps, vec3(q.xy, ROCK)).xy - 0.5;
		vec3 bend = vec3(0.0, bx.y, bx.x) * share.x + vec3(by.x, 0.0, by.y) * share.y + vec3(bz, 0.0) * share.z;
		float layers = texture(surfaces, vec3((p.x + p.y) / 80.0, world.y / 6.5 + broad * 0.4, PLAIN)).g;
		stone = mix(stone, stone_far, 0.3 + far * 0.55);
		float huge = texture(surfaces, vec3(p / 137.0 + world.y / 90.0, PLAIN)).g; // a mountain isn't one shade of grey
		color = mix(color, rock * stone * 2.0 * clamp(1.0 + (layers - 0.5) * 2.4 + vary * 0.12 + (huge - 0.5) * 3.4 * far, 0.5, 1.45), rocky);
		normal = mix(normal, up + bend * 2.0, rocky);
	}
	normal = normalize(normal);
	vec3 paint = real(color);

	// Wet sand by the waves, and the seabed under them.
	float damp = 1.0 - smoothstep(0.12, 0.6, world.y + vary * 0.12);
	damp = max(damp, wet * (0.45 + 0.4 * rocky));
	paint *= 1.0 - 0.5 * damp;
	if (world.y < 0.1) {
		float deep = clamp(-world.y / 7.0, 0.0, 1.0);
		float weed = smoothstep(0.1, 0.4, vary) * smoothstep(-0.7, -2.4, world.y);
		paint = mix(paint, real(vec3(0.16, 0.27, 0.19)) * (0.7 + turf_look.g), weed * 0.8);
		paint *= 1.0 + (1.0 - night) * 2.2 * (1.0 - deep) * smoothstep(0.1, -0.5, world.y) * caustics(p * 1.1 + 40.0);
	}
	float rough = mix(0.95, 0.5, damp * (1.0 - grassy));

	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	_paint = paint;
	_finish = vec4(rough, 0.0, 0.0, COLOR.a);
	_shade = shade(paint, normal, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, rough, 0.0, COLOR.a);
	SHOW;
}
