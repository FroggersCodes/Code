shader_type canvas_item;
render_mode blend_disabled, unshaded;
// Patterns for the sky and the sea.

#include "patterns.gdshaderinc"

uniform int picture = 0; // 0 is clouds, 1 is ripples and foam
uniform float pixels = 1024.0;

// Rounded lumps pressed together, with smaller lumps on them.
float puffs(vec2 uv, int cells, int seed) {
	float sum = 0.0;
	float size = 0.6;
	for (int i = 0; i < 3; i++) {
		sum += size * (1.0 - min(pebbles(uv, ivec2(cells), 1.0, seed + i * 41).w, 1.0));
		cells *= 2;
		size *= 0.5;
	}
	return sum;
}

// Red: how thick clouds are. Green: the frayed edges. Blue: thin streaks high up.
vec3 clouds(vec2 uv) {
	vec2 warp = 0.05 * vec2(cloudy(uv, ivec2(4), 4, 71) - 0.5, cloudy(uv, ivec2(4), 4, 72) - 0.5);
	float broad = cloudy(uv + warp, ivec2(3), 6, 5);
	float lumps = puffs(uv + warp, 6, 21);
	float body = clamp((broad - 0.5) * 1.25 + (lumps - 0.56) * 0.75 + 0.5, 0.0, 1.0);
	float frayed = puffs(uv + warp * 0.5, 24, 51) * 0.7 + cloudy(uv, ivec2(24), 4, 81) * 0.4;
	vec2 stretched = uv + 0.12 * vec2(cloudy(uv, ivec2(3), 3, 91) - 0.5, cloudy(uv, ivec2(3), 3, 92) - 0.5);
	float streaks = cloudy(stretched, ivec2(4, 26), 5, 93) * cloudy(uv, ivec2(3), 4, 97) * 2.0;
	return vec3(body, clamp(frayed, 0.0, 1.0), clamp(streaks, 0.0, 1.0));
}

// Little waves with sharp tops. Each layer is turned a different way, which hides the grid
// they're made on. Whole numbers in the turns keep the picture repeating.
float ripple(vec2 uv) {
	vec2 p = uv + 0.02 * vec2(cloudy(uv, ivec2(5), 3, 3) - 0.5, cloudy(uv, ivec2(5), 3, 4) - 0.5);
	float sum = 0.0;
	sum += 0.40 * (1.0 - abs(bumps(mat2(vec2(3, -1), vec2(1, 3)) * p, ivec2(2), 11) * 2.0 - 1.0));
	sum += 0.30 * (1.0 - abs(bumps(mat2(vec2(2, 3), vec2(-3, 2)) * p, ivec2(3), 13) * 2.0 - 1.0));
	sum += 0.17 * (1.0 - abs(bumps(mat2(vec2(5, -2), vec2(2, 5)) * p, ivec2(4), 17) * 2.0 - 1.0));
	sum += 0.09 * bumps(mat2(vec2(4, 7), vec2(-7, 4)) * p, ivec2(5), 19);
	sum += 0.05 * bumps(mat2(vec2(11, -6), vec2(6, 11)) * p, ivec2(6), 23);
	return sum;
}

// A lace of bubbles that thins out in places.
float foam(vec2 uv) {
	vec2 p = uv + 0.035 * vec2(cloudy(uv, ivec2(9), 4, 13) - 0.5, cloudy(uv, ivec2(9), 4, 14) - 0.5);
	float big = 1.0 - smoothstep(0.0, 0.17, pebbles(p, ivec2(9), 1.0, 31).x);
	float small = 1.0 - smoothstep(0.0, 0.24, pebbles(p, ivec2(23), 1.0, 33).x);
	float thick = cloudy(uv, ivec2(7), 5, 37);
	return clamp(max(big * 0.85, small * 0.62) * smoothstep(0.2, 0.65, thick) + smoothstep(0.45, 0.8, thick) * 0.55, 0.0, 1.0);
}

void fragment() {
	if (picture == 0) {
		COLOR = vec4(clouds(UV), 1.0);
	} else {
		float pixel = 1.0 / pixels;
		vec2 slope = vec2(ripple(UV + vec2(pixel, 0.0)) - ripple(UV - vec2(pixel, 0.0)),
				ripple(UV + vec2(0.0, pixel)) - ripple(UV - vec2(0.0, pixel)));
		COLOR = vec4(clamp(0.5 - slope * pixels / 26.0, 0.0, 1.0), foam(UV), 1.0);
	}
}
