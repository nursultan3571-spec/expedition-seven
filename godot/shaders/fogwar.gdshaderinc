// R — место уже открыто, G — видно сейчас
uniform sampler2D war_fog : filter_linear, repeat_disable;
vec2 fog(vec2 w) { return mix(vec2(1), texture(war_fog, w / g_world).rg, g_fog_on); }
