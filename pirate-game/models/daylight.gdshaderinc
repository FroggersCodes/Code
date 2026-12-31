// How light falls on things. Every material in the game includes this.
//
// Finish fragment() by filling in _paint, _finish and _shade, then write SHOW. The light() at
// the bottom adds the sun, the moon and lamps.

#include "film.gdshaderinc"

const float LAMPS = 1.5;

varying vec3 _paint; // its colour, as real light
varying vec3 _shade; // how it looks with no direct light on it
varying vec4 _finish; // how rough, how metallic, how much light comes through (-1 is for skin), and corners
varying float _hazy; // how much of it is hidden by haze
varying vec3 _shown; // how it looks on screen so far

// 0 for greys, 1 for the strongest colours.
float how_colourful(vec3 color) {
	return 1.0 - min(color.r, min(color.g, color.b)) / max(max(color.r, max(color.g, color.b)), 0.001);
}

// Everything but direct light. `normal` is in the world, and `view` points at the eye.
vec3 shade(vec3 paint, vec3 normal, vec3 view, float rough, float metal, float corner) {
	float edge = pow(1.0 - clamp(dot(normal, view), 0.0, 1.0), 5.0);
	vec3 mirror = sky_towards(reflect(-view, normal), rough);
	// A blue sky turns real gold green, so coloured metals only reflect how bright it is.
	mirror = mix(mirror, vec3(dot(mirror, vec3(0.35, 0.5, 0.15))) * 1.2, min(metal * 1.8, 1.0) * how_colourful(paint));
	vec3 reflectance = mix(vec3(0.04), paint, metal);
	reflectance += (max(vec3(1.0 - rough), reflectance) - reflectance) * edge;
	vec3 light = paint * (1.0 - metal * 0.85) * mix(ground_light, sky_light, normal.y * 0.5 + 0.5);
	return (light + mirror * reflectance * (1.0 - rough * 0.65)) * corner;
}

// Puts it on the screen, with haze for things that are far away.
#define SHOW \
	_hazy = hazy(length(VERTEX)); \
	_shown = mix(film(_shade), haze.rgb, _hazy); \
	EMISSION = _shown; \
	ALBEDO = vec3(1.0); \
	ROUGHNESS = 1.0; \
	SPECULAR = 0.0

void light() {
	vec3 color = sun_light;
	if (!LIGHT_IS_DIRECTIONAL) {
		color = LIGHT_COLOR / PI * LAMPS;
	}
	color *= ATTENUATION;
	float rough = _finish.x;
	float metal = _finish.y;
	float facing = dot(NORMAL, LIGHT);
	// Light soaks into skin and comes out redder, so shadows on it have soft warm edges.
	vec3 soak = max(-_finish.z, 0.0) * vec3(0.3, 0.09, 0.05);
	vec3 direct = _paint * (1.0 - metal * 0.9) * max((facing + soak) / (1.0 + soak), 0.0) * color;
	direct += _paint * (0.25 + _paint) * max(-facing, 0.0) * max(_finish.z, 0.0) * color; // leaves and sails glow
	// Highlights get smaller and brighter as things get smoother.
	float power = exp2(11.0 * (1.0 - rough) + 1.0);
	float glint = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), power) * (power + 8.0) * 0.04;
	direct += mix(vec3(0.05), _paint, metal) * glint * max(facing, 0.0) * color;
	direct *= mix(1.0, _finish.w, 0.35);
	// Screens don't add up like light does, so work out what this light changes on the screen.
	vec3 change = (film(_shade + direct) - film(_shade)) * (1.0 - _hazy);
	// Godot turns this into a screen colour afterwards, so do the opposite first. It draws a sun
	// with shadows on top of the finished picture, and everything else along with the rest.
	if (LIGHT_IS_DIRECTIONAL && sun_has_shadows) {
		DIFFUSE_LIGHT += pow((change + 0.055) / 1.055, vec3(2.4)) - 0.000834;
	} else {
		DIFFUSE_LIGHT += pow((_shown + change + 0.055) / 1.055, vec3(2.4)) - pow((_shown + 0.055) / 1.055, vec3(2.4));
	}
}
