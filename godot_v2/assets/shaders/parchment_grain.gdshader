// 羊皮纸纸纹：只作用于挂载节点自身的 StyleBox（子控件不继承材质）。
// 细颗粒 + 大尺度暖色斑驳 + 水平纸纤维，全部按节点局部像素坐标计算，弹窗移动/缩放时纸纹不滑动。
// 仅对亮色纸面生效（luma > 0.55），阴影与深色描边不受影响。
shader_type canvas_item;

uniform float grain : hint_range(0.0, 0.2) = 0.065;
uniform float mottle : hint_range(0.0, 0.2) = 0.062;
uniform float fiber : hint_range(0.0, 0.2) = 0.035;

varying vec2 local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec4 c = COLOR * texture(TEXTURE, UV);
	float luma = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	float paper = smoothstep(0.55, 0.75, luma);
	float fine = hash21(floor(local_pos)) - 0.5;
	float blot = vnoise(local_pos * 0.018) * 0.65 + vnoise(local_pos * 0.055) * 0.35;
	float fib = vnoise(vec2(local_pos.x * 0.03, local_pos.y * 0.75));
	fib = smoothstep(0.62, 0.95, fib);
	vec3 warm = c.rgb * vec3(1.0, 0.965, 0.9);
	vec3 col = mix(c.rgb, warm, blot * mottle * 6.0);
	col *= 1.0 - fine * grain - fib * fiber;
	c.rgb = mix(c.rgb, col, paper);
	COLOR = c;
}
