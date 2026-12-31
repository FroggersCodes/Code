shader_type spatial;
render_mode unshaded, skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A flame that turns to face you but always stands upright.

#include "film.gdshaderinc"

uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(1.0, 0.55, 0.16);
instance uniform float luck = 0.0;

void vertex() {
	vec3 foot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 to_eye = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz - foot;
	vec3 side = normalize(vec3(to_eye.z, 0.0, -to_eye.x) + vec3(0.0001, 0.0, 0.0));
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) + vec3(wind.x, 0.0, wind.y) * 0.12 * VERTEX.y);
	vec3 spot = foot + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + up * VERTEX.y * length(MODEL_MATRIX[1].xyz);
	VERTEX = (VIEW_MATRIX * vec4(spot + normalize(to_eye) * 0.12 * length(MODEL_MATRIX[1].xyz), 1.0)).xyz;
}

void fragment() {
	vec2 spot = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float time = TIME * 0.62 + luck * 7.0;
	// Two layers of noise climb at different speeds and tear the edges into tongues.
	float tear = texture(cloud_map, vec2(spot.x * 0.16 + luck, spot.y * 0.2 + time * 0.55)).r * 0.65
			+ texture(cloud_map, vec2(spot.x * 0.3 - luck, spot.y * 0.24 + time * 0.95)).g * 0.45;
	float high = spot.y;
	float side = spot.x + (tear - 0.55) * 1.25 * high;
	float wide = 0.78 * pow(max(1.0 - high, 0.0), 0.72) * smoothstep(-0.14, 0.2, high) + 0.02;
	float body = 1.0 - abs(side) / wide;
	body += (tear - 0.62) * 1.7 * high;
	float seen = smoothstep(0.0, 0.32, body) * smoothstep(1.0, 0.72, high) * smoothstep(0.0, 0.05, high);
	float hot = clamp(body * 1.25 - high * 0.62, 0.0, 1.0);
	vec3 deep = real(color) * vec3(1.0, 0.32, 0.25);
	vec3 light = mix(deep * 2.6, real(color) * 4.8, smoothstep(0.05, 0.55, hot));
	light = mix(light, mix(real(color), vec3(1.0), 0.45) * 7.0, smoothstep(0.5, 1.0, hot));
	ALBEDO = film(light);
	ALPHA = seen * 0.94;
}
