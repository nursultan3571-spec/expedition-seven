// Общие приёмы картины. Мир карты измеряется в пикселях рисунка, y вниз.
global uniform float g_time;      // секунды, для облаков, тумана, ветра
global uniform vec3 g_tint;       // цвет света по времени суток
global uniform vec3 g_haze;       // цвет дымки
global uniform float g_night;     // 0 день, 1 ночь
global uniform vec2 g_sun;        // куда и насколько длинно ложится тень
global uniform vec4 g_cam;        // центр кадра и 2/размер кадра
global uniform vec2 g_world;      // размер карты
global uniform float g_fog_on;    // туман войны включён
global uniform vec3 g_lamp0;      // x, y, радиус: отряд
global uniform vec3 g_lamp1;      // застава
global uniform vec3 g_lamp2;      // стан
global uniform sampler2D g_lamp_map : filter_linear, repeat_disable; // свет окон и костров большого края, у перевала чёрная

global uniform sampler2D g_noise : filter_linear, repeat_enable; // 256×256 случайных чисел

// плавный шум: одно чтение картинки вместо четырёх расчётов на точку
float vn(vec2 p) { vec2 i = floor(p), f = p - i; return textureLod(g_noise, (i + f * f * (3. - 2. * f) + .5) / 256., 0.).r; }
float fb(vec2 p) { float a = .5, s = 0.; for (int i = 0; i < 4; i++) { s += a * vn(p); p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 3.7; a *= .5; } return s / .9375; }

vec3 paper(vec2 p) {
	float n = fb(p * .004), g = vn(p * .55) * .5 + vn(p * vec2(.9, .12)) * .5;
	return mix(vec3(.86, .77, .58), vec3(.93, .86, .69), n) * (.965 + .07 * g);
}
// неизвестное освещено слабее, чем раскрашенное
vec3 paper_lit(vec3 pap) { return pap * mix(vec3(1), g_tint, .55); }

vec3 lamps(vec2 w) {
	if (g_night < .01) return vec3(0);
	vec3 s = vec3(0);
	vec3 L[3] = { g_lamp0, g_lamp1, g_lamp2 };
	for (int i = 0; i < 3; i++) { float d = length((w - L[i].xy) * vec2(1, 1.35)) / L[i].z; s += vec3(1., .62, .26) * exp(-d * d * 2.2); }
	s += vec3(1., .62, .26) * textureLod(g_lamp_map, w / g_world, 0.).r * (1. + .05 * sin(g_time * 7. + w.x * .01));
	return s / (1. + s * .55) * g_night;
}
float cloud_shade(vec2 w) {
	vec2 p = w * .0013 + vec2(-g_time * .010, g_time * .003);
	float n = vn(p) * .533 + vn(mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 3.7) * .267 + vn(p * 4.1 + 9.) * .2;
	return smoothstep(.55, .68, n);
}

// v — видно ли место сейчас, sh — тень
vec3 light_it(vec3 c, vec2 w, float v, float sh) {
	float cs = cloud_shade(w) * v * (1. - g_night * .8);
	vec3 k = g_tint * (1. - cs * .24 * vec3(1.1, .95, .72));
	k *= 1. - sh * (1. - g_night * .75) * vec3(.46, .38, .24);
	return c * (k + lamps(w) * 1.1);
}
// пройденное бледнеет
vec3 memory(vec3 c, vec3 pap, float v) { float g = dot(c, vec3(.3, .55, .15)); return mix(mix(mix(c, vec3(g) * vec3(1.05, 1., .90), .52), pap, .38), c, v); }

// краска растекается по наброску: r от 0 до 1, пятна и тёмная кромка
vec4 bleed(vec3 col, vec3 pap, float ink, float r, vec2 w) {
	float n = fb(w * .016) * .52 + vn(w * .09) * .11 + fb(w * .0055) * .37;
	float t = r * 1.5 - .25 - n, a = smoothstep(-.035, .035, t), rim = smoothstep(.16, .0, t) * a;
	vec3 dry = mix(pap, vec3(.22, .14, .09), ink * .86);
	col *= 1. - rim * .34;
	col = mix(col, col * vec3(1.02, .98, .90), rim);
	return vec4(mix(dry, col, a), a);
}
