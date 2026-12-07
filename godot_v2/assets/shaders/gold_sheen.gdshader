// 鎏金按钮扫光：一道斜向高光每 period 秒从屏幕左上扫向右下，依次经过各个鎏金按钮。
// 只在金色像素上叠加（r-b 差大、g 中等以上），墨蓝文字与置灰禁用态不受影响。
// 按屏幕坐标计算，所有鎏金按钮共享同一个材质实例。period 能整除 3600 秒的 TIME 回绕，不会跳帧。
shader_type canvas_item;

uniform float period : hint_range(1.0, 20.0) = 6.0;
uniform float band_width : hint_range(0.01, 0.3) = 0.05;
uniform float strength : hint_range(0.0, 1.0) = 0.28;

void fragment() {
	vec4 c = COLOR * texture(TEXTURE, UV);
	float gold = smoothstep(0.30, 0.45, c.r - c.b) * smoothstep(0.40, 0.55, c.g);
	vec2 sp = FRAGCOORD.xy * SCREEN_PIXEL_SIZE;
	float d = sp.x + sp.y * 0.35;
	float center = fract(TIME / period) * 1.9 - 0.3;
	float band = 1.0 - smoothstep(0.0, band_width, abs(d - center));
	c.rgb += vec3(1.0, 0.95, 0.80) * band * strength * gold;
	COLOR = c;
}
