// v3.0 Opt1 晴空日光白平衡校准 v2：强力定向中和奶油黄/蜂蜜棕/怀旧暖雾，同时完整保护冷蓝窗景与自然绿植。
shader_type canvas_item;

uniform float u_strength : hint_range(0.0, 1.0) = 0.88;
uniform float u_warm_desat : hint_range(0.0, 1.0) = 0.86;
uniform float u_lift : hint_range(-0.1, 0.15) = 0.04;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	vec3 rgb = tex.rgb;
	// 计算暖色偏移度（红黄明显高于蓝通道的墙面/木地板/怀旧雾）
	float warm_diff = max(0.0, (rgb.r * 0.70 + rgb.g * 0.30) - rgb.b);
	// 保护画面中的自然绿植（G 明显高于 R），避免树叶发灰
	float green_protect = smoothstep(0.02, 0.14, rgb.g - rgb.r);
	float w = smoothstep(0.03, 0.24, warm_diff) * (1.0 - green_protect * 0.82);
	float luma = dot(rgb, vec3(0.299, 0.587, 0.114));
	// 将过暖奶油黄与蜂蜜木转向 Opt1 柔和冷瓷灰白 / 现代浅灰白橡木
	vec3 cool_stone = vec3(luma * 0.94, luma * 0.99, min(1.0, luma * 1.07));
	vec3 graded = mix(rgb, cool_stone, w * u_warm_desat);
	// 柔和建筑日光白平衡 + 轻提暗部明度，消除陈旧褐闷感
	graded *= mix(vec3(1.0), vec3(0.955, 0.992, 1.065), 0.25 + 0.75 * w);
	graded = clamp(graded + vec3(u_lift * (0.35 + 0.65 * w)), 0.0, 1.0);
	COLOR = vec4(mix(rgb, graded, u_strength), tex.a);
}
