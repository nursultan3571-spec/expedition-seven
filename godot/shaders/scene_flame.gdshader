shader_type canvas_item;
// Живой огонь тушью и краской: три тона внутри чернильного контура.
render_mode unshaded;
#include "ink.gdshaderinc"
uniform float power = 1.;      // 1 — горит, 0 — угли
// язык пламени: x от его середины, h — высота, w — ширина
float tongue(float x, float y, float h, float w, float phase) {
	float up = y / h, t = g_time + phase * 7.;
	float sway = (vn(vec2(t * 1.5, y * 2.0 - t * 1.7)) - .5) * .55 * up + (vn(vec2(9. + t * 2.9, y * 5. - t * 3.4)) - .5) * .22 * up;
	return up > 1. ? -1. : w * pow(up, .30) * pow(1. - up, .72) * 1.55 - abs(x + sway);
}
void fragment() {
	float y = 1. - UV.y, x = UV.x * 2. - 1., k = .30 + .70 * power;
	float f = tongue(x, y, .94 * k, .40, 0.);
	f = max(f, tongue(x - .34, y, (.58 + .10 * sin(g_time * 2.3)) * k, .26, 1.));
	f = max(f, tongue(x + .36, y, (.64 + .10 * sin(g_time * 1.9 + 2.)) * k, .27, 2.));
	f = max(f, tongue(x + .02, y, .40 * k, .52, 3.)) * smoothstep(0., .05, y);
	float px = fwidth(UV.x) * 2.;
	vec3 c = vec3(.86, .33, .13);
	c = mix(c, vec3(.96, .60, .20), smoothstep(.0, .02, f - .11));
	c = mix(c, vec3(1., .88, .55), smoothstep(.0, .02, f - .22 - .10 * y));
	c *= .95 + .10 * vn(UV * 90.);
	c = mix(vec3(.24, .10, .06), c, smoothstep(.030, .030 + px * 1.5, f));
	COLOR = vec4(c, smoothstep(0., px * 1.5, f));
}
