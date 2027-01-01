shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A jellyfish. You can see through it, and it's brightest at its edges. UV.y goes from 0 at the top of the bell
// to 1 at its rim, and past that are its arms.

#include "res://models/film.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.5, 0.95, 0.87);
uniform float luck = 0.0;
uniform float squash = 0.0; // somebody's standing on it

varying float down;

void vertex() {
	down = UV.y;
	float beat = TIME * 1.9 + luck * 6.3;
	float squeeze = 0.5 + 0.5 * sin(beat - min(down, 1.0) * 0.9);
	float rim = smoothstep(0.1, 1.0, down);
	VERTEX.xz *= mix(1.0, 0.8, squeeze * rim) * (1.0 + squash * 0.25);
	VERTEX.y += 0.1 * sin(beat - 1.1) * rim;
	VERTEX.y *= 1.0 - squash * 0.35;
	float trail = max(down - 1.0, 0.0);
	VERTEX.xz += vec2(sin(beat * 0.6 + VERTEX.y * 2.3 + UV.x * 9.0), cos(beat * 0.5 + VERTEX.y * 2.0 + UV.x * 7.0)) * 0.13 * trail;
}

void fragment() {
	vec3 normal = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	float edge = 1.0 - clamp(dot(normal, normalize(VIEW)), 0.0, 1.0);
	float arms = step(1.001, down);
	float lines = 0.5 + 0.5 * cos(UV.x * 6.28318 * 8.0);
	float heart = smoothstep(0.55, 0.15, abs(down - 0.38) * 3.0) * smoothstep(0.35, 0.9, 0.5 + 0.5 * cos(UV.x * 6.28318 * 4.0)); // four rings inside it
	float seen = mix(0.16 + 0.8 * edge * edge + 0.14 * lines * down + 0.5 * heart, 0.55, arms);
	float beat = 0.85 + 0.15 * sin(TIME * 1.9 + luck * 6.3);
	vec3 light = real(tint) * (0.5 + 1.9 * edge + 1.3 * heart) * beat * mix(1.0, 0.8, arms) * 1.7;
	float far = hazy(length(VERTEX));
	ALBEDO = mix(film(light), haze.rgb, far);
	ALPHA = clamp(seen, 0.0, 1.0) * (1.0 - far * 0.8);
}
