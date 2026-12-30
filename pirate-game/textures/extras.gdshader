shader_type canvas_item;
render_mode blend_disabled, unshaded;
// Patterns for the sky and the sea, and the emblems pirates fly.

#include "patterns.gdshaderinc"

uniform int picture = 0; // 0 is clouds, 1 is ripples and foam, 2 is emblems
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

// --- Emblems --------------------------------------------------------------------------
// Instead of black and white, these store how far each spot is from the edge of the drawing.
// That keeps the edges sharp however close you get. Below 0 is inside the drawing.

float dot_at(vec2 p, vec2 middle, float radius) {
	return length(p - middle) - radius;
}

float egg(vec2 p, vec2 middle, vec2 size) {
	vec2 q = (p - middle) / size;
	float near = length(q);
	return near * (near - 1.0) / max(length(q / size), 0.0001);
}

float block(vec2 p, vec2 middle, vec2 half_size, float rounded) {
	vec2 q = abs(p - middle) - half_size + rounded;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rounded;
}

float line(vec2 p, vec2 from, vec2 to, float from_thick, float to_thick) {
	vec2 way = to - from;
	float t = clamp(dot(p - from, way) / dot(way, way), 0.0, 1.0);
	return length(p - from - way * t) - mix(from_thick, to_thick, t);
}

// A bent line through three points.
float bent(vec2 p, vec2 from, vec2 middle, vec2 to, float thick) {
	float gap = 9.0;
	vec2 last = from;
	for (int i = 1; i <= 8; i++) {
		float t = float(i) / 8.0;
		vec2 next = mix(mix(from, middle, t), mix(middle, to, t), t);
		gap = min(gap, line(p, last, next, thick, thick));
		last = next;
	}
	return gap;
}

float melt(float a, float b, float soft) {
	float h = clamp(0.5 + 0.5 * (b - a) / soft, 0.0, 1.0);
	return mix(b, a, h) - soft * h * (1.0 - h);
}

float bone(vec2 p, vec2 from, vec2 to, float thick) {
	vec2 way = normalize(to - from);
	vec2 side = vec2(-way.y, way.x) * thick * 1.15;
	float gap = line(p, from, to, thick, thick);
	for (int i = 0; i < 2; i++) {
		vec2 knob = i == 0 ? from : to;
		gap = melt(gap, dot_at(p, knob + side, thick * 1.45), thick * 0.7);
		gap = melt(gap, dot_at(p, knob - side, thick * 1.45), thick * 0.7);
	}
	return gap;
}

// A sword about 1.75 long, held at the middle. It points up and curves to the left.
float cutlass(vec2 p) {
	float blade = max(length(p - vec2(-1.55, 0.12)) - 1.68, 2.112 - length(p - vec2(-2.142, 0.12)));
	blade = max(blade, 0.02 - p.y);
	float hilt = min(line(p, vec2(-0.13, 0.02), vec2(0.21, 0.02), 0.04, 0.04), line(p, vec2(0.03, 0.02), vec2(0.0, -0.3), 0.036, 0.05));
	hilt = min(hilt, bent(p, vec2(0.19, 0.02), vec2(0.29, -0.28), vec2(0.0, -0.34), 0.024));
	return min(blade, hilt);
}

// A skull from the front, about 1.5 across. Up is positive here.
float skull(vec2 p) {
	vec2 q = vec2(abs(p.x), p.y);
	float whole = egg(q, vec2(0.0, 0.2), vec2(0.62, 0.56));
	whole = melt(whole, egg(q, vec2(0.33, -0.12), vec2(0.23, 0.17)), 0.12); // cheeks
	whole = melt(whole, block(q, vec2(0.0, -0.36), vec2(0.27, 0.24), 0.1), 0.1); // upper jaw
	float eyes = egg(mat2(vec2(0.97, -0.22), vec2(0.22, 0.97)) * (q - vec2(0.265, 0.06)), vec2(0.0), vec2(0.185, 0.165));
	float nose = max(line(q, vec2(0.0, -0.09), vec2(0.075, -0.2), 0.03, 0.055), -line(q, vec2(0.0, -0.18), vec2(0.0, -0.4), 0.018, 0.018));
	float teeth = 9.0;
	for (int i = 0; i < 3; i++) {
		teeth = min(teeth, line(q, vec2(float(i) * 0.095, -0.44), vec2(float(i) * 0.1, -0.64), 0.011, 0.02));
	}
	float jaw = block(q, vec2(0.0, -0.72), vec2(0.215 - 0.12 * max(-0.7 - q.y, 0.0), 0.105), 0.07);
	float jaw_teeth = 9.0;
	for (int i = 0; i < 3; i++) {
		jaw_teeth = min(jaw_teeth, line(q, vec2(0.045 + float(i) * 0.08, -0.6), vec2(0.045 + float(i) * 0.075, -0.7), 0.012, 0.006));
	}
	whole = max(max(whole, -min(eyes, nose)), -teeth);
	return min(whole, max(jaw, -jaw_teeth));
}

float skull_and_crossbones(vec2 p) {
	float bones = min(bone(p, vec2(-0.78, -0.72), vec2(0.78, 0.12), 0.062), bone(p, vec2(0.78, -0.72), vec2(-0.78, 0.12), 0.062));
	vec2 head = (p - vec2(0.0, 0.14)) / 0.84;
	float gap = skull(head) * 0.84;
	float outline = min(egg(vec2(abs(head.x), head.y), vec2(0.0, 0.2), vec2(0.62, 0.56)), block(head, vec2(0.0, -0.4), vec2(0.31, 0.44), 0.16)) * 0.84;
	return min(gap, max(bones, 0.055 - outline));
}

// A dancing skeleton with a cutlass in one hand and a drink in the other.
float skeleton(vec2 p) {
	p = p / 0.95 - vec2(0.02, -0.02);
	float gap = skull((p - vec2(0.0, 0.66)) / 0.29) * 0.29;
	vec2 q = vec2(abs(p.x), p.y);
	gap = min(gap, line(p, vec2(0.0, 0.42), vec2(0.0, -0.1), 0.03, 0.036)); // spine
	gap = min(gap, line(q, vec2(0.0, 0.395), vec2(0.21, 0.4), 0.024, 0.026)); // collar bones
	for (int i = 0; i < 4; i++) { // ribs
		float y = 0.32 - float(i) * 0.088;
		float wide = 0.215 - float(i * i) * 0.008;
		gap = min(gap, bent(q, vec2(0.0, y + 0.02), vec2(wide * 1.35, y + 0.025), vec2(wide * 0.62, y - 0.075), 0.0165));
	}
	gap = min(gap, max(egg(q, vec2(0.09, -0.13), vec2(0.13, 0.095)), -egg(q, vec2(0.085, -0.15), vec2(0.042, 0.035)))); // hips
	// The arm with the cutlass, held high.
	gap = min(gap, bone(p, vec2(0.23, 0.38), vec2(0.45, 0.2), 0.021));
	gap = min(gap, bone(p, vec2(0.47, 0.22), vec2(0.6, 0.46), 0.018));
	gap = min(gap, dot_at(p, vec2(0.62, 0.52), 0.042));
	gap = min(gap, cutlass(mat2(vec2(0.77, 0.64), vec2(-0.64, 0.77)) * (p - vec2(0.61, 0.56)) / 0.36) * 0.36);
	// The arm with the mug.
	gap = min(gap, bone(p, vec2(-0.23, 0.38), vec2(-0.42, 0.17), 0.021));
	gap = min(gap, bone(p, vec2(-0.45, 0.18), vec2(-0.56, 0.42), 0.018));
	gap = min(gap, dot_at(p, vec2(-0.57, 0.47), 0.042));
	gap = min(gap, block(p, vec2(-0.6, 0.6), vec2(0.075, 0.095), 0.02));
	gap = min(gap, abs(length((p - vec2(-0.7, 0.6)) / vec2(0.9, 1.0)) - 0.055) - 0.014);
	gap = min(gap, min(dot_at(p, vec2(-0.645, 0.705), 0.035), min(dot_at(p, vec2(-0.6, 0.72), 0.042), dot_at(p, vec2(-0.55, 0.705), 0.035))));
	// One leg to stand on, and one kicked up.
	gap = min(gap, bone(p, vec2(-0.11, -0.2), vec2(-0.17, -0.5), 0.024));
	gap = min(gap, bone(p, vec2(-0.17, -0.55), vec2(-0.1, -0.85), 0.021));
	gap = min(gap, line(p, vec2(-0.1, -0.9), vec2(-0.24, -0.92), 0.032, 0.022));
	gap = min(gap, bone(p, vec2(0.11, -0.2), vec2(0.37, -0.36), 0.024));
	gap = min(gap, bone(p, vec2(0.39, -0.4), vec2(0.28, -0.68), 0.021));
	return min(gap, line(p, vec2(0.28, -0.73), vec2(0.42, -0.77), 0.032, 0.022));
}

// Two crossed cutlasses, for the threat on a scroll.
float swords(vec2 p) {
	float gap = 9.0;
	for (int i = 0; i < 2; i++) {
		vec2 q = vec2(i == 0 ? p.x : -p.x, p.y);
		float sword = cutlass(mat2(vec2(0.68, 0.73), vec2(-0.73, 0.68)) * (q - vec2(-0.42, -0.5)) / 0.98) * 0.98;
		gap = i == 0 ? sword : min(gap, max(sword, 0.035 - gap));
	}
	return gap;
}

void fragment() {
	if (picture == 0) {
		COLOR = vec4(clouds(UV), 1.0);
	} else if (picture == 2) {
		vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
		COLOR = vec4(clamp(0.5 - vec3(skull_and_crossbones(p), skeleton(p), swords(p)) * 5.0, 0.0, 1.0), 1.0);
	} else {
		float pixel = 1.0 / pixels;
		vec2 slope = vec2(ripple(UV + vec2(pixel, 0.0)) - ripple(UV - vec2(pixel, 0.0)),
				ripple(UV + vec2(0.0, pixel)) - ripple(UV - vec2(0.0, pixel)));
		COLOR = vec4(clamp(0.5 - slope * pixels / 26.0, 0.0, 1.0), foam(UV), 1.0);
	}
}
