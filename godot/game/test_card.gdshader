shader_type canvas_item;

// 오래된 TV처럼 줄무늬의 경계가 번지고, 가로줄과 잔잔한 알갱이가 보인다. 움직이거나 번쩍이지 않는다.
varying vec2 at;

void vertex() {
	at = VERTEX;
}

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233)))*43758.5453);
}

void fragment() {
	float row = 0.94+0.06*sin(at.y*2.1);
	float dust = (grain(floor(at*1.6))-0.5)*0.13;
	vec2 far = (at/vec2(348.0, 238.0)-0.5)*2.0;
	float edge = 1.0-0.32*smoothstep(0.35, 1.5, dot(far, far));
	COLOR.rgb = (COLOR.rgb*row+dust)*edge;
}
