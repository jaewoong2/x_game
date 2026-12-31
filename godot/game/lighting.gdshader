shader_type canvas_item;

// 무대 원화에 조명을 비추고 바닥을 출렁이게 한다. 출연자와 음식은 건드리지 않아 어두워져도 또렷하다.
// 벽, 바닥, 앞턱, 배경 소품은 lighting.gd의 표시색으로 구분한다. 표시색은 화면에 나오지 않는다.
const float WALL = 1.0;
const float FLOOR = 2.0;
const float LEDGE = 3.0;
const float PROP = 4.0;
const float GREY = 5.0;             // 컷인실의 흑백 정지 자세
const vec3 CONTROL_ROOM = vec3(0.17, 0.185, 0.29);   // 부조정실 벽의 남색
const vec3 DESK = vec3(0.98, 1.0, 1.24);            // 부조정실 책상보
const vec3 NIGHT = vec3(0.34, 0.36, 0.64);   // 밤 방송국 남색을 원화에 곱한다
const vec3 WARM = vec3(1.0, 0.90, 0.70);
const vec3 GOLD = vec3(1.0, 0.80, 0.40);

uniform vec2 area = vec2(420.0, 800.0);
uniform float edge = 256.0;          // 벽이 끝나는 높이
uniform float table = 300.0;         // 앞턱이 끝나고 바닥이 시작하는 높이
uniform vec2 star = vec2(210.0, 520.0);
uniform vec2 lead = vec2(210.0, 200.0);
uniform float show = 0.0;            // 본방에서만 차례 조명을 켠다
uniform float turn = 0.0;            // 0 시범, 1 내 차례
uniform float night = 0.0;           // 피버
uniform float gold = 0.0;            // 황금시간대
uniform float late = 0.0;            // 심야 편성
uniform float spread = 3000.0;       // 밤이 주인공에서부터 퍼져 나간 거리
uniform float ring = 3000.0;         // 단계가 오를 때 퍼지는 빛의 테
uniform float dip = 0.0;             // 콤보가 끊겨 조명이 나간 순간
uniform float studio = 0.0;
uniform float beat = 0.0;
uniform float pulse = 0.0;
uniform float bounce = 0.0;          // 벽이 박자에 맞춰 늘어나는 비율
uniform vec4 ripple = vec4(210.0, 520.0, 9.0, 0.0);   // 자리, 지난 초, 세기

varying vec2 spot;
varying flat float part;

void vertex() {
	spot = VERTEX;
	part = 0.0;
	if (COLOR.r == 0.0) {
		if (COLOR.g == 0.0 && COLOR.b == 1.0) { part = WALL; }
		if (COLOR.g == 1.0 && COLOR.b == 0.0) { part = FLOOR; }
		if (COLOR.g == 1.0 && COLOR.b == 1.0) { part = LEDGE; }
	} else if (COLOR.r == 1.0 && COLOR.g == 0.0 && COLOR.b == 0.0) {
		part = PROP;
	} else if (COLOR.r == 1.0 && COLOR.g == 0.0 && COLOR.b == 1.0) {
		part = GREY;
	}
	if (part > 0.0) { COLOR.rgb = vec3(1.0); }
}

float beam(vec2 at, vec2 from, vec2 to) {
	vec2 dir = normalize(to - from);
	vec2 d = at - from;
	float along = dot(d, dir);
	float across = abs(d.x * dir.y - d.y * dir.x);
	float wide = 12.0 + along * 0.17;
	return smoothstep(wide, wide * 0.6, across) * step(0.0, along);
}

void fragment() {
	if (part == GREY) {
		COLOR.rgb = vec3(dot(COLOR.rgb, vec3(0.299, 0.587, 0.114)));
	} else if (part > 0.5) {
		vec2 move = vec2(0.0);
		if (part == WALL) {
			move.y = (edge - spot.y) * bounce;
		} else if (part == FLOOR && ripple.w > 0.0) {
			// 식탁보와 얼음판이 맞은 자리에서 물결처럼 한 번 출렁인다.
			vec2 d = (spot - ripple.xy) * vec2(1.0, 1.8);
			float r = max(length(d), 1.0);
			float x = (r - ripple.z * 760.0) / 62.0;
			float inside = smoothstep(0.0, 40.0, spot.x) * smoothstep(0.0, 40.0, area.x - spot.x)
				* smoothstep(table, table + 36.0, spot.y) * smoothstep(0.0, 40.0, area.y - spot.y);
			move = d / r * sin(x * 2.4) * exp(-x * x) * exp(-ripple.z * 2.6) * 15.0 * ripple.w * inside;
		}
		// 원화 좌표로 바꾸는 비율. 그림마다 크기가 달라 화면에서 바로 잰다.
		vec2 per = vec2(dFdx(UV.x) / dFdx(spot.x), dFdy(UV.y) / dFdy(spot.y));
		vec4 art = texture(TEXTURE, UV + move * per);
		vec3 paint = art.rgb;
		if (studio > 0.5) {
			paint = part == WALL ? CONTROL_ROOM : min(paint * DESK, vec3(1.0));
		}
		// 물마루는 밝고 골은 어둡다.
		float relief = part == FLOOR ? 1.0 + 0.016 * (move.x + move.y) : 1.0;

		float far = distance(spot, star);
		float dark = night * smoothstep(spread, spread - 90.0, far);
		// 심야 편성은 가장자리만 어둡게 하고 주인공 둘레에는 스탠드 불빛을 남긴다.
		float lamp = part == PROP ? 0.4 : 1.0 - smoothstep(0.35, 1.25, length((spot - (part == WALL ? lead : star)) / vec2(250.0, 260.0)));
		vec3 light = mix(vec3(1.0), NIGHT, dark) * mix(vec3(1.0), mix(vec3(0.62, 0.60, 0.86), vec3(1.0, 0.97, 0.92), lamp), late * (1.0 - dark));
		vec3 warm = mix(WARM, GOLD, gold);

		if (part == PROP) {
			light += dark * warm * 0.16;
		} else {
			// 낮에는 원화의 밝은 색을 지키고 차례만 살짝 알린다. 시범에는 뒤쪽 출연자를, 내 차례에는 앞쪽 주인공을 비춘다.
			float mine = part == WALL ? 1.0 - turn : turn;
			vec2 q = (spot - star) / vec2(212.0, 236.0);
			float pool = 1.0 - smoothstep(0.62, 1.0, length(q));
			vec2 w = (spot - lead) / mix(vec2(96.0, 104.0), vec2(250.0, 150.0), studio);
			float halo = 1.0 - smoothstep(0.55, 1.0, length(w));
			float lit = part == WALL ? halo : pool;
			light *= 1.0 - show * (1.0 - dark) * 0.045 * (1.0 - mine);
			light += dark * warm * lit * mix(0.34, (part == WALL ? 0.50 : 0.72) + 0.08 * pulse, mine);
			if (part == WALL && dark > 0.0) {
				float sway = 46.0 * sin(beat * PI * 0.5);
				vec2 aim = mix(lead, vec2(210.0, edge + 70.0), turn);
				float rays = beam(spot, vec2(24.0, -30.0), aim + vec2(sway, 0.0)) + beam(spot, vec2(396.0, -30.0), aim - vec2(sway, 0.0));
				light += dark * warm * rays * (0.20 + 0.16 * gold + 0.10 * pulse);
				// 짙은 벽은 원화 색을 밝혀도 티가 나지 않아 빛줄기를 직접 더한다.
				paint += studio * dark * warm * rays * (0.22 + 0.10 * pulse);
			}
			if (gold > 0.0 && part != LEDGE) {
				// 미러볼 빛은 바닥에서 원근을 따라 눕고, 두 박에 한 칸씩 흐른다.
				float depth = max(spot.y - table, 0.0) + 46.0;
				vec2 cell = part == WALL ? vec2(spot.x / 62.0 + beat * 0.5, spot.y / 62.0)
					: vec2((spot.x - 210.0) / depth * 1.7 - beat * 0.5, log(depth) * 2.7);
				cell.x += 0.5 * mod(floor(cell.y), 2.0);
				vec2 c = fract(cell) - 0.5;
				float seed = fract(sin(dot(floor(cell), vec2(12.9, 78.2))) * 437.5);
				float dot_light = smoothstep(0.30, 0.16, length(c)) * step(0.35, seed)
					* (part == WALL ? 1.0 : smoothstep(6.0, 60.0, spot.y - table));
				light += dark * gold * warm * dot_light * 0.36 * (1.0 - 0.7 * lit);
			}
		}
		light += warm * 0.38 * exp(-pow((far - ring) / 34.0, 2.0));
		COLOR = vec4(min(paint * light * relief * (1.0 - 0.55 * dip), vec3(1.0)), art.a * COLOR.a);
	}
}
