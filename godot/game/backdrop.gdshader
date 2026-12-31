shader_type canvas_item;

// "밤 방송국" 메뉴 배경: 단색 남색 대신 스튜디오 벽지 패턴, 천장 스포트라이트, 채널 반사광, TV 선반을 한 번에 그린다.
uniform vec2 board_size = vec2(420.0, 800.0);
uniform vec3 glow_color = vec3(0.95, 0.78, 0.48);
uniform vec2 glow_center = vec2(210.0, 320.0);
uniform float glow_strength = 0.0;
uniform float beat = 0.0;
uniform float shelf_y = -1.0;
uniform float drift = 0.0;

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

float spotlight(vec2 at, vec2 from, vec2 to, float spread) {
	vec2 dir = normalize(to - from);
	vec2 d = at - from;
	float along = dot(d, dir);
	float across = abs(d.x * dir.y - d.y * dir.x);
	float wide = 36.0 + max(along, 0.0) * spread;
	float cone = smoothstep(wide, wide * 0.25, across) * smoothstep(-20.0, 40.0, along);
	float reach = 1.0 - smoothstep(140.0, 620.0, along);
	return cone * reach;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 focus = vec2(210.0, glow_strength > 0.5 ? glow_center.y : board_size.y * 0.44);
	float radial = length((pos - focus) / vec2(320.0, 450.0));

	// 깊은 밤 남색 그라데이션 + 가장자리 비네트
	vec3 top_col = vec3(0.200, 0.228, 0.388);
	vec3 mid_col = vec3(0.158, 0.176, 0.296);
	vec3 edge_col = vec3(0.104, 0.116, 0.204);
	float v_grad = clamp(pos.y / max(board_size.y, 1.0), 0.0, 1.0);
	vec3 col = mix(top_col, mid_col, smoothstep(0.0, 0.85, v_grad));
	col = mix(col, edge_col, smoothstep(0.35, 1.38, radial));

	// 리듬게임/닌텐도 메뉴식 저대비 사선 스튜디오 벽지 + 은은한 도트 포인트
	float u = (pos.x + pos.y) * 0.70710678 - drift;
	float v = (pos.x - pos.y) * 0.70710678;
	float period = 64.0;
	float band = fract(u / period);
	float stripe = smoothstep(0.0, 0.045, band) * (1.0 - smoothstep(0.455, 0.50, band));

	// 어두운 띠 가운데에 작고 부드러운 점 하나씩
	vec2 dot_cell = vec2(fract((u - period * 0.75) / period) - 0.5, fract(v / 44.0) - 0.5);
	float dot_dist = length(dot_cell * vec2(period, 44.0));
	float motif = smoothstep(4.2, 2.4, dot_dist);

	float wall_vis = 1.0 - smoothstep(0.55, 1.45, radial) * 0.55;
	col = mix(col, col + vec3(0.040, 0.046, 0.082), stripe * 0.78 * wall_vis);
	col += vec3(0.036, 0.040, 0.068) * motif * wall_vis;

	// 천장 양쪽 스튜디오 스포트라이트 (타이틀 밤 방송국과 같은 따뜻한 조명)
	float left_beam = spotlight(pos, vec2(-18.0, -36.0), vec2(175.0, 290.0), 0.27);
	float right_beam = spotlight(pos, vec2(438.0, -36.0), vec2(245.0, 290.0), 0.27);
	vec3 tungsten = vec3(1.0, 0.89, 0.67);
	float beam_amp = glow_strength > 0.5 ? (0.095 + 0.022 * beat) : 0.055;
	col += tungsten * (left_beam + right_beam) * beam_amp;

	// 채널 색이 TV 밖 벽면까지 부드럽게 번지는 간접 조명
	if (glow_strength > 0.5) {
		vec2 gd = (pos - glow_center) / (vec2(268.0, 292.0) * (1.0 + 0.032 * beat));
		float halo = exp(-dot(gd, gd) * 2.15);
		// 파스텔 톤을 어두운 벽 위에서 탁하지 않고 포근하게 살린다.
		float luma = dot(glow_color, vec3(0.299, 0.587, 0.114));
		vec3 vivid = clamp(mix(vec3(luma), glow_color, 1.35) * 1.12, 0.0, 1.0);
		col += vivid * halo * (0.26 + 0.065 * beat);
	}

	// TV가 놓이는 방송국 선반 / 콘솔 테이블 (HOME, RESULT)
	if (shelf_y > 0.0) {
		float shelf_front = shelf_y + 30.0;
		float lip_end = shelf_front + 4.0;
		float tv_foot_y = shelf_y + 17.0;

		// 벽과 선반 경계의 얇은 어두운 틈
		float wall_seam = smoothstep(shelf_y - 16.0, shelf_y, pos.y) * step(pos.y, shelf_y);
		col *= 1.0 - wall_seam * 0.22;

		if (pos.y >= shelf_y) {
			float top_t = clamp((pos.y - shelf_y) / 30.0, 0.0, 1.0);
			vec3 table_back = vec3(0.185, 0.200, 0.330);
			vec3 table_front = vec3(0.238, 0.258, 0.415);
			vec3 table_col = mix(table_back, table_front, top_t);

			// 선반 위에 은은하게 반사되는 채널 빛
			float bounce_x = exp(-pow((pos.x - 210.0) / 185.0, 2.0));
			table_col += glow_color * bounce_x * (0.095 + 0.025 * beat) * (1.0 - top_t * 0.35);

			// TV 본체와 두 발 아래의 부드러운 접지 그림자
			vec2 body_s = (pos - vec2(210.0, tv_foot_y - 2.0)) / vec2(170.0, 11.0);
			float body_shadow = exp(-dot(body_s, body_s) * 2.2);
			vec2 lf = (pos - vec2(68.0, tv_foot_y)) / vec2(26.0, 6.0);
			vec2 rf = (pos - vec2(352.0, tv_foot_y)) / vec2(26.0, 6.0);
			float foot_shadow = max(exp(-dot(lf, lf) * 2.6), exp(-dot(rf, rf) * 2.6));
			table_col *= 1.0 - clamp(body_shadow * 0.42 + foot_shadow * 0.34, 0.0, 0.62);

			// 선반 앞쪽 테두리 하이라이트와 아래쪽 콘솔 전면
			vec3 front_top = vec3(0.118, 0.132, 0.232);
			vec3 front_bot = vec3(0.088, 0.098, 0.178);
			float front_t = clamp((pos.y - lip_end) / max(board_size.y - lip_end, 120.0), 0.0, 1.0);
			vec3 front_col = mix(front_top, front_bot, front_t);
			// 앞면 가운데 시작 단추 뒤에 아주 은은한 입체감
			front_col += vec3(0.022, 0.026, 0.045) * exp(-pow((pos.x - 210.0) / 195.0, 2.0)) * (1.0 - front_t * 0.6);
			// 선반 테두리 바로 아래 그림자
			front_col *= 1.0 - exp(-max(pos.y - lip_end, 0.0) / 9.0) * 0.38;

			float lip_mask = smoothstep(shelf_front - 1.5, shelf_front + 0.5, pos.y) * (1.0 - smoothstep(lip_end - 1.0, lip_end + 1.0, pos.y));
			vec3 lip_col = vec3(0.310, 0.336, 0.515) + tungsten * 0.04 * bounce_x;

			float is_front = smoothstep(shelf_front, shelf_front + 1.5, pos.y);
			vec3 surface = mix(table_col, front_col, is_front);
			surface = mix(surface, lip_col, lip_mask);

			float edge_aa = smoothstep(shelf_y - 1.0, shelf_y + 1.0, pos.y);
			col = mix(col, surface, edge_aa);
		}
	}

	// 타이틀 원화와 어울리는 아주 미세한 종이/페인트 질감 (밴딩 방지)
	float grain = (hash21(floor(pos * 0.85)) - 0.5) * 0.016;
	col = clamp(col + vec3(grain), 0.0, 1.0);

	COLOR = vec4(col, 1.0);
}
