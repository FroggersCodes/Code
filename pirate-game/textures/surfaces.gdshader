shader_type canvas_item;
render_mode blend_disabled, unshaded;
// Draws what everything in the game is made of. make_textures.gd turns each one into a picture.
// The order matches the list in surface.gd. Grain, planks and rope all run from left to right.

#include "patterns.gdshaderinc"

uniform int surface = 0;
uniform bool bump = false; // draw the bumps instead of the colours
uniform float pixels = 1024.0;

// Long streaks with the odd knot. `cells.y` sets how fine the grain is.
Look wood(vec2 uv, ivec2 cells, int seed) {
	vec2 p = uv + vec2(0.0, (cloudy(uv, ivec2(2, 3), 3, seed) - 0.5) * 0.09);
	vec4 knot = pebbles(uv, ivec2(2, 3), 0.8, seed + 60);
	float is_knot = step(0.62, knot.y);
	float near_knot = is_knot * exp(-knot.w * knot.w * 26.0);
	p.y += near_knot * 0.045 * sin(knot.w * 60.0);
	float grain = cloudy(p, ivec2(2, cells.y), 5, seed + 3);
	float fibres = cloudy(p, ivec2(cells.x * 4, cells.y * 9), 2, seed + 11);
	float crack = smoothstep(0.66, 0.8, cloudy(p, ivec2(3, cells.y * 2), 2, seed + 23));
	float tone = 0.5 + (grain - 0.5) * 0.5 + (fibres - 0.5) * 0.3 - crack * 0.17 - near_knot * 0.22;
	vec3 hue = mix(vec3(0.95, 1.0, 1.04), vec3(1.05, 1.0, 0.92), cloudy(uv, ivec2(2, 6), 2, seed + 40));
	return Look(tone * hue, 0.75 + (grain - 0.5) * 0.4 + (fibres - 0.5) * 0.35 - crack * 0.5, 0.72 + 0.2 * crack - 0.12 * grain);
}

// Eight boards, each with its own grain, a joint and a few nails.
Look planks(vec2 uv) {
	const float ROWS = 8.0;
	float y = uv.y * ROWS;
	int row = int(floor(y));
	float across = fract(y);
	float x = fract(uv.x + rand(ivec2(row, 3), 5));
	float wobble = (bumps(uv, ivec2(9, 8), 77) - 0.5) * 0.05;
	float side = min(across, 1.0 - across) + wobble;
	float end = min(x, 1.0 - x);
	Look look = wood(vec2(x, uv.y), ivec2(3, 30), 100 + row * 13);
	float edge = min(smoothstep(0.02, 0.1, side), smoothstep(0.0006, 0.004, end));
	float tint = 0.8 + 0.4 * rand(ivec2(row, 9), 21);
	vec3 hue = mix(vec3(0.94, 1.0, 1.06), vec3(1.06, 1.0, 0.92), rand(ivec2(row, 5), 33));
	look.color *= tint * hue * mix(0.22, 1.0, edge);
	look.height = look.height * mix(0.0, 1.0, edge) + 0.12 * (1.0 - pow(abs(across * 2.0 - 1.0), 2.0));
	for (int i = 0; i < 2; i++) {
		vec2 nail = vec2(end - 0.014, (across - (0.27 + 0.46 * float(i))) / ROWS * 0.7);
		float head = 1.0 - smoothstep(0.0022, 0.0036, length(nail));
		look.color = mix(look.color, vec3(0.2, 0.18, 0.17), head * 0.85);
		look.height -= head * 0.25;
	}
	look.rough = mix(0.95, look.rough, edge);
	return look;
}

// Cut stones in rows, with mortar between them.
Look masonry(vec2 uv) {
	const float ROWS = 7.0;
	float y = uv.y * ROWS + (bumps(uv, ivec2(5, 7), 8) - 0.5) * 0.14;
	int row = int(floor(y)) % 7;
	float across = fract(y);
	float edge = 9.0;
	int stone = 0;
	float last = -1.0;
	const int WIDE = 4;
	for (int i = -1; i <= WIDE; i++) { // which two joints is this spot between?
		int id = (i + WIDE) % WIDE;
		float joint = (float(i) + 0.32 * rand(ivec2(id, row), 41) + 0.5 * float(row % 2)) / float(WIDE);
		if (joint <= uv.x + 0.0001 && joint > last) {
			last = joint;
			stone = id;
		}
		edge = min(edge, abs(uv.x - joint));
	}
	edge = min(edge * ROWS * 1.0, min(across, 1.0 - across));
	edge += (cloudy(uv, ivec2(14, 14), 3, 12) - 0.5) * 0.12;
	float solid = smoothstep(0.035, 0.12, edge);
	float grit = cloudy(uv, ivec2(12, 12), 5, 90);
	float pits = smoothstep(0.62, 0.75, cloudy(uv, ivec2(30, 30), 2, 95));
	float tint = 0.78 + 0.44 * rand(ivec2(stone, row), 55);
	vec3 hue = mix(vec3(1.05, 1.0, 0.93), vec3(0.95, 1.0, 1.05), rand(ivec2(stone, row), 58));
	vec3 face = vec3(0.5) * tint * hue * (0.72 + 0.56 * grit) * (1.0 - 0.25 * pits);
	vec3 mortar = vec3(0.4, 0.385, 0.36) * (0.8 + 0.4 * cloudy(uv, ivec2(40, 40), 2, 99));
	return Look(mix(mortar, face, solid), solid * (0.62 + 0.3 * grit + 0.14 * rand(ivec2(stone, row), 61)) - 0.12 * pits + 0.1, 0.9);
}

// Weathered rock. It's wrapped round things from three sides.
Look rock(vec2 uv) {
	vec2 p = uv + 0.09 * (vec2(cloudy(uv, ivec2(4, 4), 5, 3), cloudy(uv, ivec2(4, 4), 5, 4)) - 0.5);
	float lumps = cloudy(p, ivec2(3, 4), 7, 7);
	float layers = cloudy(p, ivec2(2, 11), 5, 14);
	float chips = ridges(p, ivec2(6, 7), 4, 41);
	float crack = 1.0 - smoothstep(0.0, 0.035, pebbles(p, ivec2(5, 4), 1.0, 5).x);
	crack *= smoothstep(0.42, 0.7, cloudy(uv, ivec2(6, 6), 3, 19));
	float grit = cloudy(uv, ivec2(70, 70), 2, 25);
	float height = 0.1 + lumps * 0.65 + layers * 0.35 + chips * 0.22 - crack * 0.3 + (grit - 0.5) * 0.12;
	float tone = 0.5 + (lumps - 0.5) * 0.75 + (layers - 0.5) * 0.5 + (chips - 0.6) * 0.3 - crack * 0.17 + (grit - 0.5) * 0.2;
	vec3 hue = mix(vec3(1.07, 1.0, 0.91), vec3(0.95, 1.0, 1.04), cloudy(uv, ivec2(3, 3), 4, 29));
	return Look(tone * hue, height, 0.9);
}

// Lime plaster, put on by hand and a bit stained.
Look plaster(vec2 uv) {
	float trowel = cloudy(uv, ivec2(5, 7), 5, 3);
	float fine = cloudy(uv, ivec2(50, 50), 3, 5);
	float stain = cloudy(uv, ivec2(7, 2), 4, 9);
	vec4 patch_edge = pebbles(uv + 0.04 * trowel, ivec2(2, 2), 1.0, 31);
	float crack = (1.0 - smoothstep(0.0, 0.008, patch_edge.x)) * smoothstep(0.5, 0.62, bumps(uv, ivec2(4, 4), 37));
	float tone = 0.5 + (trowel - 0.5) * 0.12 + (fine - 0.5) * 0.07 - max(stain - 0.52, 0.0) * 0.5 - crack * 0.16;
	vec3 hue = mix(vec3(1.0), vec3(1.03, 1.0, 0.94), smoothstep(0.45, 0.7, stain));
	return Look(tone * hue, 0.6 + (trowel - 0.5) * 0.9 + (fine - 0.5) * 0.16 - crack * 0.5, 0.92);
}

// Bundles of straw in overlapping rows. Down the roof is down the picture.
Look thatch(vec2 uv) {
	const float ROWS = 4.0;
	float ragged = (cloudy(uv, ivec2(40, 4), 3, 6) - 0.5) * 0.3 + (bumps(uv, ivec2(7, 4), 8) - 0.5) * 0.25;
	float y = uv.y * ROWS + ragged;
	float down = fract(y);
	int row = int(floor(y)) & 3;
	float lean = (bumps(uv, ivec2(9, 6), 21) - 0.5) * 0.05;
	vec2 p = vec2(uv.x + lean * down, uv.y);
	float straw = cloudy(p, ivec2(120, 5), 3, 30 + row * 5);
	float bundle = cloudy(p, ivec2(18, 3), 2, 50 + row * 5);
	float shadow = 1.0 - smoothstep(0.0, 0.22, down); // tucked under the row above
	float tone = 0.34 + straw * 0.42 + (bundle - 0.5) * 0.2 - shadow * 0.2;
	vec3 hue = mix(vec3(0.98, 1.0, 1.03), vec3(1.07, 1.0, 0.84), straw);
	return Look(tone * hue, 0.1 + down * 0.5 + straw * 0.4 + (bundle - 0.5) * 0.25, 0.95);
}

// Overlapping roof tiles with rounded ends.
Look tiles(vec2 uv) {
	const float ROWS = 8.0;
	const float COLUMNS = 8.0;
	float tone = 0.12;
	float height = 0.0;
	vec3 hue = vec3(1.0);
	for (int back = 1; back >= 0; back--) { // the row underneath, then the one on top
		float y = uv.y * ROWS + 0.18 + float(back) * 0.0;
		int row = int(floor(y)) - back;
		float down = fract(y) + float(back);
		int id_row = (row + 8) % 8;
		float x = uv.x * COLUMNS + 0.5 * float(id_row % 2);
		int column = int(floor(x)) % 8;
		float across = fract(x) * 2.0 - 1.0;
		float luck = rand(ivec2(column, id_row), 11);
		float reach = 1.18 + 0.05 * (luck - 0.5) - 0.2 * across * across * across * across - 0.06 * across * across;
		if (down < reach && abs(across) < 0.955) {
			float lip = smoothstep(0.0, 0.07, reach - down) * smoothstep(0.0, 0.06, 0.955 - abs(across));
			float grit = cloudy(uv, ivec2(24, 24), 4, 60 + int(luck * 50.0));
			tone = (0.36 + 0.24 * luck + (grit - 0.5) * 0.3) * mix(0.72, 1.0, lip) * mix(0.62, 1.0, smoothstep(0.1, 0.42, down));
			hue = mix(vec3(1.06, 0.98, 0.92), vec3(0.94, 1.0, 1.06), rand(ivec2(column, id_row), 17));
			height = 0.15 + down * 0.42 + 0.22 * lip + 0.1 * grit + 0.12 * (1.0 - across * across) + 0.08 * luck;
		}
	}
	return Look(tone * hue, height, 0.85);
}

// Heavy sailcloth: strips sewn together, a little creased and stained.
Look sail(vec2 uv) {
	float weave = 0.5 + 0.25 * (sin(uv.x * 6.2832 * 150.0) * 0.5 + sin(uv.y * 6.2832 * 150.0) * 0.5) * (0.4 + bumps(uv, ivec2(60, 60), 3));
	float strip = abs(fract(uv.x * 3.0) - 0.5) * 2.0; // 1 at a seam
	float seam = smoothstep(0.93, 0.945, strip);
	float ridge = smoothstep(0.915, 0.93, strip) * (1.0 - smoothstep(0.985, 1.0, strip));
	float stitch = smoothstep(0.945, 0.952, strip) * (1.0 - smoothstep(0.962, 0.97, strip)) * step(0.4, fract(uv.y * 64.0));
	float crease = cloudy(uv, ivec2(4, 9), 4, 15);
	float stain = cloudy(uv, ivec2(3, 3), 5, 19);
	float tint = 0.97 + 0.06 * rand(ivec2(int(floor(uv.x * 3.0 + 0.5)) % 3, 0), 25);
	float tone = (0.5 + (weave - 0.5) * 0.06 + (crease - 0.5) * 0.12 - max(stain - 0.55, 0.0) * 0.55) * tint - stitch * 0.13 - seam * 0.02;
	vec3 hue = mix(vec3(1.0), vec3(1.04, 1.0, 0.9), smoothstep(0.5, 0.75, stain));
	return Look(tone * hue, 0.5 + (weave - 0.5) * 0.12 + (crease - 0.5) * 0.7 + ridge * 0.25 - stitch * 0.2, 0.92);
}

// Clothes: a close weave with soft folds.
Look cloth(vec2 uv) {
	float weave = sin(uv.x * 6.2832 * 110.0) * sin(uv.y * 6.2832 * 110.0);
	float fold = cloudy(uv + 0.04 * cloudy(uv, ivec2(3, 3), 2, 2), ivec2(3, 7), 4, 11);
	float worn = cloudy(uv, ivec2(8, 8), 4, 21);
	return Look(vec3(0.5 + weave * 0.03 + (fold - 0.5) * 0.16 + (worn - 0.5) * 0.14), 0.5 + weave * 0.05 + (fold - 0.5) * 1.1, 0.95);
}

// Iron that has been out at sea.
Look iron(vec2 uv) {
	float dents = cloudy(uv, ivec2(9, 9), 4, 5);
	float rust = smoothstep(0.53, 0.72, cloudy(uv, ivec2(5, 5), 7, 13));
	float pits = cloudy(uv, ivec2(70, 70), 2, 17);
	float scratch = smoothstep(0.7, 0.8, cloudy(uv, ivec2(5, 120), 2, 22));
	float tone = 0.48 + (dents - 0.5) * 0.24 + scratch * 0.08 + (pits - 0.5) * 0.12;
	vec3 color = mix(vec3(tone), vec3(0.6, 0.43, 0.33) * (0.6 + 0.8 * pits), rust * 0.7);
	return Look(color, 0.6 + (dents - 0.5) * 0.5 + rust * (pits - 0.3) * 0.35, mix(0.46, 0.92, rust) - scratch * 0.1);
}

// Brass, gold and clean steel: smooth, with fine scratches and a little tarnish.
Look polished(vec2 uv) {
	float wear = cloudy(uv, ivec2(5, 5), 6, 7);
	vec2 p = uv + 0.03 * wear;
	float scratch = cloudy(p, ivec2(5, 130), 3, 9);
	float nick = smoothstep(0.76, 0.86, cloudy(p.yx, ivec2(7, 60), 2, 12));
	float grime = smoothstep(0.52, 0.78, wear);
	return Look(vec3(0.5 + (scratch - 0.5) * 0.12 + nick * 0.05) * mix(vec3(1.0), vec3(0.7, 0.65, 0.58), grime),
			0.6 + (wear - 0.5) * 0.16 + (scratch - 0.5) * 0.04 - nick * 0.06, 0.26 + (scratch - 0.5) * 0.2 + grime * 0.3);
}

// Deep furrows running along the trunk.
Look bark(vec2 uv) {
	vec2 p = uv + vec2(0.0, (cloudy(uv, ivec2(5, 4), 4, 2) - 0.5) * 0.08);
	float furrow = ridges(p, ivec2(3, 13), 3, 6);
	float gap = smoothstep(0.7, 0.93, furrow);
	float breaks = smoothstep(0.9, 0.98, ridges(p + 0.3, ivec2(9, 6), 2, 16)) * 0.6;
	float fine = cloudy(p, ivec2(10, 80), 3, 26);
	float height = 0.9 - max(gap, breaks) * 0.75 + (fine - 0.5) * 0.35;
	float tone = 0.2 + height * 0.36 + (fine - 0.5) * 0.2;
	vec3 hue = mix(vec3(1.05, 1.0, 0.93), vec3(0.93, 1.03, 0.96), cloudy(uv, ivec2(3, 4), 4, 36));
	return Look(tone * hue, height, 0.95);
}

// A palm trunk: a ring for every leaf that has fallen off.
Look palm_bark(vec2 uv) {
	const float RINGS = 9.0;
	float x = uv.x * RINGS + (cloudy(uv, ivec2(9, 5), 3, 4) - 0.5) * 0.7;
	float along = fract(x);
	int ring = int(floor(x)) % 9;
	float fibres = cloudy(uv, ivec2(10, 90), 3, 14);
	float split = smoothstep(0.7, 0.8, cloudy(uv, ivec2(9, 34), 2, 24 + ring)) * step(0.18, along);
	float scar = 1.0 - smoothstep(0.0, 0.16, along);
	float tone = 0.5 + (fibres - 0.5) * 0.42 - scar * 0.22 + smoothstep(0.7, 1.0, along) * 0.08 - split * 0.16;
	return Look(tone * mix(vec3(1.03, 1.0, 0.95), vec3(0.97, 1.0, 1.02), rand(ivec2(ring, 1), 34)), 0.2 + along * 0.55 + (fibres - 0.5) * 0.25 - split * 0.3, 0.95);
}

Look skin(vec2 uv) {
	float blotch = cloudy(uv, ivec2(6, 6), 4, 3);
	float pores = cloudy(uv, ivec2(90, 90), 2, 9);
	float lines = cloudy(uv, ivec2(12, 30), 3, 15);
	return Look(vec3(0.5, 0.49, 0.485) + (blotch - 0.5) * vec3(0.12, 0.07, 0.06) + (pores - 0.5) * 0.04, 0.5 + (pores - 0.5) * 0.12 + (lines - 0.5) * 0.18, 0.62 + (blotch - 0.5) * 0.15);
}

// Old bone: pitted, cracked, and brown in the hollows.
Look bone(vec2 uv) {
	float lumps = cloudy(uv, ivec2(5, 5), 5, 3);
	float pits = smoothstep(0.66, 0.78, cloudy(uv, ivec2(38, 38), 2, 9));
	float crack = 1.0 - smoothstep(0.0, 0.022, pebbles(uv + 0.05 * lumps, ivec2(3, 5), 1.0, 15).x);
	crack *= smoothstep(0.45, 0.6, bumps(uv, ivec2(5, 5), 19));
	float grime = clamp(pits * 0.7 + crack + smoothstep(0.58, 0.35, lumps) * 0.6, 0.0, 1.0);
	float grain = cloudy(uv, ivec2(6, 70), 2, 23);
	vec3 color = mix(vec3(0.53, 0.525, 0.51), vec3(0.34, 0.29, 0.22), grime * 0.75) * (0.92 + 0.16 * grain);
	return Look(color, 0.45 + (lumps - 0.5) * 0.5 - pits * 0.22 - crack * 0.4 + (grain - 0.5) * 0.1, 0.62 + grime * 0.3);
}

// Three strands twisted together. Up the picture is once round the rope.
Look rope(vec2 uv) {
	float twist = fract(uv.x * 2.0 + uv.y * 3.0);
	float strand = 1.0 - pow(abs(twist * 2.0 - 1.0), 2.4);
	float yarn = 0.5 + 0.5 * sin((uv.x * 26.0 - uv.y * 9.0) * 6.2832);
	float fluff = cloudy(uv, ivec2(24, 24), 3, 5);
	return Look(vec3(0.24 + strand * 0.27 + (yarn - 0.5) * 0.08 * strand + (fluff - 0.5) * 0.22) * vec3(1.03, 1.0, 0.93), strand * 0.85 + (yarn - 0.5) * 0.12 + (fluff - 0.5) * 0.15, 0.95);
}

Look leather(vec2 uv) {
	vec4 grain = pebbles(uv, ivec2(44, 44), 1.0, 5);
	float crease = ridges(uv, ivec2(4, 6), 3, 13);
	float worn = cloudy(uv, ivec2(5, 5), 4, 21);
	crease = smoothstep(0.82, 0.97, crease);
	float bump_up = smoothstep(0.0, 0.3, grain.x);
	return Look(vec3(0.46 + (worn - 0.5) * 0.3 + bump_up * 0.05 - crease * 0.12) * vec3(1.02, 1.0, 0.97), 0.5 + bump_up * 0.12 - crease * 0.35 + (worn - 0.5) * 0.2, 0.55 + (worn - 0.5) * 0.3);
}

// Dry sand: soft ripples, grains, and the odd bit of shell.
Look sand(vec2 uv) {
	float drift = cloudy(uv, ivec2(3, 3), 4, 3);
	float ripple = 0.5 + 0.5 * sin((uv.y * 11.0 + drift * 4.2 + uv.x * 2.0) * 6.2832);
	ripple = pow(ripple, 1.4) * smoothstep(0.35, 0.65, bumps(uv, ivec2(3, 3), 8));
	float grains = rand(ivec2(floor(uv * 420.0)), 5) * 0.6 + bumps(uv, ivec2(170, 170), 9) * 0.4;
	vec4 bit = pebbles(uv, ivec2(13, 13), 1.0, 41);
	float shell = step(0.9, bit.y) * (1.0 - smoothstep(0.05, 0.085 + 0.05 * bit.z, bit.w));
	vec3 color = vec3(0.5 + (drift - 0.5) * 0.12 + ripple * 0.045 + (grains - 0.5) * 0.14) * mix(vec3(1.0), vec3(1.02, 1.0, 0.96), drift);
	color = mix(color, bit.z > 0.5 ? vec3(0.66, 0.64, 0.62) : vec3(0.36, 0.33, 0.3), shell * 0.8);
	return Look(color, 0.4 + ripple * 0.3 + (drift - 0.5) * 0.5 + (grains - 0.5) * 0.1 + shell * 0.25, 0.92);
}

// Turf from above: short blades lying every which way.
Look turf(vec2 uv) {
	float blades = 0.0;
	float tone = 0.0;
	for (int i = 0; i < 5; i++) {
		float turn = float(i) * 0.628 + 0.2;
		// Slopes made of whole numbers still join up at the edges.
		ivec2 way = ivec2(int(round(cos(turn) * 5.0)), int(round(sin(turn) * 5.0)));
		vec2 along = vec2(dot(uv, vec2(way)), dot(uv, vec2(float(-way.y), float(way.x))));
		float blade = cloudy(along, ivec2(6, 26), 2, 10 + i * 7);
		blade = smoothstep(0.5, 0.78, blade);
		if (blade > blades) {
			blades = blade;
			tone = 0.36 + 0.3 * bumps(along, ivec2(3, 26), 60 + i);
		}
	}
	float clump = cloudy(uv, ivec2(5, 5), 4, 90);
	float dry = smoothstep(0.55, 0.75, cloudy(uv, ivec2(4, 4), 4, 95));
	vec3 color = mix(vec3(0.27, 0.3, 0.24), vec3(tone), blades) * (0.78 + 0.44 * clump);
	color *= mix(vec3(1.0), vec3(1.18, 1.03, 0.86), dry * 0.7);
	return Look(color, blades * 0.6 + clump * 0.4, 0.95);
}

// Trodden earth with little stones in it.
Look dirt(vec2 uv) {
	float lumps = cloudy(uv, ivec2(5, 5), 6, 3);
	vec4 stone = pebbles(uv, ivec2(16, 16), 1.0, 11);
	float is_stone = step(0.68, stone.y) * smoothstep(0.02, 0.1, stone.x) * (1.0 - smoothstep(0.22, 0.4, stone.w));
	float grit = cloudy(uv, ivec2(80, 80), 2, 15);
	vec3 color = vec3(0.47 + (lumps - 0.5) * 0.4 + (grit - 0.5) * 0.16);
	color = mix(color, vec3(0.52, 0.52, 0.53) * (0.75 + 0.5 * stone.z), is_stone * 0.85);
	return Look(color, 0.35 + (lumps - 0.5) * 0.6 + is_stone * 0.35 + (grit - 0.5) * 0.12, 0.95);
}

// Rounded paving stones worn smooth by feet.
Look cobbles(vec2 uv) {
	vec4 stone = pebbles(uv, ivec2(9, 9), 0.62, 7);
	float dome = 1.0 - pow(1.0 - clamp(stone.x / 0.42, 0.0, 1.0), 2.6);
	float grit = cloudy(uv, ivec2(26, 26), 4, 17);
	float gap = 1.0 - smoothstep(0.02, 0.09, stone.x);
	vec3 hue = mix(vec3(1.05, 1.0, 0.93), vec3(0.94, 1.0, 1.05), stone.z);
	vec3 color = vec3(0.36 + 0.24 * stone.y + (grit - 0.5) * 0.24) * hue * (0.74 + 0.26 * dome);
	color = mix(color, vec3(0.24, 0.23, 0.19) * (0.7 + 0.6 * grit), gap);
	return Look(color, dome * 0.8 + (grit - 0.5) * 0.16, mix(0.62, 0.95, gap));
}

// Strands, for hair, beards and manes.
Look hair(vec2 uv) {
	vec2 p = uv + vec2(0.0, (cloudy(uv, ivec2(3, 4), 2, 3) - 0.5) * 0.06);
	float strands = cloudy(p, ivec2(3, 70), 3, 8);
	float locks = cloudy(p, ivec2(2, 11), 2, 18);
	return Look(vec3(0.2 + strands * 0.42 + locks * 0.2), 0.2 + strands * 0.45 + locks * 0.45, 0.55 + strands * 0.2);
}

// Reeds or bamboo lashed side by side.
Look reeds(vec2 uv) {
	const float ROWS = 16.0;
	float y = uv.y * ROWS;
	int row = int(floor(y));
	float across = fract(y) * 2.0 - 1.0;
	float round_top = sqrt(max(1.0 - across * across, 0.0));
	float knuckle = fract(uv.x * 3.0 + rand(ivec2(row, 0), 3));
	float ring = smoothstep(0.02, 0.0, min(knuckle, 1.0 - knuckle));
	float grain = cloudy(uv, ivec2(4, 130), 2, 9);
	float tint = 0.78 + 0.44 * rand(ivec2(row, 1), 13);
	float tone = (0.28 + round_top * 0.24 + (grain - 0.5) * 0.2) * tint - ring * 0.1;
	return Look(vec3(tone) * mix(vec3(1.0, 1.0, 0.95), vec3(1.06, 1.0, 0.86), rand(ivec2(row, 2), 23)), round_top * 0.85 + ring * 0.18, 0.7);
}

// Clean paint or anything with no pattern of its own.
Look plain(vec2 uv) {
	float mottle = cloudy(uv, ivec2(4, 4), 5, 3);
	float fine = cloudy(uv, ivec2(60, 60), 2, 7);
	return Look(vec3(0.5 + (mottle - 0.5) * 0.1 + (fine - 0.5) * 0.03), 0.5 + (mottle - 0.5) * 0.2 + (fine - 0.5) * 0.06, 0.7);
}

Look look_at(vec2 uv) {
	switch (surface) {
		case 1: return wood(uv, ivec2(3, 16), 1);
		case 2: return planks(uv);
		case 3: return masonry(uv);
		case 4: return rock(uv);
		case 5: return plaster(uv);
		case 6: return thatch(uv);
		case 7: return tiles(uv);
		case 8: return sail(uv);
		case 9: return cloth(uv);
		case 10: return iron(uv);
		case 11: return polished(uv);
		case 12: return bark(uv);
		case 13: return palm_bark(uv);
		case 14: return skin(uv);
		case 15: return bone(uv);
		case 16: return rope(uv);
		case 17: return leather(uv);
		case 18: return sand(uv);
		case 19: return turf(uv);
		case 20: return dirt(uv);
		case 21: return cobbles(uv);
		case 22: return hair(uv);
		case 23: return reeds(uv);
	}
	return plain(uv);
}

// How steep the bumps are on each surface.
const float STEEP[24] = {2.0, 5.0, 9.0, 13.0, 15.0, 5.0, 12.0, 14.0, 4.0, 4.0, 6.0, 3.0, 14.0, 11.0,
		2.5, 7.0, 8.0, 5.0, 6.0, 10.0, 9.0, 16.0, 8.0, 9.0};

void fragment() {
	float pixel = 1.0 / pixels;
	if (bump) {
		vec2 slope = vec2(
				look_at(UV + vec2(pixel, 0.0)).height - look_at(UV - vec2(pixel, 0.0)).height,
				look_at(UV + vec2(0.0, pixel)).height - look_at(UV - vec2(0.0, pixel)).height) * 0.5;
		vec3 normal = normalize(vec3(-slope * STEEP[surface] * pixels / 100.0, 1.0));
		COLOR = vec4(normal.xy * 0.5 + 0.5, look_at(UV).rough, 1.0);
	} else {
		vec3 color = vec3(0.0);
		for (int i = 0; i < 4; i++) { // four samples a pixel keep thin lines smooth
			color += look_at(UV + (vec2(float(i & 1), float(i >> 1)) - 0.5) * 0.5 * pixel).color * 0.25;
		}
		COLOR = vec4(color, 1.0);
	}
}
