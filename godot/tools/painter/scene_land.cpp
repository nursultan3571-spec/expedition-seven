// Земля и дали для картин сцен. Единица сцены — 1.25 точки рисунка. Верхний край полосы земли — горизонт.
#include "scene.h"

struct Soil { string name; C a, b, spot, road; F road_at, road_half; F tuft; C stone; F stones; int seed; };

static void tuft(Pic& s, F x, F y, F size, Rng& g, bool needles = false) {
	int n = 3 + g.f() * 3;
	for (int i = 0; i < n; i++) {
		F lean = (i - (n - 1) * .5f) * size * .26f + (g.f() - .5f) * size * .2f, h = size * g.r(.6f, 1.1f) * (needles ? .5f : 1);
		s.pen({{x + lean * .25f, y}, {x + lean * .5f, y - h * .55f}, {x + lean, y - h}}, .9f + size * .05f, .62f, (int)(x + i * 7));
	}
}

static void strip(const Soil& k) {
	const int W = 3000, H = 720;
	Pic s(W, H);
	Ref& R = s.R;
	auto top = [&](F x) { return 26 + (fb(x * .0016f, 1, 3, k.seed) - .5f) * 26; };
	auto mid = [&](F x) { return k.road_at + (vn(x * .0021f, 3, k.seed) - .5f) * 46 + (vn(x * .009f, 5, k.seed) - .5f) * 8; };
	for (int x = 0; x < W; x++) {
		F t = top(x), m = mid(x);
		for (int y = max(0, (int)t); y < H; y++) {
			F d = (y - t) / (H - t), p = .10f + d * .9f, X = (x - W * .5f) / p, Z = 1 / p;      // как на ровной земле: пятна вдали плоские
			int q = y * W + x;
			F n = fb(X * .0028f + 50, Z * 7, 4, k.seed + 1), n2 = fb(X * .0085f + 9, Z * 17, 3, k.seed + 2);
			C c = mix(k.a, k.b, sm(.36f, .62f, n));
			c = mix(c, k.spot, sm(.60f, .70f, n2) * .8f);
			F L = .80f - sm(.56f, .72f, n2) * .28f - sm(.5f, .75f, fb(X * .0018f, Z * 5, 3, k.seed + 3)) * .22f;
			F half = k.road_half * (.92f + .25f * vn(x * .012f, 8, k.seed)) + (fb(x * .03f, y * .03f, 3, k.seed + 6) - .5f) * 22, r = fabsf(y - m) / max(half, 1.f);
			if (k.road_half > 0 && r < 1) {
				F e = sm(1, .86f, r);
				c = mix(c, k.road, e);
				F rut = max(sm(.12f, .04f, fabsf(r - .46f)), 0.f) * (.55f + .6f * vn(x * .013f, y > m ? 1 : 2, k.seed));
				L = mix(L, .90f - rut * .42f - sm(.55f, .7f, fb(x * .012f, y * .05f, 3, k.seed + 8)) * .18f, e);
			}
			R.m[q] = 1; R.c[q] = c; R.L[q] = cl(L); R.z[q] = 0; R.h[q] = 1; R.dx[q] = 1; R.dy[q] = .06f;
		}
	}
	Rng g(k.seed);
	// кромка дороги пером, рваная
	if (k.road_half > 0)
		for (int side = -1; side <= 1; side += 2)
			for (F x = 0; x < W;) {
				F len = g.r(40, 190);
				Ln p;
				for (F u = 0; u < len && x + u < W; u += 8) { F X = x + u; p.push_back({X, mid(X) + side * k.road_half * (.92f + .25f * vn(X * .012f, 8, k.seed)) + (fb(X * .03f, (mid(X) + side * k.road_half) * .03f, 3, k.seed + 6) - .5f) * 22}); }
				if (p.size() > 3) s.pen(p, 2.1f, .75f, (int)x);
				x += len + g.r(10, 90);
			}
	for (int i = 0; i < 1500 * k.tuft; i++) {
		F d = powf(g.f(), 1.5f), x = g.f() * W, y = top(x) + 10 + d * (H - 60);
		if (fabsf(y - mid(x)) < k.road_half * 1.02f && k.road_half > 0) continue;
		if (fb(x * .006f, y * .012f, 2, k.seed + 12) < .47f) continue;
		tuft(s, x, y, 5 + 24 * d, g);
	}
	for (int i = 0; i < 60 * k.stones; i++) {
		F d = powf(g.f(), 1.2f), x = g.f() * W, y = top(x) + 16 + d * (H - 80), r = 3 + 17 * d * g.r(.5f, 1.3f);
		Ln p;
		for (int q = 0; q < 9; q++) { F a = 3.1416f + q / 8.f * 3.1416f; p.push_back({x + cosf(a) * r * g.r(.85f, 1.15f), y + sinf(a) * r * .8f * g.r(.8f, 1.15f)}); }
		s.shape(p, k.stone, -20, [=](F X, F Y) { return .78f - (X - x) / r * .30f + (y - r * .4f - Y) / r * .25f; }, 1.5f, i);
	}
	save(s, "land_" + k.name, {2.6f, 1.2f, .50f, 13, 26, .35f});
}

// Гряды холмов одна за другой: дальние бледнее. field — лоскуты полей, wood — рощи по склонам
static void hills(const string& name, vector<C> tone, F field, F wood, C leaf, int seed) {
	const int W = 3000, H = 380;
	Pic s(W, H);
	Ref& R = s.R;
	int n = tone.size();
	Rng g(seed);
	for (int k = 0; k < n; k++) {
		F base = 90 + k * 74, amp = 120 - k * 14;
		auto top = [&](F x) { return base - (fb(x * .0013f + k * 7, k * 3, 3, seed) - .42f) * amp * 1.5f; };
		for (int x = 0; x < W; x++)
			for (int y = max(0, (int)top(x)); y < H; y++) {
				F t = top(x), d = y - t, sl = (top(x + 4) - top(x - 4)) / 8;
				int q = y * W + x;
				C c = tone[k];
				F L = .74f - sl * .75f - cl(d / 260) * .10f + (fb(x * .008f, y * .02f, 3, seed + k) - .5f) * .26f;
				if (field > 0 && k > 0) {
					F u = x * .0052f + d * .003f, v = d * .021f - x * .0011f;
					int a = floorf(u + k * 5), b = floorf(v);
					F h = hf(a, b, seed + k);
					if (h < field && d > 10 && d < 120) {
						c = mix(c, h < field * .45f ? hex(0xd9bd62) : (h < field * .75f ? hex(0xb7a24c) : hex(0x7f9a4c)), .75f);
						L += .06f - .16f * (sinf((u - a) * 40) > .3f);
					}
				}
				R.m[q] = 1; R.c[q] = c; R.L[q] = cl(L); R.z[q] = 100 - k * 20; R.h[q] = 1; R.dx[q] = 1; R.dy[q] = sl; s.extra.a[q] = 0;
			}
		int trees = wood * (60 + k * 30);
		for (int i = 0; i < trees; i++) {
			F cx = g.f() * W;
			if (fb(cx * .003f, k * 9, 2, seed + 4) < .5f) continue;
			F size = 9 + k * 5, cy = top(cx) + g.f() * 40 + 2;
			for (int j = 0; j < 3; j++) s.puff(cx + (j - 1) * size * .9f, cy - size * (.7f + .4f * (j == 1)), size, size * .9f, mix(leaf, tone[k], .25f), 99.f - k * 20, i * 3 + j, .6f);
		}
	}
	save(s, name, {2.4f, 1.1f, .40f, 9, 16, .4f});
}

// Стена леса: ряды елей или светлых берёз
static void wood(const string& name, bool pine, vector<C> tone, int seed) {
	const int W = 3000, H = 420;
	Pic s(W, H);
	Rng g(seed);
	int n = tone.size();
	for (int k = 0; k < n; k++) {
		F base = H - 90 + k * 34, step = pine ? 30 + k * 13 : 44 + k * 16;
		for (F x = -20; x < W + 20; x += step * g.r(.6f, 1.25f)) {
			F h = (pine ? 150 + k * 62 : 150 + k * 60) * g.r(.72f, 1.18f), w = h * (pine ? .20f : .24f), z = 100.f - k * 20 - g.f() * 17, light = .44f + .30f * g.f();
			C c = mix(tone[k], hex(0x8f9a5c), g.f() * .22f);
			if (pine) {
				Ln p = {{x, base - h}};
				Ln back;
				for (int i = 1; i <= 7; i++) {
					F u = i / 7.f, d = w * u * (i % 2 ? 1.15f : .72f);
					p.push_back({x + d, base - h * (1 - u * .94f)});
					back.push_back({x - d, base - h * (1 - u * .94f)});
				}
				for (int i = back.size() - 1; i >= 0; i--) p.push_back(back[i]);
				s.shape(p, c, z, [=](F X, F Y) { return light - (X - x) / w * .30f + (vn(X * .09f, Y * .09f, seed) - .5f) * .2f; }, 3, (int)x);
			} else {
				s.flat({{x - 3 - k, base}, {x - 2.f, base - h * .8f}, {x + 2.f, base - h * .8f}, {x + 3 + k, base}}, hex(0xf3eee2), .84f, z + 4);
				for (int i = 0; i < 5; i++) s.pen({{x - 3, base - h * (.1f + i * .13f)}, {x + 1.5f, base - h * (.1f + i * .13f) - 1}}, 1.6f, .8f, i);
				for (int i = 0; i < 4; i++) s.puff(x + (g.f() - .5f) * w * 1.5f, base - h * (.62f + i * .10f), w * (1 - i * .14f), w * .72f, c, z - i * .5f, (int)x * 5 + i, .7f, .08f);
			}
		}
		// подножие сплошное, чтобы между стволами не было неба
		Ref& R = s.R;
		for (int x = 0; x < W; x++)
			for (int y = base - 24 - (fb(x * .02f, k, 3, seed + 8) - .3f) * 60; y < H; y++) {
				if (y < 0) continue;
				int q = y * W + x;
				if (R.m[q] > 0 && R.z[q] < 100 - k * 20 && y < base) continue;
				R.m[q] = 1; R.c[q] = mix(tone[k], hex(0x5a5a40), .3f); R.L[q] = .40f + (fb(x * .03f, y * .05f, 3, seed + 3) - .5f) * .3f; R.z[q] = 100 - k * 20; R.h[q] = 1; s.extra.a[q] = 0;
			}
	}
	save(s, name, {2.3f, 1.1f, .34f, 9, 14, .4f});
}

int main(int n, char** v) {
	string only = n > 1 ? v[1] : "";
	auto want = [&](const string& k) { return only == "" || only == k; };
	C st = hex(0xb9ad9b);
	if (want("grass")) strip({"grass", hex(0xa9b566), hex(0xc2bc72), hex(0x8ea152), hex(0xe3cb95), 330, 74, 1, st, .5f, 11});
	if (want("forest")) strip({"forest", hex(0x7f8f58), hex(0x93945a), hex(0x64774a), hex(0xc4a878), 330, 64, .9f, hex(0xa39c8c), .8f, 23});
	if (want("dry")) strip({"dry", hex(0xe0bd7c), hex(0xd6ab66), hex(0xb99656), hex(0xecd3a0), 330, 70, .35f, hex(0xc09a72), 1, 37});
	if (want("stony")) strip({"stony", hex(0xb0aa78), hex(0xbfb08a), hex(0x949464), hex(0xdcc69c), 330, 66, .7f, hex(0xb0a598), 2.4f, 41});
	if (want("pale")) strip({"pale", hex(0xb9c3a4), hex(0xcdceb4), hex(0x9fb096), hex(0xe2dac0), 330, 66, .8f, hex(0xc3c4ba), .8f, 53});
	if (want("hills")) hills("far_fields", {hex(0xa9b98c), hex(0xa7b56c), hex(0x9db05e)}, .42f, 1, hex(0x6f8a4a), 61);
	if (want("moor")) hills("far_moor", {hex(0xa9a78e), hex(0xa09a72), hex(0x9a9466)}, 0, .5f, hex(0x5f7450), 67);
	if (want("dunes")) hills("far_dunes", {hex(0xe0b684), hex(0xe2bd7e), hex(0xdcb06c)}, 0, 0, hex(0xb39a52), 71);
	if (want("pines")) wood("far_pines", true, {hex(0x7f9c84), hex(0x628a68), hex(0x4f7a55)}, 73);
	if (want("birches")) wood("far_birches", false, {hex(0xc4cfbc), hex(0xc9d2b4), hex(0xd4d4ac)}, 79);
}
