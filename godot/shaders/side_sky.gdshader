shader_type canvas_item;
render_mode unshaded;
#include "ink.gdshaderinc"
#include "sky.gdshaderinc"
uniform vec2 sun = vec2(.6, .3);
uniform float aspect = 1.7;
void fragment() { COLOR = vec4(sky_paint(UV, UV * vec2(900. * aspect, 900.), sun, aspect), 1); }
