shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, fog_disabled;
// Leaves, grass and anything else thin enough for the sun to shine through. Built with
// MeshMaker.leaf(): UV.x runs from the stalk to the tip and UV.y from one edge to the other.

#include "daylight.gdshaderinc"

varying float sway;

void vertex() {
	int extra = int(CUSTOM0.x + 0.5);
	sway = float((extra >> 5) & 255) / 255.0;
	vec3 where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float strength = length(wind);
	float gust = 0.4 + 0.5 * sin(TIME * 1.3 + where.x * 0.21 + where.z * 0.17) + 0.22 * sin(TIME * 2.9 + where.x * 0.7);
	vec3 push = vec3(wind.x, 0.0, wind.y) * gust;
	// Every leaf also flutters a little by itself.
	push += (0.25 + 0.3 * strength) * vec3(sin(TIME * 5.3 + where.y * 4.0 + where.z * 3.0), 0.6 * sin(TIME * 6.1 + where.x * 5.0), cos(TIME * 4.7 + where.x * 3.0)) * UV.x * 0.4;
	VERTEX += push * mat3(MODEL_MATRIX) * sway;
}

void fragment() {
	vec3 normal = normalize(FRONT_FACING ? NORMAL : -NORMAL); // light both sides alike
	float rib = 1.0 - smoothstep(0.0, 0.12 + fwidth(UV.y), abs(UV.y));
	vec3 paint = real(COLOR.rgb * (0.9 + 0.2 * UV.x + 0.12 * rib));
	vec3 up = (INV_VIEW_MATRIX * vec4(normal, 0.0)).xyz;
	NORMAL = normal;
	_paint = paint;
	_finish = vec4(0.82 - 0.35 * wet, 0.0, 1.0, COLOR.a);
	_shade = shade(paint, up, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, _finish.x, 0.0, COLOR.a);
	SHOW;
}
