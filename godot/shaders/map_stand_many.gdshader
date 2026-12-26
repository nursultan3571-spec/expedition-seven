shader_type canvas_item;
// То же, что map_stand, для сетки из многих рисунков: см. scripts/quad_mesh_2d.gd.
render_mode unshaded, skip_vertex_transform;
#define STAND_MANY
#include "stand.gdshaderinc"
