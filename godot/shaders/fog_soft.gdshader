shader_type canvas_item;
// Клетки тумана войны сглажены один раз на кадр, чтобы остальным хватало одного чтения.
render_mode unshaded;
void fragment() {
	vec2 s = vec2(0), px = TEXTURE_PIXEL_SIZE;
	float n = 0.;
	for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
		float k = exp(-float(i * i + j * j) * .42);
		s += texture(TEXTURE, UV + vec2(float(i), float(j)) * px * .9).rg * k;
		n += k;
	}
	COLOR = vec4(s / n, 0, 1);
}
