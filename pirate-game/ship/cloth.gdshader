shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, fog_disabled;
// Sails and flags: how they move in the wind, what's painted on them, and where they're torn.
// UV runs from 0 to 1 across the cloth and down it. UV2 is the same in metres. CUSTOM0 holds
// the size of the cloth, a random number, and what it is: 0 is plain, 1 has the emblem on it
// and 2 is rolled up.
//
// Every ship has its own materials instead of using `instance uniform`, because Godot's
// Compatibility renderer only has room for about 256 things with those.

#include "res://models/daylight.gdshaderinc"

uniform sampler2DArray surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray bumps : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D emblems : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;
uniform bool is_flag = false;

uniform vec3 dye = vec3(1.0);
uniform vec3 ink = vec3(1.0); // the emblem's colour
uniform int emblem = 0; // 0 is a skull and crossbones, 1 is a skeleton, 2 is stripes
uniform float fill = 1.0; // how full of wind it is
uniform float tatters = 0.0; // 0 is new, 1 is rags
uniform float holes = 0.0; // how many cannonballs have been through each sail
uniform float ship_luck = 0.0; // makes each ship different

const float SAIL = 8.0;

varying flat vec2 size;
varying flat float luck;
varying flat float drawing; // 1 if the emblem goes on this one

void vertex() {
	size = CUSTOM0.xy;
	luck = CUSTOM0.z + ship_luck;
	drawing = CUSTOM0.w == 1.0 ? 1.0 : 0.0;
	vec3 where = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float time = TIME + luck * 40.0;
	if (is_flag) { // it hangs from the pole along -Z, and waves run down it
		float strength = clamp(length(wind) * 0.7 + 0.35, 0.0, 1.4);
		float phase = UV.x * 8.5 + UV.y * 1.3 - time * (4.5 + 2.5 * strength);
		float reach = size.x * 0.11 * UV.x;
		VERTEX.x += reach * sin(phase) + size.x * 0.03 * UV.x * sin(phase * 0.43 + 2.0);
		VERTEX.y -= size.x * 0.13 * UV.x * UV.x * (1.5 - strength);
		float slope = (reach * 8.5 * cos(phase) + size.x * 0.11 * sin(phase)) / size.x;
		NORMAL = normalize(vec3(1.0, 0.0, slope));
	} else if (CUSTOM0.w < 2.0) {
		VERTEX.z *= fill;
		NORMAL = normalize(vec3(NORMAL.xy * fill, NORMAL.z));
		float loose = (0.02 + 0.1 * tatters + 0.05 * (1.0 - abs(fill))) * UV.y;
		VERTEX.z += loose * (sin(time * 2.6 + UV.x * 7.0 + UV.y * 5.0) + 0.6 * sin(time * 4.3 - UV.x * 11.0 + UV.y * 8.0));
	}
}

float random(float seed) {
	return fract(sin(seed * 91.7 + luck * 47.3) * 4375.5);
}

void fragment() {
	// Tears run up and down the cloth and get worse towards the bottom.
	vec2 spot = UV2 + luck * 13.0;
	float worn = 1.0;
	if (tatters > 0.0) {
		float strips = texture(cloud_map, vec2(spot.x * 0.24, spot.y * 0.035)).r;
		float moth = texture(cloud_map, spot * 0.13).r;
		float frayed = texture(cloud_map, spot * 0.4).g - 0.5;
		float low = is_flag ? UV.x : UV.y;
		worn = min(strips - tatters * mix(0.1, 0.62, low * low), moth - tatters * mix(0.18, 0.34, low)) + frayed * 0.16;
		if (worn < 0.0) {
			discard;
		}
	}
	float burnt = 0.0;
	for (int i = 0; i < int(ceil(holes)); i++) {
		float n = float(i) + 1.0;
		vec2 middle = size * (0.12 + 0.76 * vec2(random(n), random(n + 20.0)));
		float wide = (0.2 + 0.22 * random(n + 40.0)) * clamp(holes - float(i), 0.0, 1.0);
		float away = length((UV2 - middle) * vec2(1.0, 0.8)) * (0.8 + 0.5 * texture(cloud_map, spot * 0.5).g);
		if (away < wide) {
			discard;
		}
		burnt = max(burnt, 1.0 - smoothstep(wide, wide + 0.16, away));
	}

	vec3 look = texture(surfaces, vec3(UV2 / 2.4, SAIL)).rgb;
	vec3 stains = textureLod(surfaces, vec3(UV2 / 2.4, SAIL), 5.0).rgb; // the same picture, blurred
	look += (0.5 - stains) * mix(0.75, 0.0, tatters);
	vec3 bump = texture(bumps, vec3(UV2 / 2.4, SAIL)).rgb;
	vec3 color = dye;
	if (drawing > 0.0) {
		float drawn = 0.0;
		if (emblem == 2) {
			drawn = smoothstep(-0.04, 0.04, sin(UV.y * TAU * 2.5));
		} else {
			float wide = min(size.x, size.y) * (is_flag ? 0.94 : 0.86);
			vec2 at = (UV2 - size * vec2(is_flag ? 0.47 : 0.5, is_flag ? 0.5 : 0.47)) / wide + 0.5;
			vec2 near = texture(emblems, at).rg;
			float edge = emblem == 0 ? near.r : near.g;
			float soft = clamp(fwidth(edge) * 0.7, 0.004, 0.3);
			drawn = smoothstep(0.5 - soft, 0.5 + soft, edge);
		}
		float faded = is_flag ? 1.0 : 0.72 + 0.5 * (texture(cloud_map, spot * 0.21).g - 0.3);
		color = mix(color, ink, drawn * clamp(faded, 0.0, 1.0));
	}
	// A hem along the edges, sewn down.
	vec2 rim = min(UV2, size - UV2);
	float hem = min(rim.x, rim.y);
	color *= 1.0 - 0.16 * smoothstep(0.1, 0.085, hem);
	color *= mix(vec3(1.0), vec3(0.3, 0.25, 0.22), burnt * 0.85);
	color *= mix(0.62, 1.0, smoothstep(0.0, 0.05, worn)); // frayed edges are dark with dirt

	vec3 normal = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec3 across = normalize(cross(normal, vec3(0.0, 1.0, 0.001)));
	normal = normalize(normal + (across * (bump.x - 0.5) + cross(across, normal) * (bump.y - 0.5)) * 0.7);
	vec3 paint = real(color * look * 2.0) * (1.0 - 0.25 * wet);
	NORMAL = normal;
	_paint = paint;
	_finish = vec4(0.92, 0.0, is_flag ? 0.6 : 0.85, 1.0);
	_shade = shade(paint, (INV_VIEW_MATRIX * vec4(normal, 0.0)).xyz, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, 0.92, 0.0, 1.0);
	SHOW;
}
