shader_type canvas_item;
// Тени всего леса одной сеткой: в цвете вершины лежит высота над землёй (0..255 px).
render_mode unshaded, blend_add, skip_vertex_transform;
global uniform vec2 g_sun;
void vertex() { VERTEX = (MODEL_MATRIX * vec4(VERTEX, 0, 1)).xy + g_sun * COLOR.r * 255. * .85; }
void fragment() { COLOR = vec4(0, 1, 0, texture(TEXTURE, UV).a); }
