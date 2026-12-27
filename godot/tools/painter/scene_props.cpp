// Крупные предметы для картин сцен. Полторы точки рисунка на единицу сцены, рост человека около 190 точек. Свет слева сверху.
#include "scene.h"
static const C WOOD = hex(0xa87c4c), DARK = hex(0x6d4a2b), CANVAS = hex(0xeadfc2), IRON = hex(0x6b6660), HOLE = hex(0x43342a), STONE = hex(0xb9ad9b);

static void wheel(Pic& s, F x, F y, F r, F z, F squash = 1) {
	auto rim = [=](F X, F Y) { return .56f - (X - x) / r * .22f - (Y - y) / r * .16f; };
	s.shape(oval(x, y, r * squash, r), DARK, z, rim);
	s.shape(oval(x, y, r * .78f * squash, r * .78f), hex(0xcdb58c), z + 8, [=](F X, F Y) { return .30f + (Y - y) / r * .2f; });
	for (int i = 0; i < 5; i++) { F a = i * 3.1416f / 5 + .25f; s.plank(x - cosf(a) * r * .8f * squash, y - sinf(a) * r * .8f, x + cosf(a) * r * .8f * squash, y + sinf(a) * r * .8f, r * .11f, WOOD, .62f, z - 1 - i * .1f); }
	s.shape(oval(x, y, r * .19f * squash, r * .19f), WOOD, z - 7, [](F, F) { return .74f; });
}

static void sack(Pic& s, F x, F y, F w, F h, F z, int sd, C c = hex(0xd9c79c)) {
	s.shape(curve({{x - w * .5f, y - h * .25f}, {x - w * .42f, y - h * .72f}, {x - w * .12f, y - h * .86f}, {x - w * .16f, y - h}, {x + w * .16f, y - h}, {x + w * .12f, y - h * .86f}, {x + w * .42f, y - h * .70f}, {x + w * .5f, y - h * .22f}, {x + w * .38f, y}, {x - w * .38f, y}}),
		c, z, [=](F X, F Y) { return .66f - (X - x) / w * .55f - (Y - y + h * .5f) / h * .30f; }, 2, sd);
	s.pen({{x - w * .13f, y - h * .84f}, {x, y - h * .82f}, {x + w * .13f, y - h * .84f}}, 2.6f);
	s.pen({{x - w * .05f, y - h * .78f}, {x - w * .12f, y - h * .5f}}, 1.5f);
}

static void crate(Pic& s, F x, F y, F w, F h, F d, F z) {
	s.flat({{x, y - h}, {x + d * .8f, y - h - d * .45f}, {x + w + d * .8f, y - h - d * .45f}, {x + w, y - h}}, WOOD, .86f, z + 1);
	s.flat({{x + w, y - h}, {x + w + d * .8f, y - h - d * .45f}, {x + w + d * .8f, y - d * .45f}, {x + w, y}}, WOOD, .34f, z + .5f);
	s.flat({{x, y - h}, {x + w, y - h}, {x + w, y}, {x, y}}, WOOD, .64f, z);
	for (int i = 1; i < 3; i++) s.pen({{x + 2, y - h * i / 3}, {x + w * .5f, y - h * i / 3 + 1}, {x + w - 2, y - h * i / 3}}, 1.8f, .8f, i);
	s.pen({{x + 3, y - h + 3}, {x + w - 3, y - 3}}, 2);
}

// Крытая повозка боком, оглобли вправо. broken — передняя ось сломана, нос лежит на земле
static void wagon(const string& name, bool broken) {
	Pic s(700, 460);
	F a = broken ? .13f : 0, ox = 130, oy = 350;
	auto T = [&](Ln p) { for (auto& q : p) { F x = q.first - ox, y = q.second - oy; q = {ox + x * cosf(a) - y * sinf(a), oy + x * sinf(a) + y * cosf(a)}; } return p; };
	auto P = [&](F x, F y) { return T({{x, y}})[0]; };
	auto bar = [&](F x0, F y0, F x1, F y1, F w, C c, F l, F z) { auto p = P(x0, y0), q = P(x1, y1); s.plank(p.first, p.second, q.first, q.second, w, c, l, z); };
	if (broken) {          // отлетевшее колесо лежит рядом
		s.shape(oval(560, 430, 62, 18), DARK, 30, [](F X, F Y) { return .62f - (Y - 430) / 18 * .2f; });
		s.shape(oval(560, 428, 46, 11), hex(0xb9a877), 22, [](F, F) { return .4f; });
		for (int i = 0; i < 4; i++) { F q = i * .785f + .3f; s.plank(560 - cosf(q) * 47, 428 - sinf(q) * 12, 560 + cosf(q) * 47, 428 + sinf(q) * 12, 6, WOOD, .6f, 14.f - i); }
	}
	bar(470, 318, 690, broken ? 292 : 330, 11, WOOD, .5f, 60);
	bar(470, 330, 672, broken ? 318 : 346, 10, DARK, .5f, 58);
	// дальние колёса
	{ auto p = P(170, 372); s.shape(oval(p.first, p.second, 40, 54), DARK, 70, [](F, F) { return .2f; }); }
	if (!broken) s.shape(oval(440, 372, 40, 54), DARK, 70, [](F, F) { return .2f; });
	// тент: полотно на дугах, сверху светлее, к борту темнее
	Ln top = curve({{66, 262}, {70, 160}, {104, 92}, {160, 66}, {300, 74}, {440, 62}, {498, 88}, {530, 160}, {532, 262}}, true, 8);
	s.shape(T(top), CANVAS, 40, [=](F X, F Y) {
		F u = (X - 66) / 466, v = (Y - 62) / 200;
		F sag = .5f + .5f * cosf(u * 3 * 6.2832f);                       // провисает между дугами
		return 1.0f - v * .52f - (1 - sag) * .10f - sm(.80f, 1, u) * .1f + (fb(X * .02f, Y * .012f, 3, 5) - .5f) * .22f;
	}, 2.5f, 3, .15f, 1);
	for (int i = 1; i < 3; i++) { F x = 66 + 466 * i / 3.f; s.pen(T(curve({{x - 7, 256}, {x - 9, 160}, {x - 3, 100}, {x + 4, 72}}, false)), 2, .8f, i); }
	for (int i = 0; i < 9; i++) { F x = 92 + i * 50 + (i * 37 % 13); s.pen(T({{x, 258}, {x + 3, 236}, {x + 2, 214.f - i * 13 % 21}}), 1.4f, .7f, i); }
	// задник с тёмным проёмом, внутри мешки
	s.shape(T(curve({{498, 88}, {530, 104}, {554, 170}, {556, 262}, {526, 262}, {520, 160}}, true, 8)), CANVAS, 34, [](F X, F Y) { return .52f - (Y - 90) / 170 * .22f; }, 1.5f, 7);
	s.shape(T(curve({{520, 128}, {538, 136}, {546, 190}, {546, 256}, {524, 256}, {520, 190}}, true, 8)), HOLE, 28, [](F, F) { return .16f; });
	// борт из досок
	s.shape(T({{52, 258}, {566, 258}, {548, 322}, {74, 322}}), WOOD, 26, [](F X, F Y) { return .70f - (Y - 258) / 64 * .24f - (X - 52) / 514 * .10f + (vn(X * .012f, floorf((Y - 258) / 21.4f) * 5, 3) - .5f) * .25f; }, 1.5f, 9, 1, 0);
	for (int i = 1; i < 3; i++) s.pen(T({{60.f + i * 7, 258.f + i * 21.4f}, {300, 259.f + i * 21.4f}, {562.f - i * 6, 258.f + i * 21.4f}}), 1.9f, .85f, i + 20);
	for (int i = 0; i < 5; i++) { F x = 92 + i * 108; bar(x, 252, x + (x > 300 ? -4 : 4), 326, 11, DARK, .56f, 20); }
	bar(60, 330, 556, 330, 14, DARK, .46f, 22);
	if (!broken) bar(196, 340, 440, 340, 9, DARK, .36f, 21);
	auto p = P(140, 384);
	wheel(s, p.first, p.second, 66, 12);
	if (!broken) wheel(s, 470, 384, 66, 12);
	else { bar(452, 338, 520, 352, 12, DARK, .5f, 10); s.flat({{520, 392}, {548, 384}, {540, 402}, {556, 410}, {528, 412}}, WOOD, .7f, 9, 2, 3); }
	save(s, name, {3.2f, 1.4f, .36f, 8, 20, .45f});
}

static void oak(const string& name, vector<C> leaf, int seed) {
	Pic s(720, 760);
	Rng g(seed);
	C bark = hex(0x8a6a4c);
	auto side = [](F X, F) { return .62f - (X - 350) / 90 * .34f; };
	s.shape(curve({{300, 744}, {326, 700}, {336, 600}, {316, 500}, {250, 420}, {262, 408}, {344, 470}, {350, 380}, {372, 380}, {378, 474}, {470, 400}, {484, 412}, {404, 516}, {392, 610}, {408, 704}, {440, 744}, {392, 730}, {368, 750}, {340, 732}}, true, 7), bark, 60, side, 4, seed, .1f, 1);
	for (int i = 0; i < 12; i++) { F x = 336 + g.f() * 56, y = 520 + g.f() * 160; s.pen({{x, y}, {x + 3, y + 26}, {x - 2, y + 30 + g.f() * 40}}, 1.7f, .75f, i); }
	F b[17][3] = {{170, 420, 92}, {550, 410, 96}, {360, 440, 90}, {110, 320, 88}, {610, 310, 86}, {250, 370, 96}, {470, 370, 98}, {180, 230, 96}, {550, 220, 96}, {360, 320, 104}, {280, 200, 100}, {450, 190, 100}, {240, 130, 78}, {490, 118, 76}, {365, 100, 92}, {330, 240, 86}, {430, 270, 84}};
	for (int i = 0; i < 17; i++) s.puff(b[i][0] + (g.f() - .5f) * 22, b[i][1] + (g.f() - .5f) * 22, b[i][2] * g.r(.92f, 1.12f), b[i][2] * .84f, leaf[i % leaf.size()], 52.f - i * 6, seed * 40 + i, .62f, i > 8 ? .10f : -.04f);
	save(s, name, {3.2f, 1.4f, .40f, 9, 18, .5f});
}

static void birch(const string& name, C leaf, int seed) {
	Pic s(460, 760);
	Rng g(seed);
	for (int k = 0; k < 2; k++) {
		F x = k ? 270 : 206, l = k ? 26 : -14, h = k ? 520 : 600;
		s.shape(curve({{x - 15, 748}, {x - 10 + l * .3f, 748 - h * .4f}, {x - 6 + l, 748 - h}, {x + 6 + l, 748 - h}, {x + 11 + l * .3f, 748 - h * .4f}, {x + 17, 748}}, true, 6), hex(0xf4efe4), 60 - k * 10, [=](F X, F) { return .92f - (X - x) / 15 * .26f; }, 1.5f, seed + k);
		for (int i = 0; i < 15; i++) { F y = 736 - i * h / 17, w = g.r(6, 17); s.pen({{x + l * .3f * i / 8 - 8 + g.f() * 6, y}, {x + l * .3f * i / 8 - 8 + w, y - 2}}, 3.6f, .85f, i); }
	}
	F b[13][3] = {{120, 380, 66}, {330, 370, 70}, {230, 400, 60}, {90, 280, 62}, {360, 270, 66}, {180, 300, 74}, {280, 300, 72}, {130, 180, 66}, {320, 170, 64}, {220, 210, 78}, {180, 100, 58}, {270, 90, 56}, {225, 130, 60}};
	for (int i = 0; i < 13; i++) s.puff(b[i][0] + (g.f() - .5f) * 26, b[i][1] + (g.f() - .5f) * 22, b[i][2] * g.r(.8f, 1.05f), b[i][2] * .74f, mix(leaf, hex(0xf0ecc8), g.f() * .3f), 40.f - i * 6, seed * 30 + i, .85f, .12f);
	save(s, name, {2.8f, 1.3f, .36f, 9, 16, .5f});
}

// Шатёр с откинутым пологом, растяжки к колышкам
static void tent(const string& name, C cloth) {
	Pic s(620, 430);
	s.shape({{300, 62}, {476, 400}, {596, 366}, {410, 96}}, cloth, 50, [](F X, F Y) { return .36f - (X - 300) / 290 * .10f + (fb(X * .012f, Y * .03f, 3, 4) - .5f) * .2f; }, 3, 1, .6f, 1);
	s.shape({{300, 58}, {76, 392}, {476, 400}}, cloth, 40, [](F X, F Y) { return .86f - (Y - 60) / 340 * .22f - (X - 76) / 400 * .16f + (fb(X * .03f, Y * .008f, 3, 6) - .5f) * .26f; }, 3, 2, .3f, 1);
	s.shape({{298, 108}, {214, 396}, {352, 398}}, HOLE, 30, [](F X, F Y) { return .12f + (Y - 108) / 290 * .10f; }, 2, 3);
	s.shape(curve({{298, 106}, {212, 398}, {176, 394}, {196, 330}, {250, 220}}, true, 7), cloth, 22, [](F X, F Y) { return .94f - (X - 176) / 120 * .34f; }, 2, 4);
	s.shape(curve({{300, 106}, {356, 398}, {396, 396}, {372, 330}, {326, 200}}, true, 7), cloth, 22, [](F X, F Y) { return .62f - (X - 300) / 96 * .22f; }, 2, 5);
	s.plank(299, 66, 303, 22, 9, DARK, .5f, 12);
	s.plank(408, 100, 414, 62, 8, DARK, .4f, 55);
	for (int i = 0; i < 6; i++) { F u = i / 5.f; s.pen({{296 - u * 30, 90.f + i * 8}, {250 - u * 90, 240}, {200 - u * 100, 386}}, 1.4f, .55f, i); }
	s.pen(curve({{84, 380}, {52, 400}, {22, 418}}, false), 2.4f); s.pen(curve({{300, 40}, {180, 200}, {30, 414}}, false), 1.7f, .7f); s.pen(curve({{588, 370}, {606, 392}}, false), 2.4f);
	s.plank(18, 396, 26, 424, 8, DARK, .5f, 10); s.plank(602, 378, 608, 404, 8, DARK, .5f, 10);
	save(s, name, {3.2f, 1.4f, .42f, 8, 22, .45f});
}

int main(int n, char** v) {
	string only = n > 1 ? v[1] : "";
	auto want = [&](const string& k) { return only == "" || only == k; };
	if (want("wagon")) wagon("wagon", false);
	if (want("wagon_broken")) wagon("wagon_broken", true);
	if (want("oak0")) oak("oak0", {hex(0x8fa552), hex(0x7f9a4c), hex(0x9cad5c)}, 3);
	if (want("oak1")) oak("oak1", {hex(0xb9a04a), hex(0xc58f45), hex(0xa99c4c)}, 5);
	if (want("birch0")) birch("birch0", hex(0xcbd2a4), 7);
	if (want("tent0")) tent("tent0", hex(0xd2ab6c));
	if (want("tent1")) tent("tent1", hex(0x8fa3ad));
	if (want("log")) {
		Pic s(360, 130);
		s.shape(curve({{30, 40}, {180, 34}, {324, 44}, {330, 104}, {180, 112}, {30, 106}}, true, 7), hex(0x9a7048), 20, [](F, F Y) { return .86f - (Y - 36) / 74 * .66f; }, 3, 1, 1, 0);
		for (int i = 0; i < 9; i++) s.pen({{60.f + i * 27, 54.f + i * 17 % 40}, {84.f + i * 27, 52.f + i * 17 % 40}, {106.f + i * 27, 55.f + i * 17 % 40}}, 1.7f, .7f, i);
		s.shape(oval(32, 73, 19, 34), hex(0xe0c08a), 12, [](F, F) { return .8f; }); s.shape(oval(32, 73, 11, 21), hex(0xcaa468), 11, [](F, F) { return .74f; }); s.pen(oval(32, 73, 11, 21), 1.4f, .7f);
		save(s, "log", {3, 1.4f, .38f, 8, 18, .4f});
	}
	if (want("hearth")) {      // камни кругом и поленья; пламя рисует игра
		Pic s(300, 150);
		Rng g(5);
		for (int i = 0; i < 6; i++) { F a = 3.4f + i * .5f; s.puff(150 + cosf(a) * 104, 78 + sinf(a) * 30, 22, 17, STONE, 60, i, .3f); }
		s.shape(oval(150, 82, 84, 26), hex(0x4a3d34), 50, [](F X, F) { return .22f + fabsf(X - 150) / 84 * .2f; });
		for (int i = 0; i < 5; i++) { F a = .5f + i * .52f; s.plank(150 - cosf(a) * 78, 88 + sinf(a) * 12, 150 + cosf(a) * 60, 74 - sinf(a) * 26, 14, i % 2 ? DARK : hex(0x5a4030), .42f, 40.f - i * 6); }
		for (int i = 0; i < 6; i++) { F a = .15f + i * .57f; s.puff(150 + cosf(a) * 108, 84 + sinf(a) * 30, 24, 18, STONE, 10 - i % 2 * 6, i + 9, .3f); }
		save(s, "hearth", {2.8f, 1.3f, .36f, 8, 14, .4f});
	}
	if (want("kettle")) {
		Pic s(240, 330);
		s.plank(120, 34, 34, 318, 9, WOOD, .6f, 50); s.plank(122, 30, 146, 306, 9, DARK, .4f, 58); s.plank(116, 34, 214, 320, 9, WOOD, .5f, 44);
		s.pen({{120, 44}, {121, 100}, {120, 150}}, 2.4f);
		s.shape(curve({{78, 176}, {72, 214}, {92, 250}, {122, 258}, {152, 250}, {170, 214}, {164, 176}}, true, 7), IRON, 20, [](F X, F Y) { return .50f - (X - 120) / 50 * .30f; }, 1.5f, 3);
		s.shape(oval(121, 176, 47, 12), HOLE, 12, [](F, F) { return .2f; });
		s.pen(curve({{76, 176}, {90, 150}, {121, 140}, {152, 150}, {167, 176}}, false), 2.4f);
		save(s, "kettle", {3, 1.4f, .4f, 7, 16, .4f});
	}
	if (want("packs")) {       // котомки, скатанные одеяла
		Pic s(330, 200);
		s.shape(oval(236, 150, 74, 34), hex(0x7f93a0), 40, [](F X, F Y) { return .62f - (Y - 150) / 34 * .34f; }, 2, 1);
		s.shape(oval(178, 150, 21, 33), hex(0xb9c4c4), 30, [](F, F) { return .74f; }); s.pen(oval(178, 150, 12, 20), 1.5f); s.pen(oval(178, 150, 5, 9), 1.4f);
		s.shape(curve({{40, 180}, {34, 110}, {58, 66}, {112, 58}, {150, 92}, {158, 180}}, true, 7), hex(0x9c6b40), 24, [](F X, F Y) { return .74f - (X - 40) / 118 * .46f; }, 2, 2);
		s.shape(curve({{42, 104}, {64, 62}, {116, 56}, {150, 94}, {140, 126}, {96, 136}, {54, 128}}, true, 7), hex(0xb07a48), 16, [](F X, F Y) { return .80f - (X - 40) / 118 * .4f; }, 2, 3);
		s.flat({{90, 122}, {104, 122}, {104, 150}, {90, 150}}, hex(0xd9b65c), .8f, 8);
		s.plank(210, 118, 214, 184, 6, DARK, .4f, 20); s.plank(262, 118, 266, 184, 6, DARK, .4f, 20);
		save(s, "packs", {2.9f, 1.3f, .38f, 7, 16, .4f});
	}
	if (want("salt")) {        // рассыпанный груз
		Pic s(520, 190);
		s.shape(curve({{170, 176}, {214, 138}, {262, 118}, {316, 132}, {372, 168}, {400, 180}, {280, 186}}, true, 7), hex(0xf6f2ea), 40, [](F X, F Y) { return .90f - (X - 270) / 130 * .26f; }, 5, 1);
		sack(s, 110, 180, 110, 124, 26, 2); sack(s, 420, 184, 96, 92, 24, 5, hex(0xcdb88a)); crate(s, 206, 178, 84, 62, 40, 30);
		s.shape(curve({{136, 184}, {190, 168}, {236, 172}, {262, 184}}, true, 7), hex(0xf6f2ea), 10, [](F, F) { return .86f; }, 3, 8);
		save(s, "salt", {2.9f, 1.3f, .38f, 7, 16, .4f});
	}
	for (int k = 0; k < 2; k++) if (want("cloud" + to_string(k))) {
		Pic s(680, 280);
		Rng g(31 + k * 7);
		for (int i = 0; i < 15; i++) {
			F u = (i + .5f) / 15, b = sinf(u * 3.1416f), r = 38 + b * 54 * g.r(.75f, 1.2f);
			s.puff(56 + u * 568, 226 - b * 70 * g.r(.3f, 1.15f), r, r * .62f, hex(0xf2ece0), 60.f - (i % 4) * 3, k * 30 + i, .5f, .26f);
		}
		Ref& R = s.R;
		V m = R.m;
		blur(R.L, R.W, R.H, 4); blur(m, R.W, R.H, 6);
		for (size_t i = 0; i < m.size(); i++) { if (R.m[i] < .5f) { R.c[i] = hex(0xf2ece0); R.L[i] = .62f; } R.m[i] = sm(.42f, .66f, m[i]); R.snow[i] = .85f; }
		save(s, "cloud" + to_string(k), {0, 0, .3f, 8, 14, .6f});
	}
	if (want("puff")) {        // клуб дыма
		Pic s(220, 200);
		F b[5][3] = {{110, 110, 74}, {70, 126, 46}, {152, 122, 48}, {92, 76, 50}, {138, 80, 46}};
		for (int i = 0; i < 5; i++) s.puff(b[i][0], b[i][1], b[i][2], b[i][2] * .86f, hex(0xd8d2c8), 40.f - i * 3, 400 + i, .6f, .16f);
		save(s, "puff", {1.5f, 0, .3f, 8, 14, .5f});
	}
	if (want("bush")) {
		Pic s(380, 230);
		Rng g(9);
		F b[8][3] = {{80, 160, 56}, {300, 160, 58}, {190, 150, 66}, {120, 110, 52}, {260, 108, 54}, {190, 84, 56}, {70, 190, 40}, {310, 190, 42}};
		for (int i = 0; i < 8; i++) s.puff(b[i][0], b[i][1], b[i][2], b[i][2] * .8f, i % 3 ? hex(0x8b9d56) : hex(0x9aa65c), 40.f - i * 5, 300 + i, .7f, .04f);
		save(s, "bush", {2.8f, 1.3f, .38f, 8, 16, .5f});
	}
	if (want("deadtree")) {
		Pic s(420, 560);
		C w = hex(0x9a8672);
		auto side = [](F X, F) { return .60f - (X - 210) / 120 * .3f; };
		s.shape(curve({{170, 548}, {190, 480}, {186, 360}, {150, 270}, {80, 200}, {92, 190}, {170, 238}, {176, 130}, {150, 50}, {164, 46}, {204, 140}, {212, 250}, {290, 170}, {330, 80}, {342, 86}, {312, 190}, {232, 320}, {226, 470}, {252, 548}, {212, 536}}, true, 7), w, 30, side, 3, 4, .1f, 1);
		for (int i = 0; i < 9; i++) s.pen({{192.f + i * 23 % 34, 290.f + i * 24}, {196.f + i * 23 % 34, 320.f + i * 24}, {190.f + i * 23 % 34, 350.f + i * 22}}, 1.8f, .8f, i);
		s.pen(curve({{84, 196}, {60, 160}, {54, 120}}, false), 4); s.pen(curve({{330, 90}, {352, 60}, {390, 44}}, false), 4); s.pen(curve({{300, 160}, {350, 150}, {380, 126}}, false), 3.4f); s.pen(curve({{156, 60}, {130, 30}, {120, 12}}, false), 3.4f);
		save(s, "deadtree", {3, 1.4f, .4f, 8, 18, .4f});
	}
}
