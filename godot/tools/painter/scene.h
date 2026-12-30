// Общее для картин сцен: формы со своей светотенью, гладкие контуры, штрихи травы поверх рисунка
#pragma once
#include "props.h"
#include <functional>

typedef function<F(F, F)> Shade;      // свет в точке: 0 тень, 1 свет

struct Pic : Sc {
	Ink extra;                         // штрихи, которых нет в форме: трава, доски, складки
	Pic(int w, int h) : Sc(w, h), extra(w, h) {}

	void shape(const Ln& p, C c, F z, Shade light, F jag = 0, int sd = 0, F dx = 0, F dy = 1) {
		Ref& R = this->R;
		F x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9;
		for (auto& q : p) { x0 = min(x0, q.first); x1 = max(x1, q.first); y0 = min(y0, q.second); y1 = max(y1, q.second); }
		F l = hypotf(dx, dy);
		for (int y = max(0, (int)(y0 - jag - 1)); y < min(R.H, (int)(y1 + jag + 2)); y++)
			for (int x = max(0, (int)(x0 - jag - 1)); x < min(R.W, (int)(x1 + jag + 2)); x++) {
				F X = x + (jag ? (fb(x * .05f, y * .05f, 3, sd) - .5f) * 2 * jag : 0), Y = y + (jag ? (fb(x * .05f, y * .05f, 3, sd + 3) - .5f) * 2 * jag : 0);
				bool in = false;
				for (size_t i = 0, j = p.size() - 1; i < p.size(); j = i++)
					if ((p[i].second > Y) != (p[j].second > Y) && X < (p[j].first - p[i].first) * (Y - p[i].second) / (p[j].second - p[i].second) + p[i].first) in = !in;
				if (!in) continue;
				int q = y * R.W + x;
				R.m[q] = 1; R.c[q] = c; R.L[q] = cl(light(x, y)); R.z[q] = z; R.h[q] = 1; R.dx[q] = dx / l; R.dy[q] = dy / l;
				extra.a[q] = 0;
			}
	}
	void flat(const Ln& p, C c, F light, F z, F jag = 0, int sd = 0) { shape(p, c, z, [=](F x, F y) { return light + (vn(x * .05f, y * .05f, sd + 5) - .5f) * .10f; }, jag, sd); }
	void plank(F x0, F y0, F x1, F y1, F w, C c, F light, F z) {
		F dx = x1 - x0, dy = y1 - y0, l = hypotf(dx, dy) + 1e-5f, nx = -dy / l * w / 2, ny = dx / l * w / 2;
		flat({{x0 + nx, y0 + ny}, {x1 + nx, y1 + ny}, {x1 - nx, y1 - ny}, {x0 - nx, y0 - ny}}, c, light, z);
	}
	void pen(const Ln& p, F w, F s = .85f, int sd = 1) { extra.line(p, w, s, sd); }
	void puff(F cx, F cy, F r, F ry, C c, F z, int sd, F rag = .5f, F lift = 0) {
		Ref& R = this->R;
		F m = 1 + rag * .6f;
		for (int y = max(0, (int)(cy - ry * m)); y < min(R.H, (int)(cy + ry * m) + 1); y++)
			for (int x = max(0, (int)(cx - r * m)); x < min(R.W, (int)(cx + r * m) + 1); x++) {
				F u = (x - cx) / r, v = (y - cy) / ry, d = hypotf(u, v) + (fb(x * .045f, y * .045f, 4, sd) - .5f) * rag;
				if (d > 1) continue;
				int q = y * R.W + x;
				F nz = sqrtf(max(0.f, 1 - u * u - v * v)), l = hypotf(u, v) + .01f;
				R.m[q] = 1; R.c[q] = c; R.z[q] = z; R.h[q] = 1;
				R.L[q] = cl(.42f + lift + (-u * .36f - v * .46f + nz * .12f) + (fb(x * .07f, y * .07f, 2, sd + 9) - .5f) * .34f);
				R.dx[q] = -v / l * .8f + .3f; R.dy[q] = u / l * .8f + .3f;
				extra.a[q] = 0;
			}
	}
};

// Гладкая линия через точки. closed — замкнуть
static Ln curve(const Ln& p, bool closed = true, int n = 9) {
	Ln o;
	int N = p.size(), last = closed ? N : N - 1;
	auto at = [&](int i) { return closed ? p[(i % N + N) % N] : p[min(max(i, 0), N - 1)]; };
	for (int i = 0; i < last; i++) {
		auto a = at(i - 1), b = at(i), c = at(i + 1), d = at(i + 2);
		for (int k = 0; k < n; k++) {
			F t = k / (F)n, t2 = t * t, t3 = t2 * t;
			auto f = [&](F A, F B, F Q, F D) { return .5f * (2 * B + (Q - A) * t + (2 * A - 5 * B + 4 * Q - D) * t2 + (3 * B - A - 3 * Q + D) * t3); };
			o.push_back({f(a.first, b.first, c.first, d.first), f(a.second, b.second, c.second, d.second)});
		}
	}
	if (!closed) o.push_back(p.back());
	return o;
}
static Ln oval(F cx, F cy, F rx, F ry, int n = 30) { Ln p; for (int i = 0; i < n; i++) { F a = i * 6.2832f / n; p.push_back({cx + cosf(a) * rx, cy + sinf(a) * ry}); } return p; }

struct Look { F outline = 3; F hatch = 1.5f; F hatch_from = .42f; F hatch_step = 7; F hatch_len = 20; F loose = .5f; };
static void save(Pic& s, const string& name, Look k = Look()) {
	Ref& R = s.R;
	Ink I(R.W, R.H);
	if (k.outline > 0) contour(I, R, 5, k.outline, 3);
	if (k.hatch > 0) hatch(I, R, k.hatch_step, k.hatch_len, k.hatch, k.hatch_from, .8f, 5);
	for (size_t i = 0; i < I.a.size(); i++) I.a[i] = max(I.a[i], s.extra.a[i]);
	Img o(R.W, R.H);
	wash(o, R, 3, k.loose);
	inkOver(o, I, hex(0x2c1e18));
	o.save("out/" + name + ".pam");
	printf("%s %d %d\n", name.c_str(), R.W, R.H);
}
