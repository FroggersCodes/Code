shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
// Bends a straight tube along a line of points. In the mesh, y goes from 0 at the root to 1 at the tip, and x and z are
// a circle round it. The suckers are only painted on, along the side that faces the floor when it comes down.

#include "res://models/daylight.gdshaderinc"

const int COUNT = 12;
uniform vec3 spine[COUNT];
uniform vec3 across = vec3(1.0, 0.0, 0.0); // sideways to the way it bends
uniform float thick = 0.55;
uniform float flinch = 0.0;
uniform vec3 skin : source_color = vec3(0.42, 0.1, 0.13);

varying float along;
varying float around;

void vertex() {
	along = clamp(VERTEX.y, 0.0, 1.0);
	float at = along * float(COUNT - 1);
	int i = int(min(floor(at), float(COUNT - 2)));
	float f = at - float(i);
	vec3 a = spine[max(i - 1, 0)];
	vec3 b = spine[i];
	vec3 c = spine[i + 1];
	vec3 d = spine[min(i + 2, COUNT - 1)];
	vec3 middle = 0.5 * (2.0 * b + (c - a) * f + (2.0 * a - 5.0 * b + 4.0 * c - d) * f * f + (3.0 * b - a - 3.0 * c + d) * f * f * f);
	vec3 up = normalize(c - a + (b + d - a - c) * f + vec3(0.0, 0.0001, 0.0));
	vec3 side = normalize(across - up * dot(across, up));
	vec3 face = cross(side, up);
	float wide = thick * (1.0 - 0.93 * pow(along, 0.85)) * (1.0 + 0.12 * flinch * sin(along * 40.0 + TIME * 50.0));
	vec3 out_there = side * VERTEX.x + face * VERTEX.z;
	around = atan(VERTEX.x, VERTEX.z);
	VERTEX = middle + out_there * wide;
	NORMAL = normalize(out_there + up * 0.1);
}

void fragment() {
	float blotch = sin(along * 46.0 + sin(around * 3.0) * 1.4) * sin(around * 4.0 + along * 21.0);
	vec3 color = mix(real(skin), real(skin) * 0.42, smoothstep(0.1, 0.6, blotch));
	// Two rows of suckers.
	float under = smoothstep(1.25, 0.95, abs(around));
	color = mix(color, real(vec3(0.72, 0.5, 0.47)), under);
	vec2 cell = vec2((abs(around) - 0.48) * 2.3, (fract(along * 24.0) - 0.5) * 1.9);
	float ring = length(cell);
	color = mix(color, real(vec3(0.93, 0.8, 0.72)), smoothstep(0.86, 0.72, ring) * under);
	color = mix(color, real(vec3(0.33, 0.13, 0.15)), smoothstep(0.42, 0.3, ring) * under);
	float spots = smoothstep(0.93, 0.98, sin(along * 74.0) * sin(around * 5.0 + 0.7)) * (1.0 - under);
	_paint = color;
	_finish = vec4(0.3, 0.5, 0.3, 1.0);
	_shade = shade(_paint, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, 0.3, 0.5, 1.0) + real(vec3(0.3, 1.0, 0.85)) * spots * 0.9 + real(vec3(1.0, 0.45, 0.4)) * flinch * 0.35;
	SHOW;
}
