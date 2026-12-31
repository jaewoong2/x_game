shader_type canvas_item;

// props.png의 접시 아래에 그려진 주방색 그림자만 밤 조리대 색에 맞춘다.
void fragment() {
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	if (textureSize(TEXTURE, 0).x == 1536 && pixel.x < 670.0 && pixel.y > 919.0 && COLOR.r > 0.7 && COLOR.g < 0.72 && COLOR.b < 0.5) {
		COLOR = vec4(0.09, 0.08, 0.20, COLOR.a * 0.52);
	}
}
