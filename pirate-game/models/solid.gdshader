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

void fragment() {
	vec3 normal = normalize(NORMAL);
	vec3 look;
	float rough;
	if (kind == ROCK) { // seen from three sides and blended, because rocks have no edges to follow
		vec3 n = normalize(local_normal);
		vec3 share = pow(abs(n), vec3(4.0));
		share /= share.x + share.y + share.z;
		vec3 p = local / 4.0;
		look = texture(surfaces, vec3(p.zy, 4.0)).rgb * share.x + texture(surfaces, vec3(p.xz, 4.0)).rgb * share.y
				+ texture(surfaces, vec3(p.xy, 4.0)).rgb * share.z;
		vec3 x = texture(bumps, vec3(p.zy, 4.0)).rgb;
		vec3 y = texture(bumps, vec3(p.xz, 4.0)).rgb;
		vec3 z = texture(bumps, vec3(p.xy, 4.0)).rgb;
		rough = x.z * share.x + y.z * share.y + z.z * share.z;
		vec3 tilt = vec3(0.0, x.y - 0.5, x.x - 0.5) * share.x + vec3(y.x - 0.5, 0.0, y.y - 0.5) * share.y + vec3(z.x - 0.5, z.y - 0.5, 0.0) * share.z;
		normal = normalize(turn * normalize(n + tilt * 2.0));
	} else {
		float picture = kind == PAINTED ? 2.0 : kind == FEATHERS ? 22.0 : kind == HORN ? 14.0 : kind < WINDOW ? float(kind) : 0.0; // 2 is planks, 22 is hair and 14 is skin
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
	float metal = kind == POLISHED ? 0.95 - 0.5 * how_colourful(paint) : kind == IRON ? 0.75 * (1.0 - smoothstep(0.55, 0.85, rough)) : 0.0;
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
