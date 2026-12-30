shader_type canvas_item;
render_mode unshaded;
#include "ink.gdshaderinc"
varying vec2 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 0, 1)).xy; }
void fragment() {
	vec3 p = paper(w);
	float e = min(min(w.x, g_world.x - w.x), min(w.y, g_world.y - w.y)) + (fb(w * .012) - .5) * 140.;
	p *= 1. - .10 * smoothstep(60., -260., e);
	COLOR = vec4(paper_lit(p), 1);
}
