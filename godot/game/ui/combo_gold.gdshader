shader_type canvas_item;

// 밝은 글자 면만 칠한다. 그림자와 글자 사이의 빈칸은 그대로 둔다.
uniform vec2 cell;
uniform float gleam = -1.0;
uniform vec4 top_color : source_color;
uniform vec4 foot_color : source_color;
varying vec2 pos;

void vertex() {
	pos = VERTEX / cell;
}

void fragment() {
	if (COLOR.r > 0.7) {
		vec3 gold = mix(top_color.rgb, COLOR.rgb, smoothstep(0.16, 0.52, pos.y));
		gold = mix(gold, foot_color.rgb, smoothstep(0.58, 0.89, pos.y));
		float shine = 1.0 - smoothstep(0.06, 0.38, abs(pos.x + 0.48 * (pos.y - 0.5) - gleam));
		COLOR.rgb = mix(gold, vec3(1.0), shine);
	}
}
