shader_type canvas_item;
uniform float progress = 0.0;

void fragment() {
    vec3 p = fract(vec3(floor(UV * vec2(32.0, 88.0)), floor(progress * 7.0)) * 0.1031);
    p += dot(p, p.yzx + 33.33);
    float n = fract((p.x + p.y) * p.z);
    float band = 1.0 - smoothstep(0.0, 0.08, abs(UV.y - progress));
    COLOR *= vec4(vec3(0.12, 0.16, 0.17) + 0.6 * smoothstep(0.86, 1.0, n) + 0.18 * band, 0.85 * (1.0-progress));
}
