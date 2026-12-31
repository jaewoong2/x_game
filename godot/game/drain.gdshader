shader_type canvas_item;

// 뒤에 그려진 화면의 색을 빼서 흑백 정지 컷처럼 보이게 한다. 시간과 판정은 건드리지 않는다.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 seen = texture(screen, SCREEN_UV).rgb;
	float light = dot(seen, vec3(0.299, 0.587, 0.114));
	// 대비를 조금 올려 신문 사진처럼 만든다.
	vec3 still = vec3(clamp((light - 0.5) * 1.25 + 0.5, 0.0, 1.0)) * vec3(1.0, 0.985, 0.95);
	COLOR = vec4(mix(seen, still, amount), 1.0);
}
