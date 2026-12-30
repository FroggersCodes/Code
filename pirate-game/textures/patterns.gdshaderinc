// Building blocks for drawing textures with maths. Everything here repeats, so the edges of a
// texture always join up. `uv` goes from 0 to 1 across the picture.

// What a pattern says about one spot.
struct Look {
	vec3 color; // 0.5 leaves the paint alone, less is darker, more is lighter
	float height; // 0 is a deep gap, 1 is the surface
	float rough; // 0 is a mirror, 1 is chalk
};

float rand(ivec2 cell, int seed) {
	uint h = uint(cell.x) * 374761393u + uint(cell.y) * 668265263u + uint(seed) * 2246822519u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h ^= h >> 16u;
	h *= 2654435769u;
	h ^= h >> 15u;
	return float(h & 0xffffffu) / 16777215.0;
}

ivec2 wrap(ivec2 cell, ivec2 cells) {
	return (cell + cells * 64) % cells; // kept above 0, because % isn't reliable below it
}

// Smooth random bumps, `cells` of them across the picture.
float bumps(vec2 uv, ivec2 cells, int seed) {
	vec2 p = uv * vec2(cells);
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	ivec2 a = wrap(i, cells);
	ivec2 b = wrap(i + 1, cells);
	return mix(
			mix(rand(a, seed), rand(ivec2(b.x, a.y), seed), f.x),
			mix(rand(ivec2(a.x, b.y), seed), rand(b, seed), f.x),
			f.y);
}

// Bumps on bumps on bumps. Averages 0.5.
float cloudy(vec2 uv, ivec2 cells, int layers, int seed) {
	float sum = 0.0;
	float size = 0.5;
	float total = 0.0;
	for (int i = 0; i < layers; i++) {
		sum += size * bumps(uv, cells, seed + i * 31);
		total += size;
		cells *= 2;
		size *= 0.55;
	}
	return sum / total;
}

// Sharp ridges, for cracks and bark. 1 on the ridge.
float ridges(vec2 uv, ivec2 cells, int layers, int seed) {
	float sum = 0.0;
	float size = 0.5;
	float total = 0.0;
	for (int i = 0; i < layers; i++) {
		sum += size * (1.0 - abs(bumps(uv, cells, seed + i * 31) * 2.0 - 1.0));
		total += size;
		cells *= 2;
		size *= 0.5;
	}
	return sum / total;
}

// Fits pebbles together. x: how far from the edge of its pebble a spot is, in cells.
// y, z: random numbers for that pebble. w: how far from its middle.
vec4 pebbles(vec2 uv, ivec2 cells, float jumble, int seed) {
	vec2 p = uv * vec2(cells);
	ivec2 home = ivec2(floor(p));
	vec2 f = fract(p);
	vec2 nearest = vec2(0.0);
	ivec2 best = ivec2(0);
	float closest = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			ivec2 cell = ivec2(x, y);
			ivec2 id = wrap(home + cell, cells);
			vec2 to = vec2(cell) + 0.5 + jumble * (vec2(rand(id, seed), rand(id, seed + 7)) - 0.5) - f;
			float away = dot(to, to);
			if (away < closest) {
				closest = away;
				nearest = to;
				best = cell;
			}
		}
	}
	float edge = 9.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			ivec2 cell = best + ivec2(x, y);
			ivec2 id = wrap(home + cell, cells);
			vec2 to = vec2(cell) + 0.5 + jumble * (vec2(rand(id, seed), rand(id, seed + 7)) - 0.5) - f;
			vec2 apart = to - nearest;
			if (dot(apart, apart) > 0.0001) {
				edge = min(edge, dot(0.5 * (nearest + to), normalize(apart)));
			}
		}
	}
	ivec2 id = wrap(home + best, cells);
	return vec4(edge, rand(id, seed + 13), rand(id, seed + 17), sqrt(closest));
}
