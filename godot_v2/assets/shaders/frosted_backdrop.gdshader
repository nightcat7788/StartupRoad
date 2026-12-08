// 弹窗底层磨砂玻璃：13-tap 双环预加权圆盘高斯模糊 + 轻度去饱和 + 墨蓝罩色 + 暗角聚焦。
// ColorRect.color 作为罩色（COLOR.rgb）与罩色浓度（COLOR.a）。blur_px = 0 时退化为普通半透明罩层。
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float blur_px : hint_range(0.0, 12.0) = 6.5;
uniform float desaturate : hint_range(0.0, 1.0) = 0.28;
uniform float vignette : hint_range(0.0, 1.0) = 0.5;

void fragment() {
	vec4 tint = COLOR;
	vec3 base;
	if (blur_px > 0.01) {
		vec2 s = SCREEN_PIXEL_SIZE * (blur_px * 0.5);
		vec3 acc = texture(screen_tex, SCREEN_UV).rgb * 0.196;
		// 内环 4 采样（对角 45°，半径 0.85x）
		acc += texture(screen_tex, SCREEN_UV + vec2( 0.60,  0.60) * s).rgb * 0.118;
		acc += texture(screen_tex, SCREEN_UV + vec2(-0.60,  0.60) * s).rgb * 0.118;
		acc += texture(screen_tex, SCREEN_UV + vec2( 0.60, -0.60) * s).rgb * 0.118;
		acc += texture(screen_tex, SCREEN_UV + vec2(-0.60, -0.60) * s).rgb * 0.118;
		// 外环 8 采样（均匀 45° 间隔，半径 1.85x）
		acc += texture(screen_tex, SCREEN_UV + vec2( 1.85,  0.00) * s).rgb * 0.0415;
		acc += texture(screen_tex, SCREEN_UV + vec2(-1.85,  0.00) * s).rgb * 0.0415;
		acc += texture(screen_tex, SCREEN_UV + vec2( 0.00,  1.85) * s).rgb * 0.0415;
		acc += texture(screen_tex, SCREEN_UV + vec2( 0.00, -1.85) * s).rgb * 0.0415;
		acc += texture(screen_tex, SCREEN_UV + vec2( 1.31,  1.31) * s).rgb * 0.0415;
		acc += texture(screen_tex, SCREEN_UV + vec2(-1.31,  1.31) * s).rgb * 0.0415;
		acc += texture(screen_tex, SCREEN_UV + vec2( 1.31, -1.31) * s).rgb * 0.0415;
		acc += texture(screen_tex, SCREEN_UV + vec2(-1.31, -1.31) * s).rgb * 0.0415;
		base = acc;
	} else {
		base = texture(screen_tex, SCREEN_UV).rgb;
	}
	float lum = dot(base, vec3(0.299, 0.587, 0.114));
	base = mix(base, vec3(lum), desaturate);
	vec3 col = mix(base, tint.rgb, tint.a);
	float v = smoothstep(0.32, 0.86, distance(SCREEN_UV, vec2(0.5)));
	col *= 1.0 - v * vignette;
	COLOR = vec4(col, 1.0);
}
