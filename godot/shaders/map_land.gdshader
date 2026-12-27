shader_type canvas_item;
// Земля большого края. Картинка даёт только цвет, а дороги, реки, берега, траву и штрихи рисуем здесь в полном размере.
// fields: R — расстояние до дороги / 64, G — до воды / 128, B — каменистость. Расстояния поделены на ширину дороги или реки.
render_mode unshaded;
#include "ink.gdshaderinc"
#include "fogwar.gdshaderinc"
uniform sampler2D fields : filter_linear, repeat_disable;
uniform sampler2D tile : filter_linear_mipmap, repeat_enable; // 1024 px: R трава, G штрихи склона, B зерно бумаги
uniform float plain = 0.;                                    // 1 — только краска: без света, теней и тумана войны
uniform sampler2D shadow_buf : filter_linear, repeat_disable;
varying vec2 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 0, 1)).xy; }

float line(float d, float half_w, float px) { return smoothstep(half_w + px, half_w - px * .2, abs(d)); }

void fragment() {
	float px = max(length(dFdx(w)), .001);            // сколько точек карты в точке экрана
	vec2 f = plain > .5 ? vec2(1) : fog(w), uv = w / g_world;
	vec3 t = textureGrad(tile, w / 1024., dFdx(w) / 1024., dFdy(w) / 1024.).rgb;
	vec3 fl = textureLod(fields, uv, 0.).rgb;
	vec2 rag = vec2(vn(w * .10), vn(w * .10 + 31.7)) - .5;
	vec3 c = f.r < .1 ? vec3(0) : textureLod(TEXTURE, uv + rag * 9. / g_world, 0.).rgb * (.955 + t.b * .09);

	float road = 0., wet = 0., ink = 0., nib = max(1.1, px * .8), gap = vn(w * .03 + 7.);
	if (fl.g < .75) {                                  // вода, берег, рябь вдоль течения
		float raw = fl.g * 128., d = raw + (fb(w * .018) - .5) * 26. * smoothstep(0., 14., raw);
		wet = smoothstep(32., 29., d);
		float bank = smoothstep(48., 36., d) * (1. - wet);
		c = mix(c, vec3(.612, .510, .345), bank * .75);
		c = mix(c, mix(vec3(.310, .561, .596), vec3(.184, .416, .502), smoothstep(26., 4., d)) * (.90 + t.b * .2), wet * .93);
		float wave = fract(raw / 8.5 + vn(w * .012) * 2.2 + .5) - .5;
		float ripple = line(wave * 8.5, .55, px) * smoothstep(.60, .68, vn(w * .034 + 3.)) * smoothstep(30., 22., d);
		ink = max(ink, line(d - 31., nib * .75, px) * smoothstep(.05, .12, gap) * .8);
		ink = max(ink, line(d - 40., nib * .42, px) * smoothstep(.42, .5, vn(w * .03 + 19.)) * .7);
		ink = max(ink, ripple * .55);
		wet = max(wet, bank);
	}
	if (fl.r < .5) {                                   // дорога, колеи, края пером
		float dry = 1. - smoothstep(.36, .27, fl.g), d = fl.r * 64. + (vn(w * .05) - .5) * 7.;
		road = smoothstep(15., 12., d) * dry;
		c = mix(c, vec3(.890, .796, .584) * (.93 + .14 * t.b), road * .93);
		c *= 1. - road * .15 * smoothstep(2.6, 1.2, abs(d - 5.5)) * smoothstep(.25, .45, vn(w * .02));
		ink = max(ink, line(d - 14., nib * .55, px) * smoothstep(.20, .30, gap) * dry * .75);
	}
	float open = (1. - smoothstep(.0, .3, road)) * (1. - wet) * smoothstep(.40, .46, fl.g + step(.99, fl.g));
	float grass = t.r * open * (1. - smoothstep(.35, .7, fl.b)) * smoothstep(.44, .54, vn(w * .0065) * .65 + vn(w * .017) * .35);
	float rock = t.g * open * smoothstep(.2, .6, fl.b) * smoothstep(.38, .5, vn(w * .009 + 40.));
	float pen = max(ink, max(grass, rock) * .62);      // по краске
	ink = max(ink, max(grass, rock) * .30);            // набросок: только главное
	c = mix(c, vec3(.227, .157, .110), pen * .78);

	float close = plain > .5 ? 1. : smoothstep(.62, .36, px);          // вблизи добавляем мелкие травинки и крапины
	if (close > 0.) {
		vec2 q = mat2(vec2(.8, .6), vec2(-.6, .8)) * w / 300.;
		vec3 s = textureGrad(tile, q, dFdx(q), dFdy(q)).rgb;
		c *= 1. + close * ((s.b - .5) * .16 + (vn(w * .16) - .5) * .09);
		c = mix(c, vec3(.227, .157, .110), close * s.r * open * .30 * smoothstep(.40, .58, vn(w * .022 + 5.)));
	}

	vec2 e2 = min(w, g_world - w);
	float edge = smoothstep(0., 8., min(e2.x, e2.y) + (fb(w * .012) - .5) * 150. - 40.);
	vec3 res;
	if (plain > .5) res = c;
	else if (f.r < .1) {                               // неизвестное: только бумага и чернила
		vec3 dp = paper_lit(paper(w));
		res = mix(dp, vec3(.22, .14, .09), ink * .86 * edge);
	} else {
		vec2 s = texture(shadow_buf, (w - g_cam.xy) * g_cam.zw * .5 + .5).rg;
		if (f.r > .985 && f.g > .985 && edge > .99) res = light_it(c, w, 1., max(s.r, s.g * .8));
		else {
			vec3 pap = paper(w), dp = paper_lit(pap);
			vec3 lt = light_it(memory(c, pap, f.g), w, f.g, max(s.r, s.g * .8));
			res = mix(dp, bleed(lt, dp, ink, f.r, w).rgb, edge);
		}
	}
	COLOR = vec4(res, 1);
}
