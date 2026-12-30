shader_type spatial;
// Уступ, на котором стоит отряд: тот же кусок карты, обрезанный неровным краем.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix;
#include "ink.gdshaderinc"
#include "paint3d.gdshaderinc"
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 rect;      // x, y, ширина, высота на карте
uniform vec2 origin;    // точка карты, где стоит отряд
uniform float edge_z = -1.75;
uniform float cut = 0.;   // 0 — земля целиком, как на карте; 1 — край уступа
varying vec3 p;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1)).xyz; }
void fragment() {
	vec2 w = origin + p.xz * 100.;
	float n = (vn(p.xz * 2.3 + 7.) - .5) * .34 + (vn(p.xz * 9.) - .5) * .11 + (vn(p.xz * 31.) - .5) * .04;
	float side = abs(p.x - .1) - 2.75;
	float d = min(p.z - edge_z - .10 * p.x * p.x * .55 + .28 * p.x * .3, -side) + n;
	d += (1. - cut) * 4.;
	float px = min(fwidth(d), .3);                                     // край вдали тоньше точки: без сглаживания он рассыпается в пунктир
	if (d < -px) discard;
	vec3 c = texture(tex, (w - rect.xy) / rect.zw).rgb;
	c = light_it(c, w, 1., 0.);
	c *= 1. - .30 * smoothstep(.22, .0, d);                            // земля темнеет к обрыву
	c = mix(c, vec3(.20, .13, .09), smoothstep(max(.022, px * 1.9), max(.010, px * .9), d) * .85);   // чернильная кромка
	ALBEDO = lin(c);
	ALPHA = smoothstep(-px, px * .3, d);
}
