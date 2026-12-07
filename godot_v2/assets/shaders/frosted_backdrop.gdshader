// 弹窗底层磨砂玻璃：读取当前屏幕做 7x7 高斯模糊 + 轻度去饱和 + 墨蓝罩色 + 暗角聚焦。
// ColorRect.color 作为罩色（COLOR.rgb）与罩色浓度（COLOR.a）。blur_px = 0 时退化为普通半透明罩层（地标抽屉模式）。
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float blur_px : hint_range(0.0, 12.0) = 6.5;
uniform float desaturate : hint_range(0.0, 1.0) = 0.28;
uniform float vignette : hint_range(0.0, 1.0) = 0.5;

void fragment() {
	vec4 tint = COLOR;
	vec3 base = texture(screen_tex, SCREEN_UV).rgb;
	if (blur_px > 0.01) {
		vec2 step_px = SCREEN_PIXEL_SIZE * (blur_px / 3.0);
		vec3 acc = vec3(0.0);
		float wsum = 0.0;
		for (int i = -3; i <= 3; i++) {
			for (int j = -3; j <= 3; j++) {
				vec2 o = vec2(float(i), float(j));
				float w = exp(-dot(o, o) / 8.0);
				acc += texture(screen_tex, SCREEN_UV + o * step_px).rgb * w;
				wsum += w;
			}
		}
		base = acc / wsum;
	}
	float lum = dot(base, vec3(0.299, 0.587, 0.114));
	base = mix(base, vec3(lum), desaturate);
	vec3 col = mix(base, tint.rgb, tint.a);
	float v = smoothstep(0.32, 0.86, distance(SCREEN_UV, vec2(0.5)));
	col *= 1.0 - v * vignette;
	COLOR = vec4(col, 1.0);
}
