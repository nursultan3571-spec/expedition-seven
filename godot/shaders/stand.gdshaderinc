// Общая часть map_stand (один рисунок — один узел) и map_stand_many (тысячи деревьев одной сеткой, STAND_MANY).
#include "ink.gdshaderinc"
#include "fogwar.gdshaderinc"
uniform sampler2D sketch : filter_linear_mipmap, repeat_disable;
uniform sampler2D shadow_buf : filter_linear, repeat_disable;
uniform float depth = 6.;      // глубина основания
uniform float height = 55.;    // высота рисунка
uniform float sort_shift = 0.; // насколько узел сдвинут вверх ради порядка рисования
uniform float big = 0.;        // 1 — гора, 0 — дерево или постройка
uniform float sway = 0.;       // качание на ветру
varying vec2 w;
varying flat vec2 base;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 0, 1)).xy;
#ifdef STAND_MANY
	base = vec2(COLOR.g * 480., w.y + (COLOR.r - COLOR.b) * 255.);   // место основания хранит цвет вершины
#else
	base = (MODEL_MATRIX * vec4(0, 0, 0, 1)).xy + vec2(0, sort_shift);
#endif
	float up = max(0., base.y - w.y), k = .00017 * up;
	w += (w - g_cam.xy) * k * vec2(1., .55);
	w.x += sin(g_time * .9 + base.x * .013) * .02 * up * sway;
	VERTEX = w;
}
void fragment() {
	vec2 ux = dFdx(UV), uy = dFdy(UV);
	vec4 a = texture(TEXTURE, UV);
	if (a.a < .004) discard;
	vec2 gp = vec2(w.x + (vn(w * .012) - .5) * min(height, 320.) * .8, base.y - depth * .45), f = fog(gp);
	float up = clamp((base.y - w.y) / height, 0., 1.);
	f.r = clamp(f.r * 1.25 - up * .25 * (1. - f.r), 0., 1.);
	float ink = f.r < .985 ? textureGrad(sketch, UV, ux, uy).r : 0.;
	vec3 res;
	if (f.r < .1) res = mix(paper_lit(paper(w)), vec3(.22, .14, .09), ink * .86);
	else {
		float s = texture(shadow_buf, (vec2(w.x, base.y - 3.) - g_cam.xy) * g_cam.zw * .5 + .5).r * (1. - big);
		vec2 lp = vec2(w.x, base.y - up * height * .35);
		if (f.r > .985 && f.g > .985) res = light_it(a.rgb, lp, 1., s * .9);
		else {
			vec3 pap = paper(w);
			res = bleed(light_it(memory(a.rgb, pap, f.g), lp, f.g, s * .9), paper_lit(pap), ink, f.r, w).rgb;
		}
	}
	COLOR = vec4(res, a.a);
}
