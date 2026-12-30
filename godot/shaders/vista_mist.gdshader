shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix;
#include "ink.gdshaderinc"
#include "paint3d.gdshaderinc"
uniform float amount = .8;
uniform float seed = 0.;
varying vec3 p;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1)).xyz; }
void fragment() {
	vec2 q = UV * 2. - 1.;
	float n = fb(vec2(p.x * .16 - g_time * .03 + seed * 7., p.y * .55 + g_time * .01 + seed));
	float d = smoothstep(.26, .84, n + .16 * (1. - length(q))) * smoothstep(1., .12, length(q));
	ALBEDO = lin(mix(vec3(.96, .95, .92), g_haze, .35) * mix(g_tint, vec3(1), .25));
	ALPHA = d * amount * smoothstep(.55, .9, wash_r(vec3(p.x, p.y * .5, p.z)));
}
