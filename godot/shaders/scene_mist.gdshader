shader_type canvas_item;
// Полоса дымки у горизонта и в низинах картины. self_modulate.a — плотность.
render_mode unshaded;
#include "ink.gdshaderinc"
varying flat float al;
varying vec2 w;
void vertex() { al = COLOR.a; w = VERTEX * vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)); }
void fragment() {
	float n = fb(vec2(w.x * .005 - g_time * .015, w.y * .016 + g_time * .004));
	float band = smoothstep(0., .5, UV.y) * smoothstep(1., .55, UV.y);
	COLOR = vec4(mix(vec3(.96, .95, .92), g_haze, .6) * mix(g_tint, vec3(1), .3), band * smoothstep(.15, .85, n + band * .3) * al);
}
