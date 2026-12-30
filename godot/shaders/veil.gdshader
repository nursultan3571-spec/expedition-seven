shader_type canvas_item;
// Туманная завеса на переходах.
render_mode unshaded;
#include "ink.gdshaderinc"
uniform float amount = 0.;
uniform float aspect = 1.7;
void fragment() {
	float n = fb(UV * vec2(2.6 * aspect, 3.4) + vec2(g_time * .05, -g_time * .03));
	COLOR = vec4(mix(vec3(.96, .94, .90), vec3(.80, .84, .88), n) * mix(g_tint, vec3(1), .4), smoothstep(n - .12, n + .12, amount * 1.3 - .14));
}
