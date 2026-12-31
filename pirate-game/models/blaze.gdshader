shader_type spatial;
render_mode unshaded, skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Rolling fire that burns down to smoke, for explosions and jets of flame. A particle's red is how
// hot it still is, and its alpha is how thick it is.

#include "film.gdshaderinc"

uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;

varying vec2 luck; // makes every puff different
varying float turn;
varying float near;

void vertex() {
	vec3 middle = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	turn = INSTANCE_CUSTOM.x + TIME * 0.5;
	luck = fract(vec2(INSTANCE_CUSTOM.x * 1.73, INSTANCE_CUSTOM.x * 3.11 + 0.5));
	near = smoothstep(0.2, 1.6, -middle.z);
	VERTEX = middle + vec3(VERTEX.xy, 0.0) * length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec2 flat_spot = vec2(UV.x, 1.0 - UV.y) * 2.0 - 1.0;
	vec2 spun = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * flat_spot;
	vec3 map = texture(cloud_map, spun * 0.2 + luck).rgb;
	vec3 fine = texture(cloud_map, spun * 0.47 - luck + vec2(0.0, COLOR.r * 0.3)).rgb;
	float lumps = (map.r - 0.5) * 1.2 + (fine.g - 0.5) * 0.8;
	float round_part = 1.0 - length(flat_spot);
	float thick = smoothstep(0.0, 0.62, round_part + lumps * 1.25 * smoothstep(0.0, 0.3, round_part));
	// The outside cools first, and so do the lumps that stick out.
	float heat = COLOR.r * 1.25 - 0.12 - lumps * 0.85 - (1.0 - thick) * 0.3;
	vec3 glow = mix(real(vec3(0.75, 0.13, 0.03)), real(vec3(1.0, 0.5, 0.12)) * 2.4, smoothstep(0.12, 0.5, heat));
	glow = mix(glow, real(vec3(1.0, 0.8, 0.42)) * 3.8, smoothstep(0.55, 1.05, heat));
	float up = clamp(flat_spot.y * 0.75 + lumps * 0.9, -1.0, 1.0);
	vec3 soot = real(vec3(0.19, 0.17, 0.165)) * (mix(ground_light, sky_light, up * 0.5 + 0.5) + sun_light * (0.38 + 0.34 * up));
	vec3 shown = film(soot * (1.0 - smoothstep(0.1, 0.5, heat)) + glow * smoothstep(0.0, 0.22, heat));
	ALBEDO = mix(shown, haze.rgb, hazy(length(VERTEX)));
	ALPHA = thick * COLOR.a * near;
}
