shader_type canvas_item;
// Готовая картинка без наброска: герои, птицы, облака.
render_mode unshaded;
#include "ink.gdshaderinc"
#include "fogwar.gdshaderinc"
uniform sampler2D shadow_buf : filter_linear, repeat_disable;
uniform float use_shadow = 0.;
uniform float use_fog = 0.;
uniform float use_lamps = 0.;
varying flat vec2 base;
varying flat float al;
void vertex() { base = (MODEL_MATRIX * vec4(0, 0, 0, 1)).xy; al = COLOR.a; }
void fragment() {
	vec4 a = texture(TEXTURE, UV);
	float s = texture(shadow_buf, (base - g_cam.xy) * g_cam.zw * .5 + .5).r * use_shadow;
	float f = mix(1., fog(base).g, use_fog);
	vec3 k = g_tint * (1. - s * (1. - g_night * .75) * vec3(.40, .33, .20)) + lamps(base) * .8 * use_lamps;
	COLOR = vec4(a.rgb * k, a.a * al * smoothstep(.35, .6, f));
}
