shader_type spatial;
// Лист с рисунком. Вершина хранит точку опоры, CUSTOM0.xy — сдвиг вправо и вверх, z — поворачиваться ли за взглядом, w — ветер.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix;
#include "ink.gdshaderinc"
#include "paint3d.gdshaderinc"
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D sketch : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float follow_pitch = 0.; // угол камеры вниз, радианы
uniform float haze = 0.;
uniform float haze_low = 0.;     // дымка у подножия
uniform float height = 1.;
uniform float shade = 1.;
uniform float fade = 1.;
uniform float airy = 0.;        // облако: проступает вместе с краской
uniform float painted = 0.;      // 1 — всегда в краске (передний план, герои)
uniform float glow = 0.;         // свет окон ночью
uniform float drift = 0.;        // облака плывут
uniform vec2 uv_shift = vec2(0); // кадр анимации
varying vec3 p;
varying float up;
void vertex() {
	vec2 o = CUSTOM0.xy;
	float a = follow_pitch * CUSTOM0.z;
	up = o.y / height;
	vec3 b = VERTEX;
	b.x += drift;
	p = b + vec3(o.x + sin(g_time * 1.1 + b.x * 1.7 + b.z * .6) * o.y * .022 * CUSTOM0.w, cos(a) * o.y, -sin(a) * o.y);
	VERTEX = p;
}
void fragment() {
	vec4 a = texture(tex, UV + uv_shift);
	if (a.a < .004) discard;
	vec3 c = a.rgb;
	float cs = smoothstep(.50, .66, fb(vec2(p.x * .09 - g_time * .03, p.y * .13 + p.z * .05)));
	c *= g_tint * (1. - cs * .24 * (1. - haze) * (1. - g_night) * vec3(1., .9, .7)) * shade;
	c = mix(c, vec3(1., .74, .36), glow * smoothstep(.62, .75, a.r) * smoothstep(.55, .30, a.b) * smoothstep(.55, .68, a.g) * g_night);
	vec3 hz = g_haze * mix(g_tint, vec3(1), .35);
	c = mix(c, hz, clamp(haze + haze_low * smoothstep(.45, .0, up), 0., 1.));
	if (painted < .5) {
		vec3 pap = paper_lit(paper(vec2(p.x, p.y) * 34. + p.z * 9.)) * (1. - .035 * smoothstep(-70., -10., p.z));
		c = bleed(c, pap, texture(sketch, UV).r, wash_r(p), vec2(p.x + p.z * 1.7, p.y) * 24.).rgb;
	}
	ALBEDO = lin(c);
	ALPHA = a.a * fade * mix(1., smoothstep(.45, .9, wash_r(p)), airy);
}
