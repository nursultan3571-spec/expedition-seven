shader_type canvas_item;
// Готовая картина на листе: сначала рисунок пером, потом растекается краска. На карточке край неровный.
render_mode unshaded;
#include "ink.gdshaderinc"
uniform float wet = 1.;        // 0 — голый набросок, 1 — всё раскрашено
uniform float torn = 0.;       // край кистью
uniform vec2 points = vec2(600, 240);
varying flat float al;
void vertex() { al = COLOR.a; }
void fragment() {
	vec2 p = UV * points;
	vec3 c = texture(TEXTURE, UV).rgb;
	float a = al, edge = 1e3;
	if (torn > .5) {
		vec2 b = min(p, points - p);
		edge = min(b.x, b.y) - 2. - 11. * fb(p * .035 + 3.) + 3. * (vn(p * .5) - .5);
		a *= smoothstep(0., 1.4, edge);
	}
	if (wet < 1.) {
		float seen = dot(c / max(g_tint, vec3(.3)), vec3(.3, .55, .15));
		c = bleed(c, paper(p * 2.2), smoothstep(.40, .14, seen), wet, p * 2.).rgb;
	}
	c *= 1. - .30 * smoothstep(5., .5, edge);
	COLOR = vec4(c, a);
}
