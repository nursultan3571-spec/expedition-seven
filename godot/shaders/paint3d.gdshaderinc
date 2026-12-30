// Рисунки, расставленные в глубину. Renderer Compatibility без Environment выводит ALBEDO как есть,
// поэтому цвет совпадает с картой без пересчёта. Если добавить Environment или сменить renderer, пересчёт нужен здесь.
vec3 lin(vec3 c) { return clamp(c, 0., 1.); }
// Нераскрашенная бумага пейзажа: ночью темнее, чем на карте, иначе рядом с краской она светится.
vec3 paper_dim(vec3 pap) { return pap * mix(vec3(1), g_tint, .55 + .33 * g_night); }
uniform float wash = 200.;  // докуда дошла краска
// мера «когда сюда дойдёт взгляд»: сначала вдаль, потом вверх по склону
float wash_order(vec3 w) { return -w.z * .50 + max(0., w.y) * 1.05; }
float wash_r(vec3 w) { return clamp((wash - wash_order(w)) / 9., 0., 1.); }
