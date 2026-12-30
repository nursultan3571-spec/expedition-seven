shader_type canvas_item;
// Тень предмета на земле: тот же рисунок, положенный набок. self_modulate.a — густота.
render_mode unshaded;
varying flat float al;
void vertex() { al = COLOR.a; }
void fragment() { COLOR = vec4(.16, .12, .22, texture(TEXTURE, UV).a * al * mix(1., .45, 1. - UV.y)); }
