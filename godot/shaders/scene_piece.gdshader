shader_type canvas_item;
// Часть картины сцены: дымка вдали, свет часа, огонь костра, тени облаков.
// self_modulate: r — дымка, g — 1, если часть лежит на земле, b — качается на ветру, a — прозрачность.
render_mode unshaded;
#include "ink.gdshaderinc"
uniform vec3 place = vec3(0, 0, 1);   // где на экране начало картины и её масштаб
uniform vec3 fire = vec3(0, 0, 1);    // костёр в единицах картины: x, y, дальность света
uniform float fire_on = 0.;
varying vec2 p;
varying flat vec4 k;
void vertex() {
	k = COLOR;
	VERTEX.x += k.b * sin(g_time * .9 + MODEL_MATRIX[3].x * .02) * (1. - UV.y) * 16.;
	p = ((MODEL_MATRIX * vec4(VERTEX, 0, 1)).xy - place.xy) / place.z;
}
void fragment() {
	vec4 a = texture(TEXTURE, UV);
	float low = k.g > .5 ? 1. : 0.;
	vec3 c = mix(a.rgb, g_haze, k.r * mix(.55 + .45 * smoothstep(.3, 1., UV.y), 1., low));
	if (low > .5) c = mix(c, g_haze, .38 * smoothstep(70., 0., p.y));
	vec3 lit = mix(g_tint, vec3(1), k.r * .4);
	lit *= 1. - cloud_shade(vec2(p.x, p.y * (1. + low * 2.)) * 1.4) * .20 * (1. - k.r) * (1. - g_night) * vec3(1., .9, .7);
	float d = length((p - fire.xy) * vec2(1., mix(1.15, 2.1, low))) / fire.z;
	lit += vec3(1., .62, .28) * exp(-d * d * 2.4) * 1.05 * fire_on * (.35 + .65 * g_night);
	COLOR = vec4(c * lit, a.a * k.a);
}
