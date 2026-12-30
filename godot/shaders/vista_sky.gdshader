shader_type spatial;
// Небо: огромный лист за горами. Рисуем по направлению взгляда.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix;
#include "ink.gdshaderinc"
#include "sky.gdshaderinc"
#include "paint3d.gdshaderinc"
uniform vec2 sun = vec2(.3, .5);
varying vec3 p;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1)).xyz; }
void fragment() {
	vec3 d = p - CAMERA_POSITION_WORLD;
	float el = atan(d.y / -d.z);                       // высота над горизонтом, радианы
	float y = 1. - el / .74, x = atan(d.x / -d.z) / .74 + .5;
	vec3 c = sky_paint(vec2(x, y), vec2(x, y) * 1100., sun, 1.);
	vec3 pap = paper_lit(paper(vec2(x, y) * 900.));
	float r = clamp((wash - 42. - clamp(el, 0., .62) * 82.) / 14., 0., 1.);
	ALBEDO = lin(bleed(c, pap, 0., r, vec2(x, y) * 900.).rgb);
	ALPHA = 1.;
}
