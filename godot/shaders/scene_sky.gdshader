shader_type canvas_item;
// Небо картины: заливка кистью, солнце, звёзды и молодой месяц.
render_mode unshaded;
#include "ink.gdshaderinc"
#include "sky.gdshaderinc"
uniform vec2 sun = vec2(.6, .3);
uniform float aspect = 1.7;
void fragment() {
	vec3 c = sky_paint(UV, UV * vec2(900. * aspect, 900.), sun, aspect);
	vec2 m = (UV - vec2(.56, .48)) * vec2(aspect, 1.);
	float disk = smoothstep(.040, .037, length(m)) * smoothstep(.034, .038, length(m - vec2(.017, -.010)));
	c += g_night * (vec3(1., .95, .80) * disk * .75 + vec3(.40, .42, .52) * exp(-dot(m, m) * 60.) * .35);
	COLOR = vec4(c, 1);
}
