shader_type spatial;
// Тень героя на земле: силуэт, положенный по солнцу.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mul;
global uniform vec2 g_sun;
global uniform float g_night;
uniform sampler2D tex : filter_linear_mipmap, repeat_disable;
void vertex() { VERTEX += vec3(CUSTOM0.x + g_sun.x * CUSTOM0.y, 0., g_sun.y * CUSTOM0.y); }
void fragment() { ALBEDO = vec3(1.) - texture(tex, UV).a * .8 * (1. - g_night * .75) * vec3(.46, .38, .24); }
