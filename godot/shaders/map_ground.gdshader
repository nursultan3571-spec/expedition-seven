shader_type canvas_item;
render_mode unshaded;
#include "ink.gdshaderinc"
#include "fogwar.gdshaderinc"
uniform sampler2D sketch : filter_linear_mipmap, repeat_disable;
uniform sampler2D shadow_buf : filter_linear, repeat_disable;
uniform sampler2D near_tex : filter_linear_mipmap, repeat_disable;
uniform vec4 near_rect = vec4(0, 0, 1, 1); // x, y, ширина, высота подробного куска
uniform float near_on = 0.;                // появляется при приближении
varying vec2 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 0, 1)).xy; }
void fragment() {
	vec4 a = texture(TEXTURE, UV);
	vec2 f = fog(w), ux = dFdx(UV), uy = dFdy(UV), wx = dFdx(w), wy = dFdy(w);
	float ink = f.r < .985 ? textureGrad(sketch, UV, ux, uy).r * step(.5, a.a) : 0.;
	vec3 res;
	if (f.r < .1) {                                   // неизвестное: только бумага и чернила
		vec3 dp = paper_lit(paper(w));
		res = mix(dp, mix(dp, vec3(.22, .14, .09), ink * .86), a.a);
	} else {
		vec3 c = a.rgb;
		if (near_on > 0.) {                           // вблизи — подробный рисунок земли
			vec2 q = (w - near_rect.xy) / near_rect.zw, e = min(q, 1. - q);
			c = mix(c, textureGrad(near_tex, q, wx / near_rect.zw, wy / near_rect.zw).rgb, near_on * smoothstep(0., .12, min(e.x, e.y)));
		}
		vec2 s = texture(shadow_buf, (w - g_cam.xy) * g_cam.zw * .5 + .5).rg;
		if (f.r > .985 && f.g > .985 && a.a > .99) res = light_it(c, w, 1., max(s.r, s.g * .8));   // видно ясно: бумага не нужна
		else {
			vec3 pap = paper(w), dp = paper_lit(pap);
			vec3 lt = light_it(memory(c, pap, f.g), w, f.g, max(s.r, s.g * .8));
			res = mix(dp, bleed(lt, dp, ink, f.r, w).rgb, a.a);
		}
	}
	COLOR = vec4(res, 1);
}
