// 开场长卷氛围层：时代色调洗色 + 暖黑暗角 + 缓慢漂移的暖色光尘。
// 挂载在铺满全屏的 TextureRect 上（UV 保证 0..1），兼容 gl_compatibility / OpenGL 3.3。
// 只做颜色叠加，不采样任何外部纹理，三层光尘均为程序化哈希。
shader_type canvas_item;

uniform vec4 tint_now : source_color = vec4(1.0, 0.86, 0.60, 0.10);
uniform vec4 tint_next : source_color = vec4(0.62, 0.84, 0.96, 0.10);
uniform float era_mix : hint_range(0.0, 1.0) = 0.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.42;
uniform float dust_amount : hint_range(0.0, 1.0) = 0.55;
uniform float time_sec = 0.0;
uniform float aspect = 1.666;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// 单层光尘：把空间切成格子，每格按哈希决定是否出现微粒，位置与闪烁相位各不相同
float dust_layer(vec2 uv, float t, float cells, float speed, float seed) {
	vec2 g = uv * cells;
	g.x += t * speed;
	g.y += sin(t * 0.35 + seed) * 0.35 - t * speed * 0.35;
	vec2 id = floor(g);
	vec2 f = fract(g) - vec2(0.5);
	float h = hash21(id + seed * 13.7);
	float present = step(0.80, h);
	vec2 off = vec2(hash21(id + vec2(3.1, 1.7)) - 0.5, hash21(id + vec2(7.7, 4.3)) - 0.5) * 0.55;
	float d = length(f - off);
	float twinkle = 0.55 + 0.45 * sin(t * 1.6 + h * 42.0);
	// 写成 1 - smoothstep(0, r, d)：GLSL 规范里 edge0 > edge1 属未定义行为，反向写法才是确定的
	return present * (1.0 - smoothstep(0.0, 0.11, d)) * twinkle;
}

void fragment() {
	vec2 uv = UV;
	// COLOR 入参携带节点 modulate（父级 _finish_animated 会把 modulate:a 淡到 0）。
	// 必须先取出再乘回输出，否则本层不跟随淡出，开场交接瞬间会残留一层色罩直到 visible=false。
	float mod_a = COLOR.a;
	vec4 tint = mix(tint_now, tint_next, era_mix);

	// 暗角：四角压暖黑，把视线收向画面中部
	vec2 dv = (uv - vec2(0.5)) * vec2(1.08, 1.22);
	float vig = vignette * smoothstep(0.42, 0.98, length(dv));

	// 先叠时代色调洗色，再叠暗角（两次 over 合成的解析解）
	float a_wash = clamp(tint.a, 0.0, 1.0);
	float a_all = 1.0 - (1.0 - a_wash) * (1.0 - vig);
	vec3 col = (tint.rgb * a_wash * (1.0 - vig) + vec3(0.10, 0.08, 0.05) * vig) / max(a_all, 0.0001);

	// 光尘：三层不同密度与漂移速度的暖色微粒
	vec2 duv = vec2(uv.x * aspect, uv.y);
	float dust = 0.0;
	dust += dust_layer(duv, time_sec, 9.0, 0.035, 1.0);
	dust += dust_layer(duv, time_sec, 15.0, 0.055, 2.0) * 0.75;
	dust += dust_layer(duv, time_sec, 23.0, 0.085, 3.0) * 0.55;
	dust = clamp(dust * dust_amount, 0.0, 1.0);

	float a_out = a_all + dust * (1.0 - a_all);
	col = (col * a_all + vec3(1.0, 0.93, 0.74) * dust) / max(a_out, 0.0001);
	COLOR = vec4(col, a_out * mod_a);
}
