shader_type canvas_item;
// Слой пейзажа сбоку: дымка сверху гуще, по склонам плывут тени облаков.
render_mode unshaded;
#include "ink.gdshaderinc"
uniform float haze = 0.;
uniform float dark = 1.;
uniform float phase = 0.;
varying vec2 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 0, 1)).xy; }
void fragment() {
	vec4 a = texture(TEXTURE, UV);
	vec3 c = mix(a.rgb, g_haze, haze * (.55 + .45 * smoothstep(.3, 1., UV.y)));
	c *= mix(g_tint, vec3(1), haze * .5) * dark;
	float cs = smoothstep(.50, .66, fb(w * .0021 + vec2(-g_time * .035, phase)));
	c *= 1. - cs * .22 * (1. - haze) * (1. - g_night) * vec3(1., .9, .7);
	COLOR = vec4(c, a.a);
}
