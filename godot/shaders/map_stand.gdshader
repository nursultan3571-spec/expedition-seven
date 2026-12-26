shader_type canvas_item;
// Рисунок стоит на земле: низ на месте, вершина чуть отходит от середины кадра, поэтому горы проплывают быстрее долин.
render_mode unshaded, skip_vertex_transform;
#include "stand.gdshaderinc"
