shader_type canvas_item;
// Надпись чернилами: на раскрашенной земле чуть бледнее.
render_mode unshaded;
#include "ink.gdshaderinc"
#include "fogwar.gdshaderinc"
varying vec2 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 0, 1)).xy; }
void fragment() { COLOR = vec4(vec3(.24, .14, .08) * mix(vec3(1), g_tint, .6), COLOR.a * mix(.80, .60, fog(w).r)); }
