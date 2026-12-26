shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix;
#include "ink.gdshaderinc"
#include "paint3d.gdshaderinc"
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D sketch : filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 p;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1)).xyz; }
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float ink = texture(sketch, UV).r, d = -p.z;
	float cs = smoothstep(.52, .66, fb(p.xz * .075 + vec2(-g_time * .03, 2.)));
	c *= g_tint * (1. - cs * .30 * (1. - g_night) * vec3(1., .88, .66));
	c = mix(c, g_haze * mix(g_tint, vec3(1), .3), smoothstep(8., 85., d) * .62);
	vec3 pap = paper_lit(paper(p.xz * 26.)) * .97;
	ALBEDO = lin(bleed(c, pap, ink, wash_r(p), p.xz * 22.).rgb);
	ALPHA = smoothstep(0., .02, min(min(UV.x, 1. - UV.x), UV.y));
}
