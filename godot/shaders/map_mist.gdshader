shader_type canvas_item;
// Туман в низинах и клубы дыма. self_modulate: r — случайное число, a — плотность.
render_mode unshaded;
#include "ink.gdshaderinc"
#include "fogwar.gdshaderinc"
uniform bool puff = false;
varying vec2 w;
varying flat vec2 base;
varying flat vec2 seed_a;
void vertex() { base = (MODEL_MATRIX * vec4(0, 0, 0, 1)).xy; w = (MODEL_MATRIX * vec4(VERTEX, 0, 1)).xy; seed_a = COLOR.ra; }
void fragment() {
	vec2 q = UV * 2. - 1., f; float d;
	if (puff) { d = smoothstep(1., .15, length(q) + (fb(UV * 3. + seed_a.x * 9.) - .5) * .9); f = fog(base); }
	else { float n = fb(vec2(w.x * .006 - g_time * .02 + seed_a.x * 7., w.y * .014 + g_time * .006)); d = smoothstep(.30, .86, n + .12 * (1. - length(q))) * smoothstep(1., .1, length(q)); f = fog(w); }
	vec3 c = mix(puff ? vec3(.86, .84, .82) : vec3(.96, .95, .92), g_haze, .3) * mix(g_tint, vec3(1), .25);
	COLOR = vec4(c, d * seed_a.y * f.g * smoothstep(.45, .6, f.r));
}
