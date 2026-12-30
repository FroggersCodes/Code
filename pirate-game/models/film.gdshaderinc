// Shared by every shader in the game: the light in the world right now, and how it's squeezed
// into what a screen can show. weather.gd fills in the values.
//
// Light is worked out for real, so the sun is many times brighter than a lamp. film() then
// fades bright things to white the way a camera does, instead of cutting them off.

global uniform float night; // 0 in daylight, 1 in the dark
global uniform vec2 wind;
global uniform float wet; // 1 when it has been raining hard
global uniform vec3 sun_light; // or the moon's
global uniform vec3 sky_light; // what comes down from the sky
global uniform vec3 ground_light; // what bounces up from below
global uniform vec3 sky_top;
global uniform vec3 sky_edge;
global uniform vec4 haze; // the colour distant things fade to, and how many metres that takes
global uniform bool sun_has_shadows;

// Turns a colour you'd pick on screen into an amount of light.
vec3 real(vec3 color) {
	return pow(max(color, 0.0), vec3(2.2));
}

// How much of something you can't see for haze, from 0 to 1.
float hazy(float away) {
	float far = away / haze.a;
	return 1.0 - exp(-far * far * 2.2);
}

// Squeezes light into what a screen can show. Bright things fade to white instead of clipping.
vec3 film(vec3 light) {
	light *= 0.47;
	light = light * (2.51 * light + 0.03) / (light * (2.43 * light + 0.59) + 0.14);
	return pow(clamp(light, 0.0, 1.0), vec3(1.0 / 2.2));
}

// The light coming from one direction of the sky, for reflections.
vec3 sky_towards(vec3 direction, float rough) {
	float up = direction.y;
	vec3 sky = mix(sky_edge, sky_top, 1.0 - pow(1.0 - clamp(up, 0.0, 1.0), 5.0));
	float blur = 0.04 + rough * 0.7;
	return mix(ground_light * 0.8, sky, smoothstep(-blur, blur, up));
}

