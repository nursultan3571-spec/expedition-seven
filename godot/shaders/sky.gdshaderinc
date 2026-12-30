// Небо кистью: y сверху вниз 0..1, q — координаты для мазков
vec3 sky_paint(vec2 uv, vec2 q, vec2 sun, float aspect) {
	float br = fb(q * vec2(.0014, .0065) + g_time * .002) - .5 + (fb(q * vec2(.006, .03)) - .5) * .4;
	vec3 top = mix(vec3(.45, .66, .80), vec3(.10, .13, .28), g_night), bot = mix(g_haze, vec3(.30, .33, .48), g_night);
	vec3 c = mix(top, bot, smoothstep(0., .85, clamp(uv.y * 1.35 + br * .22, 0., 1.)));
	vec2 sd = (uv - sun) * vec2(aspect, 1.);
	float d = length(sd);
	c = mix(c, vec3(1., .90, .66), (exp(-d * d * 14.) * .62 + exp(-d * d * 2.4) * .26) * (1. - g_night * .8));
	c = mix(c, vec3(1., .97, .88), smoothstep(.050, .046, d + br * .006) * (1. - g_night * .3));
	vec2 sc = q / 11., si = floor(sc);
	float sr = textureLod(g_noise, (si + .5) / 256., 0.).r;
	c += g_night * step(.955, sr) * smoothstep(.16, .04, length(sc - si - .5 + (sr - .977) * 14.)) * (.35 + 14. * (sr - .955)) * smoothstep(.95, .35, uv.y);
	float g = vn(q * .5) * .5 + vn(q * vec2(.9, .12)) * .5;
	return c * (.965 + .07 * g);
}
