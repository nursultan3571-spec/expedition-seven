shader_type canvas_item;
// Тень — тот же рисунок, положенный по солнцу. R — горы, G — мелочь.
render_mode unshaded, blend_add, skip_vertex_transform;
global uniform vec2 g_sun;
uniform float lift = 0.;      // тень горы начинается глубже переднего края
uniform float len = .8;
uniform vec2 channel = vec2(1, 0);
uniform float strength = 1.;
void vertex() {
	vec2 b = (MODEL_MATRIX * vec4(0, 0, 0, 1)).xy, w = (MODEL_MATRIX * vec4(VERTEX, 0, 1)).xy;
	float up = max(0., b.y - w.y);
	VERTEX = vec2(w.x + g_sun.x * up * len, b.y - lift + g_sun.y * up * len);
}
void fragment() { COLOR = vec4(channel, 0, texture(TEXTURE, UV).a * strength); }
