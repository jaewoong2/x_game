shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D wallpaper : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D exit_art : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 visitor;
uniform float presence;
uniform float pulse = 0.0;
uniform vec2 exit_at;
uniform vec2 tape_at;
uniform bool rescue;
varying vec3 pos;

// 한 칸에 바닥, 천장, 벽을 붙인다. UV2.x는 면의 종류, UV2.y는 맞닿은 벽이다.
void vertex() {
	pos = VERTEX;
}

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 a = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(hash(a),hash(a+vec2(1.,0.)),f.x),mix(hash(a+vec2(0.,1.)),hash(a+1.),f.x),f.y);
}

float box(vec2 p, vec2 size) {
	vec2 d = abs(p)-size;
	return 1.-smoothstep(-.002,.002,max(d.x,d.y));
}

void fragment() {
	vec2 cell = pos.xz / 3.6;
	vec2 tile = floor(cell+.5);
	vec2 q = UV-.5;
	float dist = length(VERTEX);
	float flecks = hash(floor(UV*480.));
	float stains = noise(UV*6.)*.6 + noise(UV*19.)*.4;
	float dim = hash(tile) < .17 ? .57 : 1.;
	float light = exp(-dot(q,q)*5.);
	vec3 color;
	if (UV2.x < .5) {
		// 짧은 털이 깔린 카펫. 걸레받이와 맞닿는 가장자리만 어둡다.
		float mask = floor(UV2.y+.5);
		vec4 sides = mod(floor(mask/vec4(1.,2.,4.,8.)),2.);
		vec4 near = vec4(UV.y,1.-UV.x,1.-UV.y,UV.x);
		float ao = dot(sides,exp(-near*12.));
		color = vec3(.64,.491,.235)*(.81+.20*stains+.18*(flecks-.5));
		color *= (.62+.53*light*dim)*(1.-min(.6,.43*ao));
	} else if (UV2.x < 1.5) {
		// 흡음재 이음새와 형광등 두 줄
		vec2 seam = .5-abs(fract(UV*vec2(3.,6.))-.5);
		float line = min(seam.x*2.,seam.y);
		color = vec3(.615,.55,.36)*(.63+.39*light*dim+.08*flecks);
		color *= .54+.46*smoothstep(.003,.028,line);
		color *= .90+.1*hash(floor(UV*vec2(3.,6.))+tile);
		color = mix(color,vec3(.18,.145,.08),box(q,vec2(.168,.086)));
		color = mix(color,vec3(.77,.70,.43)*dim,box(q,vec2(.156,.075)));
		float tube = box(vec2(q.x,abs(q.y)-.034),vec2(.147,.021));
		color += vec3(1.,.88,.52)*dim*(tube+.56*exp(-dot(q*vec2(5.,9.),q*vec2(5.,9.))));
	} else {
		// 바랜 노란 벽지와 엇갈리는 가는 무늬
		float h = UV.y;
		vec3 paper = texture(wallpaper,vec2(UV.x,1.-h)).rgb;
		paper = mix(paper,vec3(.90,.74,.39),.21);
		float edge = smoothstep(.0,.08,h)*smoothstep(.0,.11,1.-h);
		float corner = dot(mod(floor((UV2.y+.5)/vec2(1.,2.)),2.),exp(-vec2(UV.x,1.-UV.x)*11.));
		float glow = exp(-q.x*q.x*6.-(h-.74)*(h-.74)*3.);
		float shade = .62+.45*glow;
		// 한쪽 끝의 불이 꺼진 곳도 벽지 결은 보이도록 남긴다.
		float lamp = .83+.17*smoothstep(.12,.55,noise(pos.xz*.34));
		color = paper*vec3(1.,1.08,1.27)*shade*(.67+.33*edge)*(1.-.44*corner)*lamp;
		if (hash(floor(pos.xz/3.6+.499))>.62) {
			vec2 outlet = UV-vec2(.70,.145);
			color = mix(color,vec3(.46,.362,.18),box(outlet,vec2(.034,.025)));
			color = mix(color,vec3(.67,.56,.35),box(outlet,vec2(.031,.022)));
			color *= 1.-.83*box(vec2(abs(outlet.x)-.009,outlet.y),vec2(.003,.009));
		}
		if (h<.054) {
			color = vec3(.245,.161,.071)*(.72+.4*h/.054+.09*flecks);
			if(h>.046) {color *= 1.55;}
		}
		if (UV2.x>2.5) {
			// 문틀과 손잡이, 빛나는 비상구 표지판
			vec2 coord = vec2((UV.x-.5)*2.35+.5,1.-h*1.09);
			vec4 door = texture(exit_art,coord);
			vec2 spot = (UV-vec2(.5,.84))*vec2(4.,6.);
			color += vec3(.0,.50,.21)*exp(-dot(spot,spot));
			color = mix(color,door.rgb,door.a);
		}
	}
	float dist_exit = length(pos.xz-exit_at);
	color += vec3(.0,.22,.15)*exp(-.72*dist_exit);
	vec3 tape_delta = pos-vec3(tape_at.x,1.12,tape_at.y);
	color += vec3(.33,.035,.64)*exp(-.29*dot(tape_delta,tape_delta))*(1.+.38*pulse);
	// 그림자가 머무는 칸의 형광등은 한 번만 서서히 어두워진다.
	vec2 d = pos.xz-visitor;
	float shade = exp(-dot(d,d)*.035);
	color *= 1.-presence*(.09+.37*shade);
	if (UV2.x<.5) {
		color *= 1.-presence*.67*exp(-dot(d,d)*2.);
	}
	color *= 1.+pulse*.068;
	float haze = 1.-exp(-.032*max(0.,dist-3.));
	color = mix(color,vec3(.19,.137,.045),haze);
	vec2 screen = SCREEN_UV-.5;
	// 손전등이 비추는 범위와 바깥쪽 어둠
	vec2 beam = normalize(VERTEX).xy-vec2(.055,-.06);
	float lamp = 1.-smoothstep(.14,.43,length(beam));
	color *= .77+.23*lamp;
	color += vec3(.095,.086,.05)*lamp*exp(-.055*dist);
	if (rescue) {
		// 마지막 테이프가 켜지면 비상구의 청록빛이 복도까지 번진다.
		color = mix(color,color.bgr*vec3(.58,1.38,1.12),.64);
		color += vec3(.0,.19,.15)*smoothstep(.48,.94,color.g);
	}
	color *= 1.-1.02*dot(screen,screen);
	color += (hash(FRAGCOORD.xy)-.5)*.029;
	ALBEDO = color;
}
