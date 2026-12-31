shader_type spatial;
render_mode unshaded, skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Soft puffs that always face you, for smoke, dust and spray. The colour comes from the
// particles.

#include "film.gdshaderinc"

uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;
uniform float frayed = 0.75; // 0 is a perfect round puff
uniform vec3 fire = vec3(0.0); // light from something burning underneath
uniform float fire_height = 0.0;

varying vec2 luck; // makes every puff different
varying float turn;
varying float near;
varying float lit_from_below;

void vertex() {
	vec3 middle = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	turn = INSTANCE_CUSTOM.x + TIME * 0.12;
	luck = fract(vec2(INSTANCE_CUSTOM.x * 1.73, INSTANCE_CUSTOM.x * 3.11 + 0.5));
	near = smoothstep(0.2, 1.6, -middle.z);
	lit_from_below = exp(-max(MODEL_MATRIX[3].y - fire_height, 0.0) / 15.0);
	VERTEX = middle + vec3(VERTEX.xy, 0.0) * length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec2 flat_spot = vec2(UV.x, 1.0 - UV.y) * 2.0 - 1.0;
	vec2 spun = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * flat_spot;
	vec3 map = texture(cloud_map, spun * 0.17 + luck).rgb;
	float lumps = (map.r - 0.5) * 1.1 + (map.g - 0.5) * 0.5;
	float round_part = 1.0 - length(flat_spot);
	float thick = smoothstep(0.0, 0.62, round_part + lumps * frayed * smoothstep(0.0, 0.25, round_part));
	// Lit like a ball, with its lumps catching the light.
	float up = clamp(flat_spot.y * 0.75 + lumps * 0.9, -1.0, 1.0);
	vec3 light = mix(ground_light, sky_light, up * 0.5 + 0.5) + sun_light * (0.38 + 0.34 * up);
	light += fire * lit_from_below * (0.7 - 0.45 * up);
	vec3 shown = film(real(COLOR.rgb) * light);
	ALBEDO = mix(shown, haze.rgb, hazy(length(VERTEX)));
	ALPHA = thick * COLOR.a * near;
}
